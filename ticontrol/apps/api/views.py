"""Endpoints JSON consumidos por las cinco pantallas del sistema."""

from datetime import timedelta

from django.contrib.auth import (
    authenticate,
    login,
    logout,
    update_session_auth_hash,
)
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import IntegrityError, transaction
from django.db.models import Count, Q
from django.db.models.functions import TruncMonth
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.views.decorators.csrf import ensure_csrf_cookie
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import OpenApiParameter, extend_schema
from rest_framework import status
from rest_framework.decorators import (
    api_view,
    authentication_classes,
    permission_classes,
)
from rest_framework.exceptions import AuthenticationFailed, NotFound, ValidationError
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response

from apps.asignaciones.models import Asignacion
from apps.auditoria.models import EventoActividad, SesionUsuario
from apps.auditoria.services import (
    cerrar_sesion,
    cerrar_sesiones_usuario,
    registrar_evento,
    registrar_login,
    registrar_logout,
    sesion_actual,
)
from apps.inventario.models import Equipo, Facultad
from apps.mantenimiento.models import Mantenimiento, SolicitudMantenimiento
from apps.usuarios.models import IntentoLogin, Usuario

from . import listados
from .authentication import SessionAuthentication401
from .login_security import (
    bloqueo_activo,
    clave_cuenta,
    clave_ip,
    datos_bloqueo,
    limpiar_intentos_login,
    registrar_fallo_login,
    resolver_usuario,
)
from .permissions import AdminParaEscritura, EsAdministrador, EsAdminOTecnico
from .serializers import (
    AsignacionSerializer,
    CambioPasswordSerializer,
    DevolucionSerializer,
    EquipoSerializer,
    FacultadSerializer,
    LoginSerializer,
    MantenimientoSerializer,
    PerfilEdicionSerializer,
    PerfilUsuarioSerializer,
    SolicitudMantenimientoSerializer,
    UsuarioAdminSerializer,
    UsuarioResponseSerializer,
    UsuarioResumenSerializer,
)
from .scopes import (
    equipos_visibles,
    facultades_visibles,
    solicitudes_visibles,
)


# ---------------------------------------------------------------------------
# Autenticación
# ---------------------------------------------------------------------------
def _campos_modificados(request) -> list[str]:
    """Nombres de campos enviados, sin guardar sus valores sensibles."""
    return sorted(
        {
            str(clave)[:40]
            for clave in getattr(request, "data", {}).keys()
            if str(clave).strip()
        }
    )[:20]


def _respuesta_login_bloqueado(
    intento: IntentoLogin,
    *,
    request=None,
    identificador: str = "",
    usuario=None,
) -> Response:
    retry_after, mensaje = datos_bloqueo(intento)
    if request is not None:
        registrar_evento(
            request,
            modulo=EventoActividad.Modulo.AUTH,
            accion=EventoActividad.Accion.LOGIN_BLOQUEADO,
            resultado=EventoActividad.Resultado.BLOQUEADO,
            usuario=usuario,
            referencia=identificador,
            detalle="Intento de inicio de sesión durante un bloqueo.",
        )
    response = Response(
        {"detail": mensaje},
        status=status.HTTP_429_TOO_MANY_REQUESTS,
    )
    response["Retry-After"] = str(retry_after)
    return response


@ensure_csrf_cookie
@extend_schema(
    request=LoginSerializer,
    responses={
        200: UsuarioResponseSerializer,
        401: OpenApiTypes.OBJECT,
        429: OpenApiTypes.OBJECT,
    },
    tags=["Autenticación"],
    operation_id="auth_login",
)
@api_view(["POST"])
@authentication_classes([SessionAuthentication401])
@permission_classes([AllowAny])
def login_api(request):
    """Inicia la sesión con usuario o correo y limita los intentos fallidos."""
    # DRF solo aplica CSRF en SessionAuthentication cuando ya hay usuario; el
    # login también es una operación de escritura y debe llevar el token.
    SessionAuthentication401().enforce_csrf(request)
    serializer = LoginSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)

    identificador = serializer.validated_data["username"].strip()
    password = serializer.validated_data["password"]
    remember = serializer.validated_data["remember"]
    ip_clave = clave_ip(request)

    bloqueo = bloqueo_activo(IntentoLogin.Tipo.IP, ip_clave)
    if bloqueo:
        return _respuesta_login_bloqueado(
            bloqueo,
            request=request,
            identificador=identificador,
        )

    usuario = resolver_usuario(identificador)
    cuenta_clave = clave_cuenta(usuario, identificador)
    bloqueo = bloqueo_activo(IntentoLogin.Tipo.CUENTA, cuenta_clave)
    if bloqueo:
        return _respuesta_login_bloqueado(
            bloqueo,
            request=request,
            identificador=identificador,
            usuario=usuario,
        )

    if usuario is None or not usuario.is_active:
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
        raise AuthenticationFailed("Usuario o contraseña incorrectos.")

    user = authenticate(request, username=usuario.username, password=password)
    if user is None or not user.is_active:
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
        raise AuthenticationFailed("Usuario o contraseña incorrectos.")

    limpiar_intentos_login(user, request)
    clave_sesion_previa = request.session.session_key
    login(request, user)
    request.session.set_expiry(60 * 60 * 24 * 30 if remember else 0)
    claves_previas = {
        clave
        for clave in (clave_sesion_previa, request.session.session_key)
        if clave
    }
    if claves_previas:
        for sesion_previa in SesionUsuario.objects.filter(
            session_key__in=claves_previas,
            activa=True,
        ):
            cerrar_sesion(
                sesion_previa,
                motivo=SesionUsuario.MotivoCierre.REEMPLAZADA,
            )
    registrar_login(
        request,
        user,
        origen=SesionUsuario.Origen.WEB,
        session_key=request.session.session_key or "",
        expira_en=request.session.get_expiry_date(),
        detalle="Inició sesión desde la web.",
    )
    return Response({"user": UsuarioResumenSerializer(user).data})


@ensure_csrf_cookie
@extend_schema(
    responses={200: OpenApiTypes.OBJECT},
    tags=["Autenticación"],
    operation_id="auth_csrf",
)
@api_view(["GET"])
@authentication_classes([])
@permission_classes([AllowAny])
def csrf_api(request):
    """Obtiene la cookie CSRF para clientes que aún no cargaron el login."""
    return Response({"detail": "Cookie CSRF establecida."})


@ensure_csrf_cookie
@extend_schema(
    responses=UsuarioResponseSerializer,
    tags=["Autenticación"],
    operation_id="auth_me",
)
@api_view(["GET"])
@permission_classes([IsAuthenticated])
def me_api(request):
    return Response({"user": UsuarioResumenSerializer(request.user).data})


@extend_schema(
    request=None,
    responses={204: None},
    tags=["Autenticación"],
    operation_id="auth_logout",
)
@api_view(["POST"])
@permission_classes([IsAuthenticated])
def logout_api(request):
    registrar_logout(
        request,
        request.user,
        sesion=sesion_actual(request),
        detalle="Cerró sesión desde la web.",
    )
    logout(request)
    return Response(status=status.HTTP_204_NO_CONTENT)


@extend_schema(
    request=CambioPasswordSerializer,
    responses={200: OpenApiTypes.OBJECT, 400: OpenApiTypes.OBJECT},
    tags=["Autenticación"],
    operation_id="auth_password",
)
@api_view(["POST"])
@permission_classes([IsAuthenticated])
def cambiar_password_api(request):
    """Permite al usuario autenticado cambiar su propia contraseña."""
    serializer = CambioPasswordSerializer(
        data=request.data,
        context={"request": request},
    )
    serializer.is_valid(raise_exception=True)

    request.user.set_password(serializer.validated_data["passwordNueva"])
    request.user.save(update_fields=["password", "actualizado_en"])
    update_session_auth_hash(request, request.user)
    cerrar_sesiones_usuario(
        request.user,
        excepto=sesion_actual(request),
        motivo=SesionUsuario.MotivoCierre.CAMBIO_PASSWORD,
    )
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.AUTH,
        accion=EventoActividad.Accion.CAMBIO_PASSWORD,
        usuario=request.user,
        referencia=request.user.username,
        detalle="Cambió su contraseña.",
    )
    return Response({"detail": "Contraseña actualizada correctamente."})


