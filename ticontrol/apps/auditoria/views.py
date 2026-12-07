"""Endpoints administrativos de usuarios, sesiones y actividad."""

from datetime import date, datetime

from django.db.models import Count, Max, OuterRef, Q, Subquery, Sum
from django.db.models.functions import Now
from django.shortcuts import get_object_or_404
from django.utils import timezone
from drf_spectacular.utils import extend_schema
from rest_framework import status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response

from apps.api.listados import PaginadorOpcional
from apps.api.permissions import EsAdministrador
from apps.usuarios.models import Usuario

from .models import EventoActividad, SesionUsuario
from .serializers import (
    EventoActividadSerializer,
    SesionUsuarioSerializer,
    UsuarioAuditoriaDetalleSerializer,
    UsuarioAuditoriaListSerializer,
    _iso,
)
from .services import registrar_evento


def _fecha_param(request, nombre: str) -> date | None:
    valor = str(request.query_params.get(nombre, "") or "").strip()
    if not valor:
        return None
    try:
        return datetime.strptime(valor, "%Y-%m-%d").date()
    except ValueError as exc:
        raise ValidationError(
            {nombre: "Use una fecha válida en formato YYYY-MM-DD."}
        ) from exc


def _bool_param(request, nombre: str) -> bool | None:
    valor = str(request.query_params.get(nombre, "") or "").strip().lower()
    if not valor:
        return None
    if valor in {"true", "1", "si", "sí"}:
        return True
    if valor in {"false", "0", "no"}:
        return False
    raise ValidationError({nombre: "Debe indicar true o false."})


def _usuario_o_404(username: str) -> Usuario:
    return get_object_or_404(
        Usuario.objects.select_related("facultad").prefetch_related("facultades"),
        username__iexact=str(username or "").strip(),
    )


def _anotar_usuarios(queryset):
    ultima_sesion = SesionUsuario.objects.filter(
        usuario=OuterRef("pk")
    ).order_by("-iniciada_en", "-id")
    ultima_actividad = EventoActividad.objects.filter(
        usuario=OuterRef("pk")
    ).order_by("-fecha", "-id")
    return queryset.annotate(
        ultimo_acceso=Max("sesiones_auditoria__iniciada_en"),
        ultima_actividad=Max("eventos_auditoria__fecha"),
        sesiones_activas=Count(
            "sesiones_auditoria",
            filter=Q(sesiones_auditoria__activa=True)
            & (
                Q(sesiones_auditoria__expira_en__isnull=True)
                | Q(sesiones_auditoria__expira_en__gt=Now())
            ),
            distinct=True,
        ),
        acciones=Count("eventos_auditoria", distinct=True),
        ultima_ip=Subquery(ultima_sesion.values("ip")[:1]),
        ultimo_dispositivo=Subquery(ultima_sesion.values("dispositivo")[:1]),
        ultima_accion=Subquery(ultima_actividad.values("accion_label")[:1]),
    )


def _filtrar_rango_actividad(request, queryset):
    desde = _fecha_param(request, "desde")
    hasta = _fecha_param(request, "hasta")
    filtro_eventos = Q()
    if desde:
        queryset = queryset.filter(
            Q(ultima_actividad__date__gte=desde)
            | Q(ultimo_acceso__date__gte=desde)
        )
        filtro_eventos &= Q(eventos_auditoria__fecha__date__gte=desde)
    if hasta:
        queryset = queryset.filter(
            Q(ultima_actividad__date__lte=hasta)
            | Q(ultimo_acceso__date__lte=hasta)
        )
        filtro_eventos &= Q(eventos_auditoria__fecha__date__lte=hasta)
    return queryset.annotate(
        acciones_periodo=Count(
            "eventos_auditoria",
            filter=filtro_eventos,
            distinct=True,
        )
    )


