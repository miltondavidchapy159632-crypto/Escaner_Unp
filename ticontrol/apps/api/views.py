"""Endpoints JSON consumidos por las cinco pantallas del sistema."""

from django.contrib.auth import authenticate, login, logout
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import IntegrityError, transaction
from django.shortcuts import get_object_or_404
from django.views.decorators.csrf import ensure_csrf_cookie
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import status
from rest_framework.decorators import (
    api_view,
    authentication_classes,
    permission_classes,
)
from rest_framework.exceptions import AuthenticationFailed
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response

from apps.asignaciones.models import Asignacion
from apps.inventario.models import Area, Empleado, Equipo
from apps.mantenimiento.models import Mantenimiento
from apps.usuarios.models import Usuario

from .authentication import SessionAuthentication401
from .permissions import AdminParaEscritura, EsAdministrador
from .serializers import (
    AreaSerializer,
    AsignacionSerializer,
    DevolucionSerializer,
    EmpleadoSerializer,
    EquipoSerializer,
    LoginSerializer,
    MantenimientoSerializer,
    UsuarioAdminSerializer,
    UsuarioResponseSerializer,
    UsuarioResumenSerializer,
)


# ---------------------------------------------------------------------------
# Autenticación
# ---------------------------------------------------------------------------
@ensure_csrf_cookie
@extend_schema(
    request=LoginSerializer,
    responses=UsuarioResponseSerializer,
    tags=["Autenticación"],
    operation_id="auth_login",
)
@api_view(["POST"])
@authentication_classes([SessionAuthentication401])
@permission_classes([AllowAny])
def login_api(request):
    """Inicia la sesión de Django y opcionalmente la extiende 30 días."""
    # DRF solo aplica CSRF en SessionAuthentication cuando ya hay usuario; el
    # login también es una operación de escritura y debe llevar el token.
    SessionAuthentication401().enforce_csrf(request)
    serializer = LoginSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)

    username = serializer.validated_data["username"].strip()
    password = serializer.validated_data["password"]
    remember = serializer.validated_data["remember"]

    usuario = Usuario.objects.filter(username__iexact=username).first()
    if usuario is None or not usuario.is_active:
        raise AuthenticationFailed("Usuario o contraseña incorrectos.")

    user = authenticate(request, username=usuario.username, password=password)
    if user is None or not user.is_active:
        raise AuthenticationFailed("Usuario o contraseña incorrectos.")

    login(request, user)
    request.session.set_expiry(60 * 60 * 24 * 30 if remember else 0)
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
    logout(request)
    return Response(status=status.HTTP_204_NO_CONTENT)


# ---------------------------------------------------------------------------
# Catálogos (administración)
# ---------------------------------------------------------------------------
@extend_schema(
    methods=["GET"],
    responses={200: AreaSerializer(many=True)},
    tags=["Catálogos"],
    operation_id="areas_list",
)
@extend_schema(
    methods=["POST"],
    request=AreaSerializer,
    responses={201: AreaSerializer, 400: OpenApiTypes.OBJECT},
    tags=["Catálogos"],
    operation_id="areas_create",
)
@api_view(["GET", "POST"])
@permission_classes([EsAdministrador])
def areas_api(request):
    if request.method == "GET":
        areas = Area.objects.filter(activo=True)
        return Response(AreaSerializer(areas, many=True).data)

    serializer = AreaSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    serializer.save()
    return Response(serializer.data, status=status.HTTP_201_CREATED)


@extend_schema(
    methods=["GET"],
    responses={200: EmpleadoSerializer(many=True)},
    tags=["Catálogos"],
    operation_id="empleados_list",
)
@extend_schema(
    methods=["POST"],
    request=EmpleadoSerializer,
    responses={201: EmpleadoSerializer, 400: OpenApiTypes.OBJECT},
    tags=["Catálogos"],
    operation_id="empleados_create",
)
@api_view(["GET", "POST"])
@permission_classes([EsAdministrador])
def empleados_api(request):
    if request.method == "GET":
        empleados = Empleado.objects.filter(activo=True).select_related("area")
        return Response(EmpleadoSerializer(empleados, many=True).data)

    serializer = EmpleadoSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    serializer.save()
    return Response(serializer.data, status=status.HTTP_201_CREATED)