# ---------------------------------------------------------------------------
# Catálogos (administración)
# ---------------------------------------------------------------------------
@extend_schema(
    methods=["GET"],
    responses={200: FacultadSerializer(many=True)},
    description=listados.DESCRIPCION_LISTADO,
    parameters=listados.parametros_listado(
        listados.SEARCH_PARAM,
        OpenApiParameter(
            "activo",
            OpenApiTypes.BOOL,
            description="Filtrar por facultades activas o inactivas.",
        ),
    ),
    tags=["Catálogos"],
    operation_id="facultades_list",
)
@extend_schema(
    methods=["POST"],
    request=FacultadSerializer,
    responses={201: FacultadSerializer, 400: OpenApiTypes.OBJECT},
    tags=["Catálogos"],
    operation_id="facultades_create",
)
@api_view(["GET", "POST"])
@permission_classes([AdminParaEscritura])
def facultades_api(request):
    if request.method == "GET":
        facultades = facultades_visibles(request.user)
        facultades = listados.filtrar_texto(request, facultades, ["nombre"])
        activo = str(request.query_params.get("activo", "")).strip().lower()
        if activo:
            if activo not in {"true", "false", "1", "0"}:
                return Response(
                    {"activo": "Debe indicar true o false."},
                    status=status.HTTP_400_BAD_REQUEST,
                )
            facultades = facultades.filter(activo=activo in {"true", "1"})
        return listados.respuesta_listado(request, facultades, FacultadSerializer)

    serializer = FacultadSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    facultad = serializer.save()
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.FACULTAD,
        accion=EventoActividad.Accion.CREAR,
        referencia=facultad.codigo or facultad.nombre,
        detalle="Creó una facultad.",
        objeto=facultad,
        metadata={"campos": _campos_modificados(request)},
    )
    return Response(serializer.data, status=status.HTTP_201_CREATED)


@extend_schema(
    methods=["GET"],
    responses={200: FacultadSerializer},
    tags=["Catálogos"],
    operation_id="facultades_retrieve",
)
@extend_schema(
    methods=["PATCH"],
    request=FacultadSerializer,
    responses={200: FacultadSerializer, 400: OpenApiTypes.OBJECT},
    tags=["Catálogos"],
    operation_id="facultades_partial_update",
)
@extend_schema(
    methods=["PUT"],
    request=FacultadSerializer,
    responses={200: FacultadSerializer, 400: OpenApiTypes.OBJECT},
    tags=["Catálogos"],
    operation_id="facultades_update",
)
@api_view(["GET", "PATCH", "PUT"])
@permission_classes([AdminParaEscritura])
def facultad_detalle_api(request, pk):
    facultad = get_object_or_404(facultades_visibles(request.user), pk=pk)
    if request.method == "GET":
        return Response(FacultadSerializer(facultad).data)

    serializer = FacultadSerializer(
        facultad,
        data=request.data,
        partial=request.method == "PATCH",
    )
    serializer.is_valid(raise_exception=True)
    facultad = serializer.save()
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.FACULTAD,
        accion=EventoActividad.Accion.ACTUALIZAR,
        referencia=facultad.codigo or facultad.nombre,
        detalle="Actualizó una facultad.",
        objeto=facultad,
        metadata={"campos_modificados": _campos_modificados(request)},
    )
    return Response(serializer.data)


@extend_schema(
    responses={200: UsuarioResumenSerializer(many=True)},
    description=listados.DESCRIPCION_LISTADO,
    parameters=listados.parametros_listado(
        listados.SEARCH_PARAM, listados.FACULTAD_PARAM
    ),
    tags=["Catálogos"],
    operation_id="tecnicos_list",
)
@api_view(["GET"])
@permission_classes([EsAdministrador])
def tecnicos_api(request):
    tecnicos = Usuario.objects.filter(
        rol=Usuario.Rol.TECNICO, is_active=True
    ).prefetch_related("facultades").order_by(
        "first_name", "last_name", "username"
    )
    tecnicos = listados.filtrar_facultad(
        request, tecnicos, "facultades", directa=True
    )
    tecnicos = listados.filtrar_texto(
        request,
        tecnicos,
        ["username", "first_name", "last_name", "email"],
    )
    return listados.respuesta_listado(
        request, tecnicos, UsuarioResumenSerializer
    )


# ---------------------------------------------------------------------------
# Equipos
# ---------------------------------------------------------------------------
@extend_schema(
    methods=["GET"],
    responses={200: EquipoSerializer(many=True)},
    description=listados.DESCRIPCION_LISTADO,
    parameters=listados.parametros_listado(
        listados.SEARCH_PARAM,
        listados.TIPO_PARAM,
        listados.ESTADO_PARAM,
        listados.FACULTAD_PARAM,
    ),
    tags=["Equipos"],
    operation_id="equipos_list",
)
@extend_schema(
    methods=["POST"],
    request=EquipoSerializer,
    responses={201: EquipoSerializer, 400: OpenApiTypes.OBJECT, 409: OpenApiTypes.OBJECT},
    tags=["Equipos"],
    operation_id="equipos_create",
)
@api_view(["GET", "POST"])
@permission_classes([AdminParaEscritura])
def equipos_api(request):
    if request.method == "GET":
        equipos = equipos_visibles(request.user).select_related("facultad")
        equipos = listados.filtrar_facultad(request, equipos)
        equipos = listados.filtrar_texto(
            request,
            equipos,
            [
                "codigo_identificacion",
                "marca",
                "modelo",
                "numero_serie",
                "ubicacion",
                "observaciones",
            ],
        )
        equipos = listados.filtrar_choice(
            request, equipos, "tipo", "tipo", Equipo.Tipo.values
        )
        equipos = listados.filtrar_choice(
            request, equipos, "estado", "estado", Equipo.Estado.values
        )
        return listados.respuesta_listado(request, equipos, EquipoSerializer)

    serializer = EquipoSerializer(
        data=request.data, context={"request": request}
    )
    serializer.is_valid(raise_exception=True)
    try:
        equipo = serializer.save()
    except IntegrityError:
        return Response(
            {
                "detail": (
                    "No se pudo guardar el equipo: el código o el número de "
                    "serie ya existen."
                )
            },
            status=status.HTTP_409_CONFLICT,
        )
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.EQUIPO,
        accion=EventoActividad.Accion.CREAR,
        referencia=equipo.codigo_identificacion,
        detalle="Registró un equipo en el inventario.",
        objeto=equipo,
        metadata={"campos": _campos_modificados(request)},
    )
    return Response(serializer.data, status=status.HTTP_201_CREATED)


@extend_schema(
    responses={200: EquipoSerializer(many=True)},
    description=listados.DESCRIPCION_LISTADO,
    parameters=listados.parametros_listado(
        listados.SEARCH_PARAM,
        listados.TIPO_PARAM,
    ),
    tags=["Equipos"],
    operation_id="equipos_disponibles",
)
@api_view(["GET"])
@permission_classes([EsAdministrador])
def equipos_disponibles_api(request):
    equipos = _equipos_disponibles()
    equipos = listados.filtrar_texto(
        request,
        equipos,
        ["codigo_identificacion", "marca", "modelo", "numero_serie"],
    )
    equipos = listados.filtrar_choice(
        request, equipos, "tipo", "tipo", Equipo.Tipo.values
    )
    return listados.respuesta_listado(request, equipos, EquipoSerializer)


def _equipos_disponibles(queryset=None):
    """Equipos operativos sin una asignación activa.

    Se usa una subconsulta y no ``exclude(asignaciones__...)`` porque el
    ``exclude`` de una relación multivaluada con ``isnull`` también descarta
    los equipos que nunca tuvieron asignaciones (LEFT JOIN + NOT NULL).
    """
    ocupados = Asignacion.objects.filter(
        fecha_devolucion__isnull=True
    ).values("equipo_id")
    equipos = queryset if queryset is not None else Equipo.objects.all()
    return (
        equipos.filter(estado=Equipo.Estado.OPERATIVO)
        .exclude(pk__in=ocupados)
        .order_by("codigo_identificacion")
    )