def _resumen_usuarios(queryset) -> dict:
    acciones = queryset.aggregate(total=Sum("acciones_periodo")).get("total") or 0
    return {
        "totalUsuarios": queryset.count(),
        "conSesionActiva": queryset.filter(sesiones_activas__gt=0).count(),
        "accionesPeriodo": int(acciones),
    }


def _resumen_usuario(usuario: Usuario) -> dict:
    ahora = timezone.now()
    sesiones = SesionUsuario.objects.filter(usuario=usuario)
    sesiones_activas = sesiones.filter(activa=True).filter(
        Q(expira_en__isnull=True) | Q(expira_en__gt=ahora)
    )
    eventos = EventoActividad.objects.filter(usuario=usuario)
    ultima_sesion = sesiones.order_by("-iniciada_en", "-id").first()
    ultimo_evento = eventos.order_by("-fecha", "-id").first()
    return {
        "sesiones": sesiones.count(),
        "sesionesActivas": sesiones_activas.count(),
        "acciones": eventos.count(),
        "ultimaActividad": _iso(
            (ultimo_evento.fecha if ultimo_evento else None)
            or (ultima_sesion.iniciada_en if ultima_sesion else None)
            or usuario.last_login
        ),
        "ultimaIp": str(ultima_sesion.ip) if ultima_sesion and ultima_sesion.ip else None,
        "ultimoDispositivo": (
            ultima_sesion.dispositivo if ultima_sesion else "Desconocido"
        ),
    }


@extend_schema(
    responses={200: UsuarioAuditoriaListSerializer(many=True)},
    tags=["Auditoría"],
    operation_id="auditoria_usuarios_list",
)
@api_view(["GET"])
@permission_classes([EsAdministrador])
def usuarios_api(request):
    """Lista de usuarios con resumen de acceso y actividad."""
    usuarios = (
        Usuario.objects.select_related("facultad")
        .prefetch_related("facultades")
        .order_by("username")
    )

    termino = str(request.query_params.get("search", "") or "").strip()
    if termino:
        usuarios = usuarios.filter(
            Q(username__icontains=termino)
            | Q(first_name__icontains=termino)
            | Q(last_name__icontains=termino)
            | Q(email__icontains=termino)
        )

    rol = str(request.query_params.get("rol", "") or "").strip().upper()
    if rol:
        if rol not in set(Usuario.Rol.values):
            raise ValidationError(
                {"rol": "Valor inválido. Use ADMIN, TECNICO o SOLICITANTE."}
            )
        usuarios = usuarios.filter(rol=rol)

    activo = _bool_param(request, "activo")
    if activo is not None:
        usuarios = usuarios.filter(is_active=activo)

    usuarios = _anotar_usuarios(usuarios)
    usuarios = _filtrar_rango_actividad(request, usuarios)

    resumen = _resumen_usuarios(usuarios)
    paginador = PaginadorOpcional()
    pagina = paginador.paginate_queryset(usuarios, request)
    respuesta = paginador.get_paginated_response(
        UsuarioAuditoriaListSerializer(pagina, many=True).data
    )
    respuesta.data["resumen"] = resumen
    return respuesta


@extend_schema(
    responses={200: UsuarioAuditoriaDetalleSerializer},
    tags=["Auditoría"],
    operation_id="auditoria_usuario_detalle",
)
@api_view(["GET"])
@permission_classes([EsAdministrador])
def usuario_detalle_api(request, username):
    usuario = _usuario_o_404(username)
    datos = UsuarioAuditoriaDetalleSerializer(usuario).data
    registrar_evento(
        request,
        modulo=EventoActividad.Modulo.AUDITORIA,
        accion=EventoActividad.Accion.CONSULTAR,
        referencia=usuario.username,
        detalle=f"Consultó la actividad del usuario {usuario.username}.",
        objeto=usuario,
        metadata={"usuario_consultado": usuario.username},
    )
    return Response({"usuario": datos, "resumen": _resumen_usuario(usuario)})


