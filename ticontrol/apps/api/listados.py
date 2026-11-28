"""Paginación y filtros opt-in para los listados de la API."""

from django.db.models import Q
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import OpenApiParameter
from rest_framework.exceptions import ValidationError
from rest_framework.pagination import PageNumberPagination
from rest_framework.response import Response

PAGE_QUERY_PARAM = "page"
PAGE_SIZE_QUERY_PARAM = "pageSize"
DEFAULT_PAGE_SIZE = 20
MAX_PAGE_SIZE = 100

DESCRIPCION_LISTADO = (
    "Sin `page` ni `pageSize` devuelve un array, como la web actual. "
    "Si se envía cualquiera de los dos, devuelve "
    "`{count, next, previous, results}`."
)

PAGE_PARAM = OpenApiParameter(
    PAGE_QUERY_PARAM,
    OpenApiTypes.INT,
    description="Página solicitada, desde 1. Activa la respuesta paginada.",
)
PAGE_SIZE_PARAM = OpenApiParameter(
    PAGE_SIZE_QUERY_PARAM,
    OpenApiTypes.INT,
    description=(
        f"Elementos por página (máximo {MAX_PAGE_SIZE}). "
        "Activa la respuesta paginada."
    ),
)
SEARCH_PARAM = OpenApiParameter(
    "search",
    OpenApiTypes.STR,
    description="Texto a buscar en los campos relevantes del recurso.",
)
ESTADO_PARAM = OpenApiParameter(
    "estado",
    OpenApiTypes.STR,
    description="Código de estado del recurso.",
)
TIPO_PARAM = OpenApiParameter(
    "tipo",
    OpenApiTypes.STR,
    description="Código de tipo del recurso.",
)
RESULTADO_PARAM = OpenApiParameter(
    "resultado",
    OpenApiTypes.STR,
    description="Resultado de la intervención.",
)
TECNICO_PARAM = OpenApiParameter(
    "tecnico",
    OpenApiTypes.STR,
    description="Nombre de usuario del técnico responsable o asignado.",
)
PRIORIDAD_PARAM = OpenApiParameter(
    "prioridad",
    OpenApiTypes.STR,
    description="Prioridad de la solicitud.",
)
ROL_PARAM = OpenApiParameter(
    "rol",
    OpenApiTypes.STR,
    description="Rol del usuario.",
)
FACULTAD_PARAM = OpenApiParameter(
    "facultad",
    OpenApiTypes.INT,
    description="ID de la facultad por la que filtrar.",
)


def parametros_listado(*filtros):
    return [PAGE_PARAM, PAGE_SIZE_PARAM, *filtros]


class PaginadorOpcional(PageNumberPagination):
    page_size = DEFAULT_PAGE_SIZE
    page_size_query_param = PAGE_SIZE_QUERY_PARAM
    max_page_size = MAX_PAGE_SIZE


def _paginacion_solicitada(request) -> bool:
    return (
        PAGE_QUERY_PARAM in request.query_params
        or PAGE_SIZE_QUERY_PARAM in request.query_params
    )


def respuesta_listado(request, queryset, serializer_class, *, context=None):
    """Conserva el array actual salvo que el cliente pida paginación."""
    if not _paginacion_solicitada(request):
        extra = {"context": context} if context is not None else {}
        return Response(serializer_class(queryset, many=True, **extra).data)

    paginador = PaginadorOpcional()
    pagina = paginador.paginate_queryset(queryset, request)
    extra = {"context": context} if context is not None else {}
    return paginador.get_paginated_response(
        serializer_class(pagina, many=True, **extra).data
    )


def filtrar_texto(request, queryset, campos):
    termino = str(request.query_params.get("search", "")).strip()
    if not termino:
        return queryset
    condicion = Q()
    for campo in campos:
        condicion |= Q(**{f"{campo}__icontains": termino})
    return queryset.filter(condicion).distinct()


def filtrar_choice(request, queryset, parametro, campo, choices):
    valor = str(request.query_params.get(parametro, "")).strip().upper()
    if not valor:
        return queryset
    permitidos = set(choices)
    if valor not in permitidos:
        opciones = ", ".join(sorted(permitidos))
        raise ValidationError(
            {parametro: f"Valor inválido. Use uno de: {opciones}."}
        )
    return queryset.filter(**{campo: valor})


def filtrar_facultad(request, queryset, campo="facultad", *, directa=False):
    valor = str(request.query_params.get("facultad", "")).strip()
    if not valor:
        return queryset
    try:
        facultad_id = int(valor)
    except (TypeError, ValueError):
        raise ValidationError({"facultad": "Debe indicar un ID de facultad válido."})
    clave = campo if directa else f"{campo}_id"
    return queryset.filter(**{clave: facultad_id})


def filtrar_tecnico(request, queryset, campo):
    username = str(request.query_params.get("tecnico", "")).strip()
    if not username:
        return queryset
    return queryset.filter(**{f"{campo}__username__iexact": username})


def filtrar_estado_asignacion(request, queryset):
    estado = str(request.query_params.get("estado", "")).strip().upper()
    if not estado:
        return queryset
    if estado == "ACTIVA":
        return queryset.filter(fecha_devolucion__isnull=True)
    if estado == "DEVUELTA":
        return queryset.filter(fecha_devolucion__isnull=False)
    raise ValidationError(
        {"estado": "Valor inválido. Use ACTIVA o DEVUELTA."}
    )