@extend_schema(
    methods=["GET"],
    responses={200: EquipoSerializer},
    tags=["Equipos"],
    operation_id="equipos_retrieve",
)
@extend_schema(
    methods=["PATCH"],
    request=EquipoSerializer,
    responses={200: EquipoSerializer, 400: OpenApiTypes.OBJECT, 409: OpenApiTypes.OBJECT},
    tags=["Equipos"],
    operation_id="equipos_partial_update",
)
@extend_schema(
    methods=["PUT"],
    request=EquipoSerializer,
    responses={200: EquipoSerializer, 400: OpenApiTypes.OBJECT, 409: OpenApiTypes.OBJECT},
    tags=["Equipos"],
    operation_id="equipos_update",
)
@api_view(["GET", "PATCH", "PUT"])
@permission_classes([AdminParaEscritura])
def equipo_detalle_api(request, codigo):
    codigo = str(codigo or "").strip().upper()
    equipo = get_object_or_404(
        equipos_visibles(request.user).select_related("facultad"),
        codigo_identificacion=codigo,
    )
    if request.method == "GET":
        return Response(EquipoSerializer(equipo).data)

    serializer = EquipoSerializer(
        equipo,
        data=request.data,
        partial=request.method == "PATCH",
        context={"request": request},
    )
    serializer.is_valid(raise_exception=True)
    try:
        equipo = serializer.save()
    except IntegrityError:
        return Response(
            {
                "detail": (
                    "No se pudo actualizar el equipo: el código o el número "
                    "de serie ya existen."
                )
            },
            status=status.HTTP_409_CONFLICT,
        )
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.EQUIPO,
        accion=EventoActividad.Accion.ACTUALIZAR,
        referencia=equipo.codigo_identificacion,
        detalle="Actualizó datos de un equipo.",
        objeto=equipo,
        metadata={"campos_modificados": _campos_modificados(request)},
    )
    return Response(serializer.data)


def _ficha_equipo(equipo: Equipo, usuario) -> dict:
    activa = (
        equipo.asignaciones.filter(fecha_devolucion__isnull=True)
        .select_related(
            "responsable__facultad",
            "equipo__facultad",
            "registrado_por",
            "devuelto_por",
        )
        .first()
    )
    historial = equipo.mantenimientos.select_related(
        "equipo__facultad", "tecnico", "registrado_por"
    )
    if usuario.es_tecnico:
        historial = historial.filter(
            Q(tecnico=usuario) | Q(registrado_por=usuario)
        )
    elif usuario.es_solicitante:
        historial = historial.none()
    return {
        "equipo": EquipoSerializer(equipo).data,
        "asignacionActiva": (
            AsignacionSerializer(activa).data if activa else None
        ),
        "historial": MantenimientoSerializer(historial, many=True).data,
    }


@extend_schema(
    responses={200: OpenApiTypes.OBJECT, 404: OpenApiTypes.OBJECT},
    tags=["Escáner"],
    operation_id="escaner_ficha",
)
@api_view(["GET"])
@permission_classes([IsAuthenticated])
def escaner_api(request, codigo):
    codigo = str(codigo or "").strip().upper()
    equipo = (
        equipos_visibles(request.user)
        .select_related("facultad")
        .filter(codigo_identificacion__iexact=codigo)
        .first()
    )
    if equipo is None:
        raise NotFound(
            "El equipo no existe o no está disponible para tu cuenta."
        )
    return Response(_ficha_equipo(equipo, request.user))


# ---------------------------------------------------------------------------
# Asignaciones
# ---------------------------------------------------------------------------
@extend_schema(
    methods=["GET"],
    responses={200: AsignacionSerializer(many=True)},
    description=listados.DESCRIPCION_LISTADO,
    parameters=listados.parametros_listado(
        listados.SEARCH_PARAM,
        listados.ESTADO_PARAM,
        listados.FACULTAD_PARAM,
    ),
    tags=["Asignaciones"],
    operation_id="asignaciones_list",
)
@extend_schema(
    methods=["POST"],
    request=AsignacionSerializer,
    responses={201: AsignacionSerializer, 400: OpenApiTypes.OBJECT, 409: OpenApiTypes.OBJECT},
    tags=["Asignaciones"],
    operation_id="asignaciones_create",
)
@api_view(["GET", "POST"])
@permission_classes([EsAdministrador])
def asignaciones_api(request):
    if request.method == "GET":
        asignaciones = Asignacion.objects.select_related(
            "equipo__facultad",
            "responsable__facultad",
            "registrado_por",
            "devuelto_por",
        ).all()
        asignaciones = listados.filtrar_facultad(
            request, asignaciones, "equipo__facultad"
        )
        asignaciones = listados.filtrar_texto(
            request,
            asignaciones,
            [
                "equipo__codigo_identificacion",
                "equipo__marca",
                "equipo__modelo",
                "responsable_nombre",
                "responsable__username",
                "responsable__first_name",
                "responsable__last_name",
                "responsable__email",
                "equipo__facultad__nombre",
            ],
        )
        asignaciones = listados.filtrar_estado_asignacion(
            request, asignaciones
        )
        return listados.respuesta_listado(
            request, asignaciones, AsignacionSerializer
        )

    serializer = AsignacionSerializer(
        data=request.data,
        context={"request": request},
    )
    serializer.is_valid(raise_exception=True)
    try:
        asignacion = serializer.save()
    except IntegrityError:
        return Response(
            {
                "detail": (
                    "El equipo ya tiene una asignación activa. Actualice la "
                    "pantalla e inténtelo de nuevo."
                )
            },
            status=status.HTTP_409_CONFLICT,
        )
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.ASIGNACION,
        accion=EventoActividad.Accion.CREAR,
        referencia=asignacion.equipo.codigo_identificacion,
        detalle="Registró una asignación de equipo.",
        objeto=asignacion,
        metadata={"campos": _campos_modificados(request)},
    )
    return Response(serializer.data, status=status.HTTP_201_CREATED)


@extend_schema(
    responses={200: AsignacionSerializer},
    tags=["Asignaciones"],
    operation_id="asignaciones_retrieve",
)
@api_view(["GET"])
@permission_classes([EsAdministrador])
def asignacion_detalle_api(request, pk):
    asignacion = get_object_or_404(
        Asignacion.objects.select_related(
            "equipo__facultad",
            "responsable__facultad",
            "registrado_por",
            "devuelto_por",
        ),
        pk=pk,
    )
    return Response(AsignacionSerializer(asignacion).data)


@extend_schema(
    request=DevolucionSerializer,
    responses={
        200: AsignacionSerializer,
        400: OpenApiTypes.OBJECT,
        409: OpenApiTypes.OBJECT,
    },
    tags=["Asignaciones"],
    operation_id="asignaciones_devolver",
)
@api_view(["POST"])
@permission_classes([EsAdministrador])
def devolver_asignacion_api(request, pk):
    try:
        with transaction.atomic():
            # No usar select_related con devuelto_por aquí: PostgreSQL no
            # permite FOR UPDATE sobre el lado nullable de un LEFT JOIN.
            asignacion = get_object_or_404(
                Asignacion.objects.select_for_update(),
                pk=pk,
            )
            serializer = DevolucionSerializer(
                asignacion,
                data=request.data,
            )
            serializer.is_valid(raise_exception=True)

            asignacion.fecha_devolucion = serializer.validated_data["fechaDevolucion"]
            asignacion.observaciones_devolucion = serializer.validated_data.get(
                "obsDevolucion", ""
            )
            asignacion.devuelto_por = request.user
            try:
                asignacion.full_clean()
            except DjangoValidationError as exc:
                return Response(
                    {"detail": exc.messages},
                    status=status.HTTP_400_BAD_REQUEST,
                )
            asignacion.save(
                update_fields=[
                    "fecha_devolucion",
                    "observaciones_devolucion",
                    "devuelto_por",
                    "actualizado_en",
                ]
            )
    except IntegrityError:
        return Response(
            {"detail": "No fue posible registrar la devolución."},
            status=status.HTTP_409_CONFLICT,
        )
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.ASIGNACION,
        accion=EventoActividad.Accion.DEVOLVER,
        referencia=asignacion.equipo.codigo_identificacion,
        detalle="Registró la devolución de un equipo.",
        objeto=asignacion,
        metadata={"campos": _campos_modificados(request)},
    )
    return Response(AsignacionSerializer(asignacion).data)