def _filtrar_sesiones(request, queryset):
    estado = str(request.query_params.get("estado", "") or "").strip().upper()
    if estado:
        ahora = timezone.now()
        if estado == "ACTIVA":
            queryset = queryset.filter(activa=True).filter(
                Q(expira_en__isnull=True) | Q(expira_en__gt=ahora)
            )
        elif estado == "EXPIRADA":
            queryset = queryset.filter(
                Q(motivo_cierre=SesionUsuario.MotivoCierre.EXPIRADA)
                | Q(activa=True, expira_en__lte=ahora)
            )
        elif estado == "CERRADA":
            queryset = queryset.filter(activa=False).exclude(
                motivo_cierre=SesionUsuario.MotivoCierre.EXPIRADA
            )
        else:
            raise ValidationError(
                {"estado": "Valor inválido. Use ACTIVA, CERRADA o EXPIRADA."}
            )

    origen = str(request.query_params.get("origen", "") or "").strip().upper()
    if origen:
        if origen not in set(SesionUsuario.Origen.values):
            raise ValidationError(
                {"origen": "Valor inválido para el origen de la sesión."}
            )
        queryset = queryset.filter(origen=origen)

    desde = _fecha_param(request, "desde")
    hasta = _fecha_param(request, "hasta")
    if desde:
        queryset = queryset.filter(iniciada_en__date__gte=desde)
    if hasta:
        queryset = queryset.filter(iniciada_en__date__lte=hasta)
    return queryset


@extend_schema(
    responses={200: SesionUsuarioSerializer(many=True)},
    tags=["Auditoría"],
    operation_id="auditoria_usuario_sesiones",
)
@api_view(["GET"])
@permission_classes([EsAdministrador])
def sesiones_api(request, username):
    usuario = _usuario_o_404(username)
    sesiones = SesionUsuario.objects.filter(usuario=usuario).order_by(
        "-iniciada_en", "-id"
    )
    sesiones = _filtrar_sesiones(request, sesiones)
    paginador = PaginadorOpcional()
    pagina = paginador.paginate_queryset(sesiones, request)
    return paginador.get_paginated_response(
        SesionUsuarioSerializer(pagina, many=True).data
    )


def _filtrar_actividad(request, queryset):
    modulo = str(request.query_params.get("modulo", "") or "").strip().upper()
    if modulo:
        if modulo not in set(EventoActividad.Modulo.values):
            raise ValidationError({"modulo": "Valor inválido para el módulo."})
        queryset = queryset.filter(modulo=modulo)

    accion = str(request.query_params.get("accion", "") or "").strip().upper()
    if accion:
        if accion not in set(EventoActividad.Accion.values):
            raise ValidationError({"accion": "Valor inválido para la acción."})
        queryset = queryset.filter(accion=accion)

    resultado = (
        str(request.query_params.get("resultado", "") or "").strip().upper()
    )
    if resultado:
        if resultado not in set(EventoActividad.Resultado.values):
            raise ValidationError({"resultado": "Valor inválido para el resultado."})
        queryset = queryset.filter(resultado=resultado)

    desde = _fecha_param(request, "desde")
    hasta = _fecha_param(request, "hasta")
    if desde:
        queryset = queryset.filter(fecha__date__gte=desde)
    if hasta:
        queryset = queryset.filter(fecha__date__lte=hasta)
    return queryset


@extend_schema(
    responses={200: EventoActividadSerializer(many=True)},
    tags=["Auditoría"],
    operation_id="auditoria_usuario_actividad",
)
@api_view(["GET"])
@permission_classes([EsAdministrador])
def actividad_api(request, username):
    usuario = _usuario_o_404(username)
    eventos = EventoActividad.objects.filter(usuario=usuario).order_by(
        "-fecha", "-id"
    )
    eventos = _filtrar_actividad(request, eventos)
    paginador = PaginadorOpcional()
    pagina = paginador.paginate_queryset(eventos, request)
    return paginador.get_paginated_response(
        EventoActividadSerializer(pagina, many=True).data
    )