@extend_schema(
    responses={200: UsuarioResumenSerializer(many=True)},
    tags=["Catálogos"],
    operation_id="tecnicos_list",
)
@api_view(["GET"])
@permission_classes([EsAdministrador])
def tecnicos_api(request):
    tecnicos = Usuario.objects.filter(
        rol=Usuario.Rol.TECNICO, is_active=True
    ).order_by("first_name", "last_name", "username")
    return Response(UsuarioResumenSerializer(tecnicos, many=True).data)


# ---------------------------------------------------------------------------
# Equipos
# ---------------------------------------------------------------------------
@extend_schema(
    methods=["GET"],
    responses={200: EquipoSerializer(many=True)},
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
        equipos = Equipo.objects.all()
        return Response(EquipoSerializer(equipos, many=True).data)

    serializer = EquipoSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    try:
        serializer.save()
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
    return Response(serializer.data, status=status.HTTP_201_CREATED)


@extend_schema(
    responses={200: EquipoSerializer(many=True)},
    tags=["Equipos"],
    operation_id="equipos_disponibles",
)
@api_view(["GET"])
@permission_classes([EsAdministrador])
def equipos_disponibles_api(request):
    return Response(EquipoSerializer(_equipos_disponibles(), many=True).data)


def _equipos_disponibles():
    """Equipos operativos sin una asignación activa.

    Se usa una subconsulta y no ``exclude(asignaciones__...)`` porque el
    ``exclude`` de una relación multivaluada con ``isnull`` también descarta
    los equipos que nunca tuvieron asignaciones (LEFT JOIN + NOT NULL).
    """
    ocupados = Asignacion.objects.filter(
        fecha_devolucion__isnull=True
    ).values("equipo_id")
    return (
        Equipo.objects.filter(estado=Equipo.Estado.OPERATIVO)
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
        Equipo,
        codigo_identificacion=codigo,
    )
    if request.method == "GET":
        return Response(EquipoSerializer(equipo).data)

    serializer = EquipoSerializer(
        equipo,
        data=request.data,
        partial=request.method == "PATCH",
    )
    serializer.is_valid(raise_exception=True)
    try:
        serializer.save()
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
    return Response(serializer.data)


def _ficha_equipo(equipo: Equipo) -> dict:
    activa = (
        equipo.asignaciones.filter(fecha_devolucion__isnull=True)
        .select_related("empleado__area", "equipo", "registrado_por", "devuelto_por")
        .first()
    )
    historial = equipo.mantenimientos.select_related(
        "equipo", "tecnico", "registrado_por"
    )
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
    equipo = Equipo.objects.filter(codigo_identificacion=codigo).first()
    if equipo is None:
        return Response(
            {"detail": f"No existe un equipo con el código {codigo}."},
            status=status.HTTP_404_NOT_FOUND,
        )
    return Response(_ficha_equipo(equipo))


# ---------------------------------------------------------------------------
# Asignaciones
# ---------------------------------------------------------------------------
@extend_schema(
    methods=["GET"],
    responses={200: AsignacionSerializer(many=True)},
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
            "equipo",
            "empleado__area",
            "registrado_por",
            "devuelto_por",
        ).all()
        return Response(AsignacionSerializer(asignaciones, many=True).data)

    serializer = AsignacionSerializer(
        data=request.data,
        context={"request": request},
    )
    serializer.is_valid(raise_exception=True)
    try:
        serializer.save()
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
            "equipo",
            "empleado__area",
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
    return Response(AsignacionSerializer(asignacion).data)


# ---------------------------------------------------------------------------
# Mantenimientos
# ---------------------------------------------------------------------------
@extend_schema(
    methods=["GET"],
    responses={200: MantenimientoSerializer(many=True)},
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
@permission_classes([IsAuthenticated])
def mantenimientos_api(request):
    if request.method == "GET":
        mantenimientos = Mantenimiento.objects.select_related(
            "equipo",
            "tecnico",
            "registrado_por",
        )
        if request.user.es_tecnico:
            # Un técnico solo consulta sus propias intervenciones.
            mantenimientos = mantenimientos.filter(registrado_por=request.user)
        return Response(MantenimientoSerializer(mantenimientos, many=True).data)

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
        serializer.save()
    except IntegrityError:
        return Response(
            {"detail": "No fue posible registrar la intervención."},
            status=status.HTTP_409_CONFLICT,
        )
    return Response(serializer.data, status=status.HTTP_201_CREATED)


@extend_schema(
    responses={200: MantenimientoSerializer},
    tags=["Mantenimientos"],
    operation_id="mantenimientos_retrieve",
)
@api_view(["GET"])
@permission_classes([IsAuthenticated])
def mantenimiento_detalle_api(request, pk):
    mantenimientos = Mantenimiento.objects.select_related(
        "equipo",
        "tecnico",
        "registrado_por",
    )
    if request.user.es_tecnico:
        # Un técnico no puede consultar intervenciones de otros.
        mantenimientos = mantenimientos.filter(registrado_por=request.user)
    mantenimiento = get_object_or_404(mantenimientos, pk=pk)
    return Response(MantenimientoSerializer(mantenimiento).data)


# ---------------------------------------------------------------------------
# Estadísticas del tablero
# ---------------------------------------------------------------------------
@extend_schema(
    responses={200: OpenApiTypes.OBJECT},
    tags=["Dashboard"],
    operation_id="estadisticas",
)
@api_view(["GET"])
@permission_classes([IsAuthenticated])
def estadisticas_api(request):
    equipos = {
        "total": Equipo.objects.count(),
        "operativos": Equipo.objects.filter(
            estado=Equipo.Estado.OPERATIVO
        ).count(),
        "reparacion": Equipo.objects.filter(
            estado=Equipo.Estado.EN_REPARACION
        ).count(),
        "baja": Equipo.objects.filter(
            estado=Equipo.Estado.DADO_DE_BAJA
        ).count(),
    }

    mantenimientos = Mantenimiento.objects.all()
    if request.user.es_tecnico:
        # El técnico solo ve sus propios indicadores; el estado general de los
        # equipos es contexto de su trabajo diario.
        mantenimientos = mantenimientos.filter(registrado_por=request.user)
        return Response(
            {
                "equipos": equipos,
                "mantenimientos": {
                    "total": mantenimientos.count(),
                    "revisiones": mantenimientos.filter(
                        tipo=Mantenimiento.Tipo.REVISION
                    ).count(),
                    "reparaciones": mantenimientos.filter(
                        tipo=Mantenimiento.Tipo.REPARACION
                    ).count(),
                    "operativos": mantenimientos.filter(
                        resultado=Equipo.Estado.OPERATIVO
                    ).count(),
                },
            }
        )

    activas = Asignacion.objects.filter(fecha_devolucion__isnull=True)
    disponibles = _equipos_disponibles().count()
    total_asignaciones = Asignacion.objects.count()
    total_activas = activas.count()

    return Response(
        {
            "equipos": equipos,
            "asignaciones": {
                "disponibles": disponibles,
                "asignados": activas.values("equipo_id").distinct().count(),
                "activas": total_activas,
                "devueltas": total_asignaciones - total_activas,
            },
            "mantenimientos": {
                "total": mantenimientos.count(),
                "revisiones": mantenimientos.filter(
                    tipo=Mantenimiento.Tipo.REVISION
                ).count(),
                "reparaciones": mantenimientos.filter(
                    tipo=Mantenimiento.Tipo.REPARACION
                ).count(),
                "operativos": mantenimientos.filter(
                    resultado=Equipo.Estado.OPERATIVO
                ).count(),
            },
        }
    )


# ---------------------------------------------------------------------------
# Usuarios (solo administración)
# ---------------------------------------------------------------------------
@extend_schema(
    methods=["GET"],
    responses={200: UsuarioAdminSerializer(many=True)},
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
        usuarios = Usuario.objects.all().order_by("username")
        return Response(UsuarioAdminSerializer(usuarios, many=True).data)

    serializer = UsuarioAdminSerializer(
        data=request.data,
        context={"request": request},
    )
    serializer.is_valid(raise_exception=True)
    serializer.save()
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
    serializer.save()
    return Response(serializer.data)