# ---------------------------------------------------------------------------
# Mantenimientos
# ---------------------------------------------------------------------------
@extend_schema(
    methods=["GET"],
    responses={200: MantenimientoSerializer(many=True)},
    description=listados.DESCRIPCION_LISTADO,
    parameters=listados.parametros_listado(
        listados.SEARCH_PARAM,
        listados.TIPO_PARAM,
        listados.RESULTADO_PARAM,
        listados.TECNICO_PARAM,
        listados.FACULTAD_PARAM,
    ),
    tags=["Mantenimientos"],
    operation_id="mantenimientos_list",
)
@extend_schema(
    methods=["POST"],
    request=MantenimientoSerializer,
    responses={201: MantenimientoSerializer, 400: OpenApiTypes.OBJECT, 409: OpenApiTypes.OBJECT},
    tags=["Mantenimientos"],
    operation_id="mantenimientos_create",
)
@api_view(["GET", "POST"])
@permission_classes([EsAdminOTecnico])
def mantenimientos_api(request):
    if request.method == "GET":
        mantenimientos = Mantenimiento.objects.select_related(
            "equipo__facultad",
            "tecnico",
            "registrado_por",
        )
        if request.user.es_tecnico:
            # Un técnico consulta las intervenciones donde es responsable o las que registró.
            mantenimientos = mantenimientos.filter(
                Q(tecnico=request.user) | Q(registrado_por=request.user)
            )
        mantenimientos = listados.filtrar_facultad(
            request, mantenimientos, "equipo__facultad"
        )
        mantenimientos = listados.filtrar_texto(
            request,
            mantenimientos,
            [
                "equipo__codigo_identificacion",
                "descripcion",
                "observaciones",
                "tecnico__username",
                "tecnico__first_name",
                "tecnico__last_name",
            ],
        )
        mantenimientos = listados.filtrar_choice(
            request,
            mantenimientos,
            "tipo",
            "tipo",
            Mantenimiento.Tipo.values,
        )
        mantenimientos = listados.filtrar_choice(
            request,
            mantenimientos,
            "resultado",
            "resultado",
            Equipo.Estado.values,
        )
        mantenimientos = listados.filtrar_tecnico(
            request, mantenimientos, "tecnico"
        )
        return listados.respuesta_listado(
            request, mantenimientos, MantenimientoSerializer
        )

    data = request.data.copy()
    if request.user.rol == Usuario.Rol.TECNICO:
        # Un técnico no puede atribuir la intervención a otro compañero.
        data["tecnico"] = request.user.username

    serializer = MantenimientoSerializer(
        data=data,
        context={"request": request},
    )
    serializer.is_valid(raise_exception=True)
    try:
        mantenimiento = serializer.save()
    except IntegrityError:
        return Response(
            {"detail": "No fue posible registrar la intervención."},
            status=status.HTTP_409_CONFLICT,
        )
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.MANTENIMIENTO,
        accion=EventoActividad.Accion.REGISTRAR,
        referencia=mantenimiento.equipo.codigo_identificacion,
        detalle="Registró una intervención de mantenimiento.",
        objeto=mantenimiento,
        metadata={"campos": _campos_modificados(request)},
    )
    return Response(serializer.data, status=status.HTTP_201_CREATED)


@extend_schema(
    responses={200: MantenimientoSerializer},
    tags=["Mantenimientos"],
    operation_id="mantenimientos_retrieve",
)
@api_view(["GET"])
@permission_classes([EsAdminOTecnico])
def mantenimiento_detalle_api(request, pk):
    mantenimientos = Mantenimiento.objects.select_related(
        "equipo__facultad",
        "tecnico",
        "registrado_por",
    )
    if request.user.es_tecnico:
        # Un técnico no puede consultar intervenciones de otros.
        mantenimientos = mantenimientos.filter(
            Q(tecnico=request.user) | Q(registrado_por=request.user)
        )
    mantenimiento = get_object_or_404(mantenimientos, pk=pk)
    return Response(MantenimientoSerializer(mantenimiento).data)


# ---------------------------------------------------------------------------
# Estadísticas del tablero
# ---------------------------------------------------------------------------
MESES_CORTOS = (
    "ene",
    "feb",
    "mar",
    "abr",
    "may",
    "jun",
    "jul",
    "ago",
    "sep",
    "oct",
    "nov",
    "dic",
)


def _conteo_por_choices(choices, valores):
    """Convierte un diccionario {código: total} en una lista con etiquetas."""
    return [
        {"codigo": codigo, "etiqueta": etiqueta, "total": valores.get(codigo, 0)}
        for codigo, etiqueta in choices
    ]


def _actividad_mensual(queryset, limite=6):
    """Totales por mes de los últimos ``limite`` meses con registros.

    Se usan los meses con actividad (y no una ventana fija desde hoy) para que
    el tablero siga siendo útil aunque la base tenga periodos sin registros.
    """
    filas = (
        queryset.annotate(mes=TruncMonth("fecha"))
        .values("mes")
        .annotate(total=Count("id"))
        .order_by("mes")
    )
    filas = [fila for fila in filas if fila["mes"]][-limite:]
    return [
        {
            "mes": f"{fila['mes'].year:04d}-{fila['mes'].month:02d}",
            "etiqueta": (
                f"{MESES_CORTOS[fila['mes'].month - 1]} "
                f"{fila['mes'].year % 100:02d}"
            ),
            "total": fila["total"],
        }
        for fila in filas
    ]


def _resumen_mantenimientos(queryset):
    """Indicadores de mantenimiento reutilizables por ambos roles."""
    conteo_tipos = dict(
        queryset.values_list("tipo").annotate(total=Count("id"))
    )
    return {
        "total": queryset.count(),
        "revisiones": queryset.filter(
            tipo=Mantenimiento.Tipo.REVISION
        ).count(),
        "reparaciones": queryset.filter(
            tipo=Mantenimiento.Tipo.REPARACION
        ).count(),
        "operativos": queryset.filter(
            resultado=Equipo.Estado.OPERATIVO
        ).count(),
        "porTipo": _conteo_por_choices(Mantenimiento.Tipo.choices, conteo_tipos),
        "porMes": _actividad_mensual(queryset),
        "recientes": [
            _evento_mantenimiento(mantenimiento)
            for mantenimiento in (
                queryset.select_related("equipo__facultad", "tecnico")
                .order_by("-fecha", "-id")[:5]
            )
        ],
    }


def _evento_mantenimiento(mantenimiento):
    return {
        "tipo": "mantenimiento",
        "fecha": mantenimiento.fecha.isoformat(),
        "titulo": mantenimiento.equipo.codigo_identificacion,
        "detalle": mantenimiento.get_tipo_display(),
        "responsable": mantenimiento.tecnico.nombre_completo,
        "resultado": mantenimiento.get_resultado_display(),
        "facultad": (
            mantenimiento.equipo.facultad.nombre
            if mantenimiento.equipo.facultad_id
            else "Sin facultad"
        ),
    }


def _actividad_reciente(limite=6, equipos=None):
    """Mezcla las últimas intervenciones y asignaciones del sistema."""
    equipos_qs = equipos if equipos is not None else Equipo.objects.all()
    eventos = [
        _evento_mantenimiento(mantenimiento)
        for mantenimiento in (
            Mantenimiento.objects.filter(equipo__in=equipos_qs)
            .select_related("equipo__facultad", "tecnico")
            .order_by("-fecha", "-id")[:limite]
        )
    ]
    eventos.extend(
        {
            "tipo": "asignacion",
            "fecha": asignacion.fecha_entrega.isoformat(),
            "titulo": asignacion.equipo.codigo_identificacion,
            "detalle": (
                "Asignado a "
                f"{asignacion.responsable_nombre or 'Sin responsable'}"
            ),
            "responsable": (
                asignacion.equipo.ubicacion or "Sin ubicación registrada"
            ),
            "resultado": "Activa" if asignacion.activa else "Devuelta",
            "facultad": (
                asignacion.equipo.facultad.nombre
                if asignacion.equipo.facultad_id
                else "Sin facultad"
            ),
        }
        for asignacion in (
            Asignacion.objects.filter(equipo__in=equipos_qs)
            .select_related("equipo__facultad", "responsable")
            .order_by("-fecha_entrega", "-id")[:limite]
        )
    )
    eventos.sort(key=lambda evento: (evento["fecha"], evento["tipo"]), reverse=True)
    return eventos[:limite]


