from django.db.models import Q, QuerySet

from apps.inventario.models import Equipo, Facultad
from apps.mantenimiento.models import SolicitudMantenimiento
from apps.usuarios.models import Usuario


def facultades_visibles(usuario) -> QuerySet:
    if usuario.es_admin:
        return Facultad.objects.all()
    if usuario.es_tecnico:
        return usuario.facultades.all()
    if usuario.es_solicitante and usuario.facultad_id:
        return Facultad.objects.filter(pk=usuario.facultad_id)
    return Facultad.objects.none()


def equipos_visibles(usuario) -> QuerySet:
    if usuario.es_admin:
        return Equipo.objects.all()
    if usuario.es_tecnico:
        return Equipo.objects.filter(facultad__in=usuario.facultades.all())
    if usuario.es_solicitante and usuario.facultad_id:
        return Equipo.objects.filter(facultad_id=usuario.facultad_id)
    return Equipo.objects.none()


def tecnico_cubre_facultad(usuario, facultad_id) -> bool:
    return bool(
        usuario.es_tecnico
        and facultad_id
        and usuario.facultades.filter(pk=facultad_id).exists()
    )


def solicitudes_visibles(usuario) -> QuerySet:
    qs = SolicitudMantenimiento.objects.select_related(
        "equipo__facultad",
        "solicitante__facultad",
        "tecnico_asignado",
        "mantenimiento__equipo__facultad",
    )
    if usuario.es_admin:
        return qs
    if usuario.es_tecnico:
        return qs.filter(
            Q(tecnico_asignado=usuario)
            | Q(
                estado=SolicitudMantenimiento.Estado.PENDIENTE,
                equipo__facultad__in=usuario.facultades.all(),
            )
        )
    return qs.filter(solicitante=usuario)


def responsable_valido_para_equipo(equipo: Equipo, responsable: Usuario) -> bool:
    return bool(
        equipo.facultad_id
        and responsable.facultad_id
        and equipo.facultad_id == responsable.facultad_id
    )
