"""Autenticación JWT para los clientes móviles y de escritorio."""

import logging
from datetime import datetime, timezone as dt_timezone

from django.contrib.auth import get_user_model
from django.utils import timezone
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema, extend_schema_view
from rest_framework import serializers
from rest_framework.exceptions import AuthenticationFailed, Throttled
from rest_framework.permissions import AllowAny
from rest_framework.throttling import ScopedRateThrottle
from rest_framework_simplejwt.serializers import (
    TokenBlacklistSerializer,
    TokenObtainPairSerializer as SimpleJWTTokenObtainPairSerializer,
    TokenRefreshSerializer as SimpleJWTTokenRefreshSerializer,
)
from rest_framework_simplejwt.settings import api_settings as simplejwt_settings
from rest_framework_simplejwt.tokens import AccessToken, RefreshToken
from rest_framework_simplejwt.utils import get_md5_hash_password
from rest_framework_simplejwt.views import (
    TokenBlacklistView as SimpleJWTTokenBlacklistView,
    TokenObtainPairView as SimpleJWTTokenObtainPairView,
    TokenRefreshView as SimpleJWTTokenRefreshView,
)

from apps.auditoria.models import EventoActividad, SesionUsuario
from apps.auditoria.services import (
    actualizar_actividad,
    cerrar_sesion,
    crear_sesion,
    registrar_evento,
)
from apps.usuarios.models import IntentoLogin

from .login_security import (
    bloqueo_activo,
    clave_cuenta,
    clave_ip,
    datos_bloqueo,
    limpiar_intentos_login,
    registrar_fallo_login,
    resolver_usuario,
)

logger = logging.getLogger(__name__)


def _expiracion_refresh(refresh: RefreshToken):
    exp = refresh.payload.get("exp")
    if not exp:
        return None
    return datetime.fromtimestamp(exp, tz=dt_timezone.utc)


def _agregar_sid(data: dict, sesion: SesionUsuario) -> None:
    """Conserva el identificador de sesión en ambos tokens."""
    for clave, clase in (("access", AccessToken), ("refresh", RefreshToken)):
        valor = data.get(clave)
        if not valor:
            continue
        try:
            token = clase(valor)
            token["sid"] = sesion.pk
            data[clave] = str(token)
        except Exception:
            logger.exception("No fue posible añadir el claim sid al token %s.", clave)


def _sesion_de_token(token: RefreshToken) -> SesionUsuario | None:
    sid = token.payload.get("sid")
    if sid:
        sesion = SesionUsuario.objects.filter(pk=sid).first()
        if sesion is not None:
            return sesion
    jti = token.payload.get("jti")
    if jti:
        return SesionUsuario.objects.filter(jwt_jti=jti).first()
    return None


def _rechazar_si_bloqueado(request, identificador, usuario) -> None:
    """Aplica el mismo bloqueo persistente que el login web."""
    bloqueo = bloqueo_activo(IntentoLogin.Tipo.IP, clave_ip(request))
    if bloqueo:
        retry_after, mensaje = datos_bloqueo(bloqueo)
        raise Throttled(wait=retry_after, detail=mensaje)

    bloqueo = bloqueo_activo(
        IntentoLogin.Tipo.CUENTA,
        clave_cuenta(usuario, identificador),
    )
    if bloqueo:
        retry_after, mensaje = datos_bloqueo(bloqueo)
        raise Throttled(wait=retry_after, detail=mensaje)