@extend_schema(
    responses={200: OpenApiTypes.OBJECT},
    tags=["Dashboard"],
    operation_id="estadisticas_facultades",
)
@api_view(["GET"])
@permission_classes([EsAdministrador])
def estadisticas_facultades_api(request):
    equipos = Equipo.objects.all()
    ocupados = Asignacion.objects.filter(
        fecha_devolucion__isnull=True
    ).values("equipo_id")
    disponibles = dict(
        _equipos_disponibles(equipos)
        .values("facultad_id")
        .annotate(total=Count("id"))
        .values_list("facultad_id", "total")
    )
    filas = {
        fila["facultad_id"]: fila
        for fila in equipos.values("facultad_id").annotate(
            total=Count("id"),
            operativos=Count(
                "id", filter=Q(estado=Equipo.Estado.OPERATIVO)
            ),
            enMantenimiento=Count(
                "id", filter=Q(estado=Equipo.Estado.EN_REPARACION)
            ),
            dadosDeBaja=Count(
                "id", filter=Q(estado=Equipo.Estado.DADO_DE_BAJA)
            ),
        )
    }
    resultado = []
    for facultad in Facultad.objects.all():
        fila = filas.get(facultad.pk, {})
        resultado.append(
            {
                "facultadId": facultad.pk,
                "facultadCodigo": facultad.codigo,
                "facultadNombre": facultad.nombre,
                "activo": facultad.activo,
                "total": fila.get("total", 0),
                "operativos": fila.get("operativos", 0),
                "enMantenimiento": fila.get("enMantenimiento", 0),
                "dadosDeBaja": fila.get("dadosDeBaja", 0),
                "disponibles": disponibles.get(facultad.pk, 0),
            }
        )
    sin_facultad = filas.get(None)
    if sin_facultad:
        resultado.append(
            {
                "facultadId": None,
                "facultadCodigo": None,
                "facultadNombre": "Sin facultad",
                "activo": False,
                "total": sin_facultad["total"],
                "operativos": sin_facultad["operativos"],
                "enMantenimiento": sin_facultad["enMantenimiento"],
                "dadosDeBaja": sin_facultad["dadosDeBaja"],
                "disponibles": disponibles.get(None, 0),
            }
        )
    return Response(resultado)


@extend_schema(
    responses={200: OpenApiTypes.OBJECT},
    tags=["Dashboard"],
    operation_id="estadisticas",
)
@api_view(["GET"])
@permission_classes([IsAuthenticated])
def estadisticas_api(request):
    if request.user.es_solicitante:
        activas = Asignacion.objects.filter(
            responsable=request.user,
            fecha_devolucion__isnull=True,
        ).count()
        solicitudes_qs = SolicitudMantenimiento.objects.filter(
            solicitante=request.user
        )
        equipos_qs = equipos_visibles(request.user)
        total_facultad = equipos_qs.count()
        operativos_facultad = equipos_qs.filter(
            estado=Equipo.Estado.OPERATIVO
        ).count()
        return Response(
            {
                "alcance": "solicitante",
                "equiposAsignados": activas,
                "inventario": {
                    "total": total_facultad,
                    "operativos": operativos_facultad,
                    "enMantenimiento": equipos_qs.filter(
                        estado=Equipo.Estado.EN_REPARACION
                    ).count(),
                    "dadosDeBaja": equipos_qs.filter(
                        estado=Equipo.Estado.DADO_DE_BAJA
                    ).count(),
                },
                "solicitudes": {
                    "total": solicitudes_qs.count(),
                    "pendientes": solicitudes_qs.filter(
                        estado=SolicitudMantenimiento.Estado.PENDIENTE
                    ).count(),
                    "enProceso": solicitudes_qs.filter(
                        estado=SolicitudMantenimiento.Estado.EN_PROCESO
                    ).count(),
                    "resueltas": solicitudes_qs.filter(
                        estado=SolicitudMantenimiento.Estado.RESUELTA
                    ).count(),
                },
                "recientes": SolicitudMantenimientoSerializer(
                    solicitudes_qs.select_related("equipo__facultad", "tecnico_asignado")[:5],
                    many=True,
                ).data,
            }
        )

    equipos_qs = equipos_visibles(request.user).select_related("facultad")
    equipos_qs = listados.filtrar_facultad(request, equipos_qs)
    total_equipos = equipos_qs.count()
    operativos = equipos_qs.filter(estado=Equipo.Estado.OPERATIVO).count()
    reparacion = equipos_qs.filter(
        estado=Equipo.Estado.EN_REPARACION
    ).count()
    baja = equipos_qs.filter(estado=Equipo.Estado.DADO_DE_BAJA).count()
    conteo_tipos = dict(
        equipos_qs.values_list("tipo").annotate(total=Count("id"))
    )

    equipos = {
        "total": total_equipos,
        "operativos": operativos,
        "reparacion": reparacion,
        "baja": baja,
        "porcentajeOperativo": (
            round(operativos * 100 / total_equipos) if total_equipos else 0
        ),
        "porTipo": _conteo_por_choices(Equipo.Tipo.choices, conteo_tipos),
    }

    mantenimientos = Mantenimiento.objects.all()
    if request.user.es_tecnico:
        # El técnico solo ve sus propios indicadores (asignados o registrados);
        # el estado general de los equipos es contexto de su trabajo diario.
        mantenimientos = mantenimientos.filter(
            Q(tecnico=request.user) | Q(registrado_por=request.user)
        )
        mantenimientos = listados.filtrar_facultad(
            request, mantenimientos, "equipo__facultad"
        )
        return Response(
            {
                "alcance": "tecnico",
                "equipos": equipos,
                "mantenimientos": _resumen_mantenimientos(mantenimientos),
                "actividad": [
                    _evento_mantenimiento(mantenimiento)
                    for mantenimiento in (
                        mantenimientos.select_related("equipo__facultad", "tecnico")
                        .order_by("-fecha", "-id")[:5]
                    )
                ],
            }
        )

    mantenimientos = listados.filtrar_facultad(
        request, mantenimientos, "equipo__facultad"
    )
    hoy = timezone.localdate()
    asignaciones_base = Asignacion.objects.filter(equipo__in=equipos_qs)
    activas = asignaciones_base.filter(fecha_devolucion__isnull=True)
    disponibles = _equipos_disponibles(equipos_qs).count()
    total_asignaciones = asignaciones_base.count()
    total_activas = activas.count()
    vencidas = activas.filter(fecha_devolucion_prevista__lt=hoy).count()
    por_vencer = activas.filter(
        fecha_devolucion_prevista__gte=hoy,
        fecha_devolucion_prevista__lte=hoy + timedelta(days=7),
    ).count()
    responsables = [
        {
            "nombre": fila["responsable_nombre"] or "Sin responsable",
            "total": fila["total"],
        }
        for fila in (
            activas.values("responsable_nombre")
            .annotate(total=Count("id"))
            .order_by("-total", "responsable_nombre")[:5]
        )
    ]
    tecnicos = [
        {
            "username": fila["tecnico__username"],
            "nombre": (
                f"{fila['tecnico__first_name']} "
                f"{fila['tecnico__last_name']}"
            ).strip()
            or fila["tecnico__username"],
            "total": fila["total"],
        }
        for fila in (
            mantenimientos.values(
                "tecnico__username",
                "tecnico__first_name",
                "tecnico__last_name",
            )
            .annotate(total=Count("id"))
            .order_by("-total", "tecnico__username")[:5]
        )
    ]
    resumen_usuarios = {
        "total": Usuario.objects.count(),
        "activos": Usuario.objects.filter(is_active=True).count(),
        "administradores": Usuario.objects.filter(
            Q(rol=Usuario.Rol.ADMIN) | Q(is_superuser=True)
        )
        .distinct()
        .count(),
        "tecnicos": Usuario.objects.filter(
            rol=Usuario.Rol.TECNICO, is_active=True
        ).count(),
    }

    return Response(
        {
            "alcance": "administrador",
            "equipos": equipos,
            "asignaciones": {
                "disponibles": disponibles,
                "asignados": activas.values("equipo_id").distinct().count(),
                "activas": total_activas,
                "devueltas": total_asignaciones - total_activas,
                "vencidas": vencidas,
                "porVencer": por_vencer,
                "tasaDevolucion": (
                    round(
                        (total_asignaciones - total_activas)
                        * 100
                        / total_asignaciones
                    )
                    if total_asignaciones
                    else 0
                ),
            },
            "mantenimientos": _resumen_mantenimientos(mantenimientos),
            "responsables": responsables,
            "tecnicos": tecnicos,
            "usuarios": resumen_usuarios,
            "actividad": _actividad_reciente(equipos=equipos_qs),
        }
    )


# ---------------------------------------------------------------------------
# Usuarios (solo administración)
# ---------------------------------------------------------------------------
@extend_schema(
    methods=["GET"],
    responses={200: UsuarioAdminSerializer(many=True)},
    description=listados.DESCRIPCION_LISTADO,
    parameters=listados.parametros_listado(
        listados.SEARCH_PARAM,
        listados.ROL_PARAM,
        listados.FACULTAD_PARAM,
    ),
    tags=["Usuarios"],
    operation_id="usuarios_list",
)
@extend_schema(
    methods=["POST"],
    request=UsuarioAdminSerializer,
    responses={201: UsuarioAdminSerializer, 400: OpenApiTypes.OBJECT},
    tags=["Usuarios"],
    operation_id="usuarios_create",
)
@api_view(["GET", "POST"])
@permission_classes([EsAdministrador])
def usuarios_api(request):
    if request.method == "GET":
        usuarios = (
            Usuario.objects.select_related("facultad")
            .prefetch_related("facultades")
            .order_by("username")
        )
        facultad_filtro = str(request.query_params.get("facultad", "")).strip()
        if facultad_filtro:
            try:
                facultad_id = int(facultad_filtro)
            except (TypeError, ValueError):
                raise ValidationError(
                    {"facultad": "Debe indicar un ID de facultad válido."}
                )
            usuarios = usuarios.filter(
                Q(facultad_id=facultad_id) | Q(facultades__id=facultad_id)
            ).distinct()
        usuarios = listados.filtrar_texto(
            request,
            usuarios,
            [
                "username",
                "first_name",
                "last_name",
                "email",
                "facultades__nombre",
                "facultad__nombre",
            ],
        )
        usuarios = listados.filtrar_choice(
            request, usuarios, "rol", "rol", Usuario.Rol.values
        )
        return listados.respuesta_listado(
            request, usuarios, UsuarioAdminSerializer
        )

    serializer = UsuarioAdminSerializer(
        data=request.data,
        context={"request": request},
    )
    serializer.is_valid(raise_exception=True)
    usuario = serializer.save()
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.USUARIO,
        accion=EventoActividad.Accion.CREAR,
        referencia=usuario.username,
        detalle="Creó una cuenta de usuario.",
        objeto=usuario,
        metadata={"campos": _campos_modificados(request)},
    )
    return Response(serializer.data, status=status.HTTP_201_CREATED)


@extend_schema(
    methods=["GET"],
    responses={200: UsuarioAdminSerializer},
    tags=["Usuarios"],
    operation_id="usuarios_retrieve",
)
@extend_schema(
    methods=["PATCH"],
    request=UsuarioAdminSerializer,
    responses={200: UsuarioAdminSerializer, 400: OpenApiTypes.OBJECT},
    tags=["Usuarios"],
    operation_id="usuarios_partial_update",
)
@api_view(["GET", "PATCH"])
@permission_classes([EsAdministrador])
def usuario_detalle_api(request, username):
    usuario = get_object_or_404(Usuario, username=username)

    if request.method == "GET":
        return Response(UsuarioAdminSerializer(usuario).data)

    serializer = UsuarioAdminSerializer(
        usuario,
        data=request.data,
        partial=True,
        context={"request": request},
    )
    serializer.is_valid(raise_exception=True)
    usuario = serializer.save()
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.USUARIO,
        accion=EventoActividad.Accion.ACTUALIZAR,
        referencia=usuario.username,
        detalle="Actualizó una cuenta de usuario.",
        objeto=usuario,
        metadata={"campos_modificados": _campos_modificados(request)},
    )
    return Response(serializer.data)


# ---------------------------------------------------------------------------
# Mis equipos y Solicitudes de mantenimiento (Solicitante / TI)
# ---------------------------------------------------------------------------
@extend_schema(
    responses={200: AsignacionSerializer(many=True)},
    description=listados.DESCRIPCION_LISTADO,
    parameters=listados.parametros_listado(listados.SEARCH_PARAM),
    tags=["Solicitante"],
    operation_id="mis_equipos_list",
)
@api_view(["GET"])
@permission_classes([IsAuthenticated])
def mis_equipos_api(request):
    asignaciones = (
        Asignacion.objects.filter(
            responsable=request.user,
            fecha_devolucion__isnull=True,
        )
        .select_related(
            "equipo__facultad",
            "responsable__facultad",
            "registrado_por",
            "devuelto_por",
        )
        .order_by("-fecha_entrega", "-id")
    )
    asignaciones = listados.filtrar_texto(
        request,
        asignaciones,
        [
            "equipo__codigo_identificacion",
            "equipo__marca",
            "equipo__modelo",
        ],
    )
    return listados.respuesta_listado(
        request, asignaciones, AsignacionSerializer
    )


@extend_schema(
    methods=["GET"],
    responses={200: SolicitudMantenimientoSerializer(many=True)},
    description=listados.DESCRIPCION_LISTADO,
    parameters=listados.parametros_listado(
        listados.SEARCH_PARAM,
        listados.ESTADO_PARAM,
        listados.PRIORIDAD_PARAM,
        listados.TECNICO_PARAM,
        listados.FACULTAD_PARAM,
    ),
    tags=["Solicitudes"],
    operation_id="solicitudes_list",
)
@extend_schema(
    methods=["POST"],
    request=SolicitudMantenimientoSerializer,
    responses={
        201: SolicitudMantenimientoSerializer,
        400: OpenApiTypes.OBJECT,
        403: OpenApiTypes.OBJECT,
    },
    tags=["Solicitudes"],
    operation_id="solicitudes_create",
)
@api_view(["GET", "POST"])
@permission_classes([IsAuthenticated])
def solicitudes_api(request):
    if request.method == "GET":
        solicitudes = solicitudes_visibles(request.user)
        solicitudes = listados.filtrar_facultad(
            request, solicitudes, "equipo__facultad"
        )
        solicitudes = listados.filtrar_texto(
            request,
            solicitudes,
            [
                "equipo__codigo_identificacion",
                "descripcion",
                "solicitante__username",
                "solicitante__first_name",
                "solicitante__last_name",
                "tecnico_asignado__username",
            ],
        )
        solicitudes = listados.filtrar_choice(
            request,
            solicitudes,
            "estado",
            "estado",
            SolicitudMantenimiento.Estado.values,
        )
        solicitudes = listados.filtrar_choice(
            request,
            solicitudes,
            "prioridad",
            "prioridad",
            SolicitudMantenimiento.Prioridad.values,
        )
        solicitudes = listados.filtrar_tecnico(
            request, solicitudes, "tecnico_asignado"
        )
        return listados.respuesta_listado(
            request, solicitudes, SolicitudMantenimientoSerializer
        )

    if not (request.user.es_solicitante or request.user.es_admin):
        return Response(
            {
                "detail": (
                    "Solo un solicitante o administrador puede registrar "
                    "solicitudes de mantenimiento."
                )
            },
            status=status.HTTP_403_FORBIDDEN,
        )

    serializer = SolicitudMantenimientoSerializer(
        data=request.data,
        context={"request": request},
    )
    serializer.is_valid(raise_exception=True)
    solicitud = serializer.save()
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.SOLICITUD,
        accion=EventoActividad.Accion.CREAR,
        referencia=f"#{solicitud.pk}",
        detalle="Registró una solicitud de mantenimiento.",
        objeto=solicitud,
        metadata={"campos": _campos_modificados(request)},
    )
    return Response(serializer.data, status=status.HTTP_201_CREATED)


@extend_schema(
    methods=["GET"],
    responses={200: SolicitudMantenimientoSerializer},
    tags=["Solicitudes"],
    operation_id="solicitudes_retrieve",
)
@extend_schema(
    methods=["PATCH"],
    request=SolicitudMantenimientoSerializer,
    responses={200: SolicitudMantenimientoSerializer, 400: OpenApiTypes.OBJECT},
    tags=["Solicitudes"],
    operation_id="solicitudes_partial_update",
)
@api_view(["GET", "PATCH"])
@permission_classes([IsAuthenticated])
def solicitud_detalle_api(request, pk):
    solicitud = get_object_or_404(
        solicitudes_visibles(request.user),
        pk=pk,
    )
    if request.method == "GET":
        return Response(SolicitudMantenimientoSerializer(solicitud).data)

    serializer = SolicitudMantenimientoSerializer(
        solicitud,
        data=request.data,
        partial=True,
        context={"request": request},
    )
    serializer.is_valid(raise_exception=True)
    solicitud = serializer.save()
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.SOLICITUD,
        accion=EventoActividad.Accion.ACTUALIZAR,
        referencia=f"#{solicitud.pk}",
        detalle="Actualizó una solicitud de mantenimiento.",
        objeto=solicitud,
        metadata={"campos_modificados": _campos_modificados(request)},
    )
    return Response(serializer.data)