class TokenObtainPairSerializer(SimpleJWTTokenObtainPairSerializer):
    """Permite iniciar sesión con usuario o correo electrónico.

    SimpleJWT autentica por ``USERNAME_FIELD``; se resuelve primero el
    identificador para aceptar el correo institucional como en la web. Los
    intentos fallidos alimentan el mismo bloqueo persistente del login.
    """

    def validate(self, attrs):
        request = self.context.get("request")
        identificador = str(attrs.get(self.username_field) or "").strip()
        usuario = resolver_usuario(identificador)

        if request is not None:
            try:
                _rechazar_si_bloqueado(request, identificador, usuario)
            except Throttled:
                registrar_evento(
                    request,
                    modulo=EventoActividad.Modulo.AUTH,
                    accion=EventoActividad.Accion.LOGIN_BLOQUEADO,
                    resultado=EventoActividad.Resultado.BLOQUEADO,
                    usuario=usuario,
                    referencia=identificador,
                    detalle="Intento de inicio de sesión durante un bloqueo.",
                )
                raise

        if usuario is not None:
            attrs[self.username_field] = usuario.username

        try:
            data = super().validate(attrs)
        except AuthenticationFailed as exc:
            if request is not None:
                registrar_fallo_login(identificador, request, usuario)
                registrar_evento(
                    request,
                    modulo=EventoActividad.Modulo.AUTH,
                    accion=EventoActividad.Accion.LOGIN_FALLIDO,
                    resultado=EventoActividad.Resultado.FALLO,
                    usuario=usuario,
                    referencia=identificador,
                    detalle="Credenciales incorrectas.",
                )
            raise AuthenticationFailed(
                "Usuario o contraseña incorrectos."
            ) from exc

        if request is not None:
            limpiar_intentos_login(self.user, request)
            try:
                refresh = RefreshToken(data["refresh"])
                sesion = crear_sesion(
                    request,
                    self.user,
                    jwt_jti=refresh.payload.get("jti", ""),
                    expira_en=_expiracion_refresh(refresh),
                )
                if sesion is not None:
                    _agregar_sid(data, sesion)
                registrar_evento(
                    request,
                    modulo=EventoActividad.Modulo.AUTH,
                    accion=EventoActividad.Accion.LOGIN,
                    usuario=self.user,
                    sesion=sesion,
                    referencia=self.user.username,
                    detalle="Inició sesión desde la aplicación.",
                )
            except Exception:
                # La auditoría nunca debe impedir que el usuario reciba tokens.
                logger.exception("No fue posible auditar el login JWT.")
        return data


class TokenRefreshSerializer(SimpleJWTTokenRefreshSerializer):
    """Revoca también el refresh cuando cambió la contraseña."""

    def validate(self, attrs):
        refresh = self.token_class(attrs["refresh"])
        user_id = refresh.payload.get(simplejwt_settings.USER_ID_CLAIM)
        if user_id and simplejwt_settings.CHECK_REVOKE_TOKEN:
            usuario = (
                get_user_model()
                .objects.filter(
                    **{simplejwt_settings.USER_ID_FIELD: user_id}
                )
                .first()
            )
            if usuario and refresh.payload.get(
                simplejwt_settings.REVOKE_TOKEN_CLAIM
            ) != get_md5_hash_password(usuario.password):
                raise AuthenticationFailed(
                    "La contraseña cambió. Inicie sesión nuevamente.",
                    code="password_changed",
                )

        data = super().validate(attrs)
        try:
            sesion = _sesion_de_token(refresh)
            if sesion is not None and sesion.activa:
                sid = sesion.pk
                expira = None
                if data.get("refresh"):
                    nuevo_refresh = RefreshToken(data["refresh"])
                    nuevo_refresh["sid"] = sid
                    data["refresh"] = str(nuevo_refresh)
                    expira = _expiracion_refresh(nuevo_refresh)
                if data.get("access"):
                    nuevo_access = AccessToken(data["access"])
                    nuevo_access["sid"] = sid
                    data["access"] = str(nuevo_access)
                if expira is not None:
                    SesionUsuario.objects.filter(pk=sid).update(expira_en=expira)
                    sesion.expira_en = expira
                actualizar_actividad(sesion)
        except Exception:
            logger.exception("No fue posible conservar la sesión JWT al renovar.")
        return data


class TokenPairResponseSerializer(serializers.Serializer):
    access = serializers.CharField(read_only=True)
    refresh = serializers.CharField(read_only=True)


class TokenRefreshResponseSerializer(serializers.Serializer):
    access = serializers.CharField(read_only=True)
    refresh = serializers.CharField(read_only=True, required=False)


@extend_schema_view(
    post=extend_schema(
        summary="Obtener tokens JWT",
        description=(
            "Autentica con usuario o correo y devuelve un par de tokens. "
            "Aplica throttling y el mismo bloqueo por intentos fallidos que "
            "el login web."
        ),
        request=TokenObtainPairSerializer,
        responses={
            200: TokenPairResponseSerializer,
            401: OpenApiTypes.OBJECT,
            429: OpenApiTypes.OBJECT,
        },
        tags=["Autenticación"],
        operation_id="auth_token_obtain",
        auth=[],
    )
)
class TokenObtainPairView(SimpleJWTTokenObtainPairView):
    authentication_classes = []
    permission_classes = [AllowAny]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "auth_token"
    serializer_class = TokenObtainPairSerializer


@extend_schema_view(
    post=extend_schema(
        summary="Renovar token de acceso",
        description=(
            "Rota el refresh token y devuelve un nuevo par. El refresh "
            "anterior queda en la lista negra cuando la rotación está activa."
        ),
        request=TokenRefreshSerializer,
        responses={
            200: TokenRefreshResponseSerializer,
            401: OpenApiTypes.OBJECT,
            429: OpenApiTypes.OBJECT,
        },
        tags=["Autenticación"],
        operation_id="auth_token_refresh",
        auth=[],
    )
)
class TokenRefreshView(SimpleJWTTokenRefreshView):
    authentication_classes = []
    permission_classes = [AllowAny]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "auth_token_refresh"
    serializer_class = TokenRefreshSerializer


@extend_schema_view(
    post=extend_schema(
        summary="Invalidar refresh token",
        description=(
            "Agrega un refresh token a la lista negra. El cliente debe "
            "eliminar sus tokens locales después de esta llamada."
        ),
        request=TokenBlacklistSerializer,
        responses={
            200: OpenApiTypes.OBJECT,
            401: OpenApiTypes.OBJECT,
            429: OpenApiTypes.OBJECT,
        },
        tags=["Autenticación"],
        operation_id="auth_token_blacklist",
        auth=[],
    )
)
class TokenBlacklistView(SimpleJWTTokenBlacklistView):
    authentication_classes = []
    permission_classes = [AllowAny]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "auth_token_blacklist"

    def post(self, request, *args, **kwargs):
        sesion = None
        usuario = None
        raw = request.data.get("refresh") if hasattr(request, "data") else None
        if raw:
            try:
                token = RefreshToken(raw)
                user_id = token.payload.get(simplejwt_settings.USER_ID_CLAIM)
                if user_id:
                    usuario = (
                        get_user_model()
                        .objects.filter(
                            **{simplejwt_settings.USER_ID_FIELD: user_id}
                        )
                        .first()
                    )
                sesion = _sesion_de_token(token)
            except Exception:
                # El serializer responderá con el error de token apropiado.
                pass

        response = super().post(request, *args, **kwargs)
        if response.status_code < 400:
            if sesion is not None:
                registrar_evento(
                    request,
                    modulo=EventoActividad.Modulo.AUTH,
                    accion=EventoActividad.Accion.LOGOUT,
                    usuario=usuario or sesion.usuario,
                    sesion=sesion,
                    referencia=(
                        usuario.username
                        if usuario is not None
                        else sesion.usuario_username
                    ),
                    detalle="Cerró sesión desde la aplicación.",
                )
                cerrar_sesion(
                    sesion,
                    motivo=SesionUsuario.MotivoCierre.LOGOUT,
                )
            elif usuario is not None:
                registrar_evento(
                    request,
                    modulo=EventoActividad.Modulo.AUTH,
                    accion=EventoActividad.Accion.LOGOUT,
                    usuario=usuario,
                    referencia=usuario.username,
                    detalle="Cerró sesión desde la aplicación.",
                )
        return response