# ---------------------------------------------------------------------------
# Mi perfil (datos estrictamente del usuario autenticado)
# ---------------------------------------------------------------------------
def _tarjeta_perfil(clave, etiqueta, valor, icono, tono):
    return {
        "clave": clave,
        "etiqueta": etiqueta,
        "valor": valor,
        "icono": icono,
        "tono": tono,
    }


def _perfil_base(user):
    return {"usuario": PerfilUsuarioSerializer(user).data}


def _equipos_activos_usuario(user):
    return (
        Asignacion.objects.filter(
            responsable=user,
            fecha_devolucion__isnull=True,
        )
        .select_related(
            "equipo__facultad",
            "responsable__facultad",
            "registrado_por",
            "devuelto_por",
        )
        .order_by("-fecha_entrega", "-id")
    )


def _perfil_solicitante(user):
    equipos = list(_equipos_activos_usuario(user))
    solicitudes = list(
        SolicitudMantenimiento.objects.filter(solicitante=user)
        .select_related(
            "equipo__facultad",
            "solicitante",
            "tecnico_asignado",
            "mantenimiento",
        )
        .order_by("-creado_en", "-id")
    )
    return {
        **_perfil_base(user),
        "tarjetas": [
            _tarjeta_perfil(
                "equipos_activos",
                "Equipos a cargo",
                len(equipos),
                "bi-laptop",
                "iris",
            ),
            _tarjeta_perfil(
                "solicitudes_pendientes",
                "Solicitudes pendientes",
                sum(
                    1
                    for solicitud in solicitudes
                    if solicitud.estado == SolicitudMantenimiento.Estado.PENDIENTE
                ),
                "bi-hourglass-split",
                "ambar",
            ),
            _tarjeta_perfil(
                "solicitudes_proceso",
                "En proceso",
                sum(
                    1
                    for solicitud in solicitudes
                    if solicitud.estado
                    == SolicitudMantenimiento.Estado.EN_PROCESO
                ),
                "bi-tools",
                "azul",
            ),
            _tarjeta_perfil(
                "solicitudes_resueltas",
                "Resueltas",
                sum(
                    1
                    for solicitud in solicitudes
                    if solicitud.estado == SolicitudMantenimiento.Estado.RESUELTA
                ),
                "bi-check-circle",
                "menta",
            ),
        ],
        "equipos": AsignacionSerializer(equipos, many=True).data,
        "solicitudes": SolicitudMantenimientoSerializer(
            solicitudes[:8], many=True
        ).data,
        "solicitudesAsignadas": [],
        "intervenciones": [],
        "actividad": [],
    }


def _perfil_tecnico(user):
    intervenciones = Mantenimiento.objects.filter(
        Q(tecnico=user) | Q(registrado_por=user)
    )
    solicitudes_asignadas = (
        SolicitudMantenimiento.objects.filter(tecnico_asignado=user)
        .exclude(
            estado__in=(
                SolicitudMantenimiento.Estado.RESUELTA,
                SolicitudMantenimiento.Estado.CANCELADA,
            )
        )
        .select_related(
            "equipo__facultad",
            "solicitante",
            "tecnico_asignado",
            "mantenimiento",
        )
        .order_by("-creado_en", "-id")
    )
    hoy = timezone.localdate()
    intervenciones_mes = intervenciones.filter(
        fecha__year=hoy.year,
        fecha__month=hoy.month,
    ).count()
    equipos_atendidos = intervenciones.values("equipo_id").distinct().count()
    intervenciones_recientes = (
        intervenciones.select_related(
            "equipo",
            "tecnico",
            "registrado_por",
            "solicitud_origen",
        )
        .order_by("-fecha", "-id")[:8]
    )
    return {
        **_perfil_base(user),
        "tarjetas": [
            _tarjeta_perfil(
                "intervenciones",
                "Intervenciones",
                intervenciones.count(),
                "bi-clipboard-check",
                "iris",
            ),
            _tarjeta_perfil(
                "solicitudes_asignadas",
                "Solicitudes abiertas",
                solicitudes_asignadas.count(),
                "bi-life-preserver",
                "ambar",
            ),
            _tarjeta_perfil(
                "equipos_atendidos",
                "Equipos atendidos",
                equipos_atendidos,
                "bi-hdd-stack",
                "azul",
            ),
            _tarjeta_perfil(
                "intervenciones_mes",
                "Este mes",
                intervenciones_mes,
                "bi-calendar-check",
                "menta",
            ),
        ],
        "equipos": AsignacionSerializer(
            _equipos_activos_usuario(user), many=True
        ).data,
        "solicitudes": [],
        "solicitudesAsignadas": SolicitudMantenimientoSerializer(
            solicitudes_asignadas[:8], many=True
        ).data,
        "intervenciones": MantenimientoSerializer(
            intervenciones_recientes, many=True
        ).data,
        "actividad": [],
    }


def _perfil_admin(user):
    asignaciones = Asignacion.objects.filter(registrado_por=user)
    mantenimientos = Mantenimiento.objects.filter(
        Q(registrado_por=user) | Q(tecnico=user)
    )
    total_asignaciones = asignaciones.count()
    total_mantenimientos = mantenimientos.count()

    actividad = []
    for asignacion in asignaciones.select_related(
        "equipo", "responsable"
    ).order_by("-fecha_entrega", "-id")[:8]:
        actividad.append(
            {
                "tipo": "asignacion",
                "fecha": asignacion.fecha_entrega.isoformat(),
                "titulo": (
                    f"{asignacion.equipo.codigo_identificacion} · "
                    f"{asignacion.responsable_nombre or 'Sin responsable'}"
                ),
                "detalle": (
                    "Entrega de equipo"
                    if asignacion.activa
                    else "Asignación con devolución registrada"
                ),
                "resultado": "Activa" if asignacion.activa else "Devuelta",
                "resultadoCodigo": (
                    "ACTIVA" if asignacion.activa else "DEVUELTA"
                ),
                "icono": "bi-arrow-left-right",
            }
        )

    for mantenimiento in mantenimientos.select_related(
        "equipo__facultad", "tecnico", "solicitud_origen"
    ).order_by("-fecha", "-id")[:8]:
        descripcion_equipo = (
            f"{mantenimiento.equipo.get_tipo_display()} "
            f"{mantenimiento.equipo.marca} {mantenimiento.equipo.modelo}"
        ).strip()
        actividad.append(
            {
                "tipo": "mantenimiento",
                "fecha": mantenimiento.fecha.isoformat(),
                "titulo": (
                    f"{mantenimiento.equipo.codigo_identificacion} · "
                    f"{mantenimiento.tecnico.nombre_completo}"
                ),
                "detalle": (
                    f"{mantenimiento.get_tipo_display()} · "
                    f"{descripcion_equipo}"
                ),
                "resultado": mantenimiento.get_resultado_display(),
                "resultadoCodigo": mantenimiento.resultado,
                "icono": "bi-tools",
            }
        )

    actividad.sort(key=lambda item: item["fecha"], reverse=True)

    return {
        **_perfil_base(user),
        "tarjetas": [
            _tarjeta_perfil(
                "asignaciones_registradas",
                "Asignaciones registradas",
                total_asignaciones,
                "bi-arrow-left-right",
                "iris",
            ),
            _tarjeta_perfil(
                "mantenimientos_registrados",
                "Mantenimientos registrados",
                total_mantenimientos,
                "bi-tools",
                "ambar",
            ),
            _tarjeta_perfil(
                "acciones_registradas",
                "Acciones de equipos",
                total_asignaciones + total_mantenimientos,
                "bi-activity",
                "azul",
            ),
        ],
        "equipos": AsignacionSerializer(
            _equipos_activos_usuario(user), many=True
        ).data,
        "solicitudes": [],
        "solicitudesAsignadas": [],
        "intervenciones": [],
        "actividad": actividad[:8],
    }


def _perfil_completo(user):
    if user.es_admin:
        return _perfil_admin(user)
    if user.es_tecnico:
        return _perfil_tecnico(user)
    return _perfil_solicitante(user)


@extend_schema(
    methods=["get"],
    responses={200: OpenApiTypes.OBJECT},
    tags=["Perfil"],
    operation_id="perfil_me",
)
@extend_schema(
    methods=["patch"],
    request=PerfilEdicionSerializer,
    responses={200: OpenApiTypes.OBJECT, 400: OpenApiTypes.OBJECT},
    tags=["Perfil"],
    operation_id="perfil_editar",
)
@api_view(["GET", "PATCH"])
@permission_classes([IsAuthenticated])
def perfil_api(request):
    """Consulta y autoedición del perfil del usuario autenticado."""
    if request.method == "PATCH":
        serializer = PerfilEdicionSerializer(
            request.user,
            data=request.data,
            partial=True,
        )
        serializer.is_valid(raise_exception=True)
        serializer.save()
        registrar_evento(
            request,
            modulo=EventoActividad.Modulo.PERFIL,
            accion=EventoActividad.Accion.ACTUALIZAR,
            usuario=request.user,
            referencia=request.user.username,
            detalle="Actualizó sus datos de perfil.",
            metadata={"campos_modificados": _campos_modificados(request)},
        )
    return Response(_perfil_completo(request.user))


# ---------------------------------------------------------------------------
# Auditoría y trazabilidad (solo administración)
# ---------------------------------------------------------------------------
@extend_schema(
    responses={200: OpenApiTypes.OBJECT},
    tags=["Auditoría"],
    operation_id="auditoria_list",
    parameters=[
        listados.PAGE_PARAM,
        listados.PAGE_SIZE_PARAM,
        OpenApiParameter("tipo", OpenApiTypes.STR, description="Módulo del evento (alias de modulo)."),
        OpenApiParameter("modulo", OpenApiTypes.STR, description="Módulo del evento."),
        OpenApiParameter("usuario", OpenApiTypes.STR, description="Responsable o usuario relacionado."),
        OpenApiParameter("accion", OpenApiTypes.STR, description="Acción o resultado del evento."),
        OpenApiParameter("desde", OpenApiTypes.STR, description="Fecha inicial YYYY-MM-DD."),
        OpenApiParameter("hasta", OpenApiTypes.STR, description="Fecha final YYYY-MM-DD."),
    ],
)
@api_view(["GET"])
@permission_classes([EsAdministrador])
def auditoria_api(request):
    """Consolida la bitácora de trazabilidad del sistema para el administrador."""
    tipo_filtro = str(
        request.query_params.get("modulo") or request.query_params.get("tipo") or ""
    ).strip().lower()
    usuario_filtro = str(request.query_params.get("usuario") or "").strip().lower()
    accion_filtro = str(request.query_params.get("accion") or "").strip().lower()
    desde = str(request.query_params.get("desde") or "").strip()
    hasta = str(request.query_params.get("hasta") or "").strip()

    eventos = []

    for eq in Equipo.objects.select_related("facultad"):
        eventos.append(
            {
                "fecha": eq.actualizado_en.isoformat(),
                "modulo": "equipo",
                "accion": "actualizar",
                "moduloLabel": "Equipo",
                "referencia": eq.codigo_identificacion,
                "detalle": f"{eq.get_tipo_display()} {eq.marca} {eq.modelo}".strip(),
                "responsable": eq.ubicacion or "Inventario TI",
                "resultado": eq.get_estado_display(),
                "facultad": eq.facultad.nombre if eq.facultad_id else "Sin facultad",
            }
        )

    for asg in Asignacion.objects.select_related(
        "equipo__facultad", "responsable", "registrado_por", "devuelto_por"
    ):
        eventos.append(
            {
                "fecha": asg.creado_en.isoformat(),
                "modulo": "asignacion",
                "accion": "asignar",
                "moduloLabel": "Asignación",
                "referencia": asg.equipo.codigo_identificacion,
                "detalle": (
                    "Entregado a "
                    f"{asg.responsable_nombre or 'Sin responsable'}"
                ),
                "responsable": asg.registrado_por.nombre_completo,
                "resultado": "Activa" if asg.activa else "Devuelta",
                "facultad": (
                    asg.equipo.facultad.nombre
                    if asg.equipo.facultad_id
                    else "Sin facultad"
                ),
            }
        )
        if asg.fecha_devolucion:
            eventos.append(
                {
                    "fecha": asg.actualizado_en.isoformat(),
                    "modulo": "devolucion",
                    "accion": "devolver",
                    "moduloLabel": "Devolución",
                    "referencia": asg.equipo.codigo_identificacion,
                    "detalle": (
                        "Devuelto por "
                        f"{asg.responsable_nombre or 'Sin responsable'}"
                    ),
                    "responsable": (
                        asg.devuelto_por.nombre_completo
                        if asg.devuelto_por
                        else asg.registrado_por.nombre_completo
                    ),
                    "resultado": "Devuelta",
                    "facultad": (
                        asg.equipo.facultad.nombre
                        if asg.equipo.facultad_id
                        else "Sin facultad"
                    ),
                }
            )

    for mant in Mantenimiento.objects.select_related(
        "equipo__facultad", "tecnico", "registrado_por"
    ):
        eventos.append(
            {
                "fecha": mant.creado_en.isoformat(),
                "modulo": "mantenimiento",
                "accion": "registrar",
                "moduloLabel": "Mantenimiento",
                "referencia": mant.equipo.codigo_identificacion,
                "detalle": f"{mant.get_tipo_display()}: {mant.descripcion[:80]}",
                "responsable": mant.tecnico.nombre_completo,
                "resultado": f"{mant.get_estado_anterior_display()} → {mant.get_estado_nuevo_display()}",
                "facultad": (
                    mant.equipo.facultad.nombre
                    if mant.equipo.facultad_id
                    else "Sin facultad"
                ),
            }
        )

    for sol in SolicitudMantenimiento.objects.select_related(
        "equipo__facultad", "solicitante", "tecnico_asignado"
    ):
        eventos.append(
            {
                "fecha": sol.creado_en.isoformat(),
                "modulo": "solicitud",
                "accion": "solicitar",
                "moduloLabel": "Solicitud",
                "referencia": f"#{sol.pk} · {sol.equipo.codigo_identificacion}",
                "detalle": sol.descripcion[:80],
                "responsable": sol.solicitante.nombre_completo,
                "resultado": sol.get_estado_display(),
                "facultad": (
                    sol.equipo.facultad.nombre
                    if sol.equipo.facultad_id
                    else "Sin facultad"
                ),
            }
        )

    for usr in Usuario.objects.all():
        eventos.append(
            {
                "fecha": usr.actualizado_en.isoformat(),
                "modulo": "usuario",
                "accion": "actualizar",
                "moduloLabel": "Usuario",
                "referencia": usr.username,
                "detalle": f"{usr.nombre_completo} ({usr.get_rol_display()})",
                "responsable": "Administración",
                "resultado": "Activa" if usr.is_active else "Inactiva",
            }
        )

    if tipo_filtro:
        eventos = [e for e in eventos if e["modulo"] == tipo_filtro]
    if usuario_filtro:
        eventos = [
            e
            for e in eventos
            if usuario_filtro in e.get("responsable", "").lower()
            or usuario_filtro in e.get("referencia", "").lower()
        ]
    if accion_filtro:
        eventos = [
            e
            for e in eventos
            if accion_filtro in e.get("accion", "").lower()
            or accion_filtro in e.get("resultado", "").lower()
        ]
    if desde:
        eventos = [e for e in eventos if e["fecha"][:10] >= desde]
    if hasta:
        eventos = [e for e in eventos if e["fecha"][:10] <= hasta]

    eventos.sort(key=lambda e: e["fecha"], reverse=True)

    hoy = timezone.localdate()
    resumen = {
        "totalEventos": len(eventos),
        "equiposDadosDeBaja": Equipo.objects.filter(
            estado=Equipo.Estado.DADO_DE_BAJA
        ).count(),
        "asignacionesVencidas": Asignacion.objects.filter(
            fecha_devolucion__isnull=True,
            fecha_devolucion_prevista__lt=hoy,
        ).count(),
        "solicitudesPendientes": SolicitudMantenimiento.objects.filter(
            estado=SolicitudMantenimiento.Estado.PENDIENTE
        ).count(),
        "usuariosInactivos": Usuario.objects.filter(is_active=False).count(),
    }

    payload = {"resumen": resumen, "eventos": eventos}
    if "page" in request.query_params or "pageSize" in request.query_params:
        paginador = listados.PaginadorOpcional()
        pagina = paginador.paginate_queryset(eventos, request)
        payload.update(paginador.get_paginated_response(pagina).data)
    return Response(payload)
