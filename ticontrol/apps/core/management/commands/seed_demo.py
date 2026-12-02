"""Carga los datos de demostración del sistema en PostgreSQL.

La fuente de verdad del esquema son las migraciones de Django. Este comando
crea/actualiza datos de ejemplo para que el admin y las pruebas tengan un
estado reproducible.
"""
from collections import Counter
from datetime import date

from django.conf import settings
from django.core.management.base import BaseCommand, CommandError
from django.db import transaction

from apps.asignaciones.models import Asignacion
from apps.inventario.models import Equipo, Facultad
from apps.mantenimiento.models import Mantenimiento, SolicitudMantenimiento
from apps.usuarios.models import Usuario

DEMO_USERNAMES = [
    "admin",
    "tecnico",
    "psanchez",
    "rdiaz",
    "jperez",
    "mtorres",
    "cruz",
    "alopez",
    "jsalas",
]

FACULTADES = [
    "Agronomía",
    "Arquitectura y Urbanismo",
    "Ciencias",
    "Ciencias Administrativas",
    "Ciencias Contables y Financieras",
    "Ciencias de la Salud",
    "Ciencias Sociales y Educación",
    "Derecho y Ciencias Políticas",
    "Economía",
    "Ingeniería Civil",
    "Ingeniería de Minas",
    "Ingeniería Industrial",
    "Ingeniería Pesquera",
    "Facultad de Zootecnia",
]

USUARIOS = [
    {
        "username": "admin",
        "password": "admin123",
        "rol": Usuario.Rol.ADMIN,
        "first_name": "Administrador",
        "last_name": "TI",
        "email": "admin@ticontrol.local",
        "is_staff": True,
        "is_superuser": True,
    },
    {
        "username": "tecnico",
        "password": "tec123",
        "rol": Usuario.Rol.TECNICO,
        "facultades": FACULTADES,
        "first_name": "Luis",
        "last_name": "García",
        "email": "luis.garcia@ticontrol.local",
    },
    {
        "username": "psanchez",
        "password": "tec123",
        "rol": Usuario.Rol.TECNICO,
        "facultades": ["Ciencias"],
        "first_name": "Pedro",
        "last_name": "Sánchez",
        "email": "pedro.sanchez@ticontrol.local",
    },
    {
        "username": "rdiaz",
        "password": "tec123",
        "rol": Usuario.Rol.TECNICO,
        "facultades": ["Ingeniería Industrial"],
        "first_name": "Rosa",
        "last_name": "Díaz",
        "email": "rosa.diaz@ticontrol.local",
    },
    {
        "username": "jperez",
        "password": "sol123",
        "rol": Usuario.Rol.SOLICITANTE,
        "first_name": "Juan",
        "last_name": "Pérez",
        "email": "juan.perez@ticontrol.local",
        "facultad": "Ciencias",
    },
    {
        "username": "mtorres",
        "password": "sol123",
        "rol": Usuario.Rol.SOLICITANTE,
        "first_name": "María",
        "last_name": "Torres",
        "email": "maria.torres@ticontrol.local",
        "facultad": "Ciencias",
    },
    {
        "username": "cruz",
        "password": "sol123",
        "rol": Usuario.Rol.SOLICITANTE,
        "first_name": "Carlos",
        "last_name": "Ruiz",
        "email": "carlos.ruiz@ticontrol.local",
        "facultad": "Ciencias",
    },
    {
        "username": "alopez",
        "password": "sol123",
        "rol": Usuario.Rol.SOLICITANTE,
        "first_name": "Ana",
        "last_name": "López",
        "email": "ana.lopez@ticontrol.local",
        "facultad": "Ingeniería Industrial",
    },
    {
        "username": "jsalas",
        "password": "sol123",
        "rol": Usuario.Rol.SOLICITANTE,
        "first_name": "Jorge",
        "last_name": "Salas",
        "email": "jorge.salas@ticontrol.local",
        "facultad": "Ingeniería Industrial",
    },
]

FACULTAD_POR_EQUIPO = {
    "TI-LAP-001": "Ciencias",
    "TI-LAP-002": "Ingeniería Industrial",
    "TI-PC-003": "Ciencias",
    "TI-MON-004": "Ingeniería Industrial",
    "TI-IMP-005": "Ingeniería Industrial",
    "TI-PRO-006": "Ciencias",
    "TI-LAP-007": "Ingeniería Industrial",
    "TI-PC-008": "Ingeniería Industrial",
}

EQUIPOS_BASE = [
    {
        "codigo_identificacion": "TI-LAP-001",
        "tipo": Equipo.Tipo.LAPTOP,
        "marca": "Lenovo",
        "modelo": "ThinkPad E14",
        "numero_serie": "SN-LAP-1001",
        "fecha_adquisicion": date(2023, 3, 15),
        "estado": Equipo.Estado.OPERATIVO,
        "ubicacion": "Laboratorio de TI",
        "observaciones": "Equipo asignado al docente Juan Pérez.",
    },
    {
        "codigo_identificacion": "TI-LAP-002",
        "tipo": Equipo.Tipo.LAPTOP,
        "marca": "HP",
        "modelo": "ProBook 450",
        "numero_serie": "SN-LAP-1002",
        "fecha_adquisicion": date(2023, 5, 20),
        "estado": Equipo.Estado.EN_REPARACION,
        "ubicacion": "Taller de TI",
        "observaciones": "Pendiente cambio de batería.",
    },
    {
        "codigo_identificacion": "TI-PC-003",
        "tipo": Equipo.Tipo.DESKTOP,
        "marca": "Dell",
        "modelo": "OptiPlex 3080",
        "numero_serie": "SN-PC-2003",
        "fecha_adquisicion": date(2022, 11, 2),
        "estado": Equipo.Estado.OPERATIVO,
        "ubicacion": "Secretaría",
        "observaciones": "",
    },
    {
        "codigo_identificacion": "TI-MON-004",
        "tipo": Equipo.Tipo.MONITOR,
        "marca": "Samsung",
        "modelo": "S24C310",
        "numero_serie": "SN-MON-3004",
        "fecha_adquisicion": date(2023, 1, 10),
        "estado": Equipo.Estado.OPERATIVO,
        "ubicacion": "Biblioteca",
        "observaciones": "",
    },
    {
        "codigo_identificacion": "TI-IMP-005",
        "tipo": Equipo.Tipo.IMPRESORA,
        "marca": "Epson",
        "modelo": "EcoTank L3250",
        "numero_serie": "SN-IMP-4005",
        "fecha_adquisicion": date(2022, 8, 25),
        "estado": Equipo.Estado.EN_REPARACION,
        "ubicacion": "Taller de TI",
        "observaciones": "En espera de repuesto; costo de reparación bajo revisión.",
    },
    {
        "codigo_identificacion": "TI-PRO-006",
        "tipo": Equipo.Tipo.PROYECTOR,
        "marca": "BenQ",
        "modelo": "MS560",
        "numero_serie": "SN-PRO-5006",
        "fecha_adquisicion": date(2023, 9, 1),
        "estado": Equipo.Estado.OPERATIVO,
        "ubicacion": "Aula de Ciencias",
        "observaciones": "",
    },
    {
        "codigo_identificacion": "TI-LAP-007",
        "tipo": Equipo.Tipo.LAPTOP,
        "marca": "Acer",
        "modelo": "Aspire 5",
        "numero_serie": "SN-LAP-1007",
        "fecha_adquisicion": date(2024, 2, 12),
        "estado": Equipo.Estado.OPERATIVO,
        "ubicacion": "Área de TI",
        "observaciones": "",
    },
    {
        "codigo_identificacion": "TI-PC-008",
        "tipo": Equipo.Tipo.DESKTOP,
        "marca": "HP",
        "modelo": "ProDesk 400",
        "numero_serie": "SN-PC-2008",
        "fecha_adquisicion": date(2024, 4, 18),
        "estado": Equipo.Estado.EN_REPARACION,
        "ubicacion": "Taller de TI",
        "observaciones": "Pendiente cambio de pasta térmica.",
    },
]


TIPOS_EQUIPO = [
    Equipo.Tipo.LAPTOP,
    Equipo.Tipo.DESKTOP,
    Equipo.Tipo.MONITOR,
    Equipo.Tipo.IMPRESORA,
    Equipo.Tipo.PROYECTOR,
]

MARCAS_MODELOS = [
    ("Lenovo", "ThinkPad E14"),
    ("Dell", "OptiPlex 3080"),
    ("HP", "ProDesk 400"),
    ("Samsung", "S24C310"),
    ("Epson", "EcoTank L3250"),
    ("BenQ", "MS560"),
]


def construir_equipos():
    equipos = list(EQUIPOS_BASE)
    conteos = Counter(FACULTAD_POR_EQUIPO.values())
    reparaciones = Counter(
        FACULTAD_POR_EQUIPO[spec["codigo_identificacion"]]
        for spec in EQUIPOS_BASE
        if spec["estado"] == Equipo.Estado.EN_REPARACION
    )

    for indice_facultad, facultad in enumerate(FACULTADES, start=1):
        faltantes = 10 - conteos[facultad]
        reparaciones_faltantes = max(0, 2 - reparaciones[facultad])
        for offset in range(faltantes):
            numero = offset + 1
            tipo = TIPOS_EQUIPO[(indice_facultad + offset) % len(TIPOS_EQUIPO)]
            marca, modelo = MARCAS_MODELOS[
                (indice_facultad + offset) % len(MARCAS_MODELOS)
            ]
            equipos.append(
                {
                    "codigo_identificacion": (
                        f"TI-DEMO-{indice_facultad:02d}-{numero:02d}"
                    ),
                    "tipo": tipo,
                    "marca": marca,
                    "modelo": modelo,
                    "numero_serie": (
                        f"SN-DEMO-{indice_facultad:02d}-{numero:02d}"
                    ),
                    "fecha_adquisicion": date(
                        2023 + indice_facultad % 2,
                        (indice_facultad + offset - 1) % 12 + 1,
                        1,
                    ),
                    "facultad": facultad,
                    "estado": (
                        Equipo.Estado.EN_REPARACION
                        if offset < reparaciones_faltantes
                        else Equipo.Estado.OPERATIVO
                    ),
                    "ubicacion": f"Ambiente demo · {facultad}",
                    "observaciones": (
                        "Equipo sintético de demostración; no representa "
                        "inventario institucional."
                    ),
                }
            )

    return equipos


EQUIPOS = construir_equipos()

ASIGNACIONES = [
    {
        "equipo": "TI-LAP-001",
        "responsable": "jperez",
        "fecha_entrega": date(2024, 2, 1),
        "fecha_devolucion_prevista": date(2024, 12, 31),
        "fecha_devolucion": None,
        "observaciones_entrega": "Con cargador y maletín.",
        "observaciones_devolucion": "",
        "registrado_por": "admin",
        "devuelto_por": None,
    },
    {
        "equipo": "TI-PC-003",
        "responsable": "mtorres",
        "fecha_entrega": date(2023, 6, 10),
        "fecha_devolucion_prevista": date(2024, 6, 10),
        "fecha_devolucion": date(2024, 1, 15),
        "observaciones_entrega": "Equipo completo.",
        "observaciones_devolucion": "Equipo devuelto en buen estado.",
        "registrado_por": "admin",
        "devuelto_por": "admin",
    },
    {
        "equipo": "TI-PRO-006",
        "responsable": "cruz",
        "fecha_entrega": date(2024, 3, 5),
        "fecha_devolucion_prevista": date(2024, 12, 20),
        "fecha_devolucion": None,
        "observaciones_entrega": "Uso en aula de ciencias.",
        "observaciones_devolucion": "",
        "registrado_por": "admin",
        "devuelto_por": None,
    },
    {
        "equipo": "TI-MON-004",
        "responsable": "alopez",
        "fecha_entrega": date(2023, 9, 12),
        "fecha_devolucion_prevista": date(2024, 9, 12),
        "fecha_devolucion": date(2024, 5, 30),
        "observaciones_entrega": "Monitor con cable HDMI.",
        "observaciones_devolucion": "Sin observaciones.",
        "registrado_por": "admin",
        "devuelto_por": "admin",
    },
    {
        "equipo": "TI-LAP-007",
        "responsable": "jsalas",
        "fecha_entrega": date(2024, 6, 1),
        "fecha_devolucion_prevista": date(2025, 6, 1),
        "fecha_devolucion": None,
        "observaciones_entrega": "Soporte técnico.",
        "observaciones_devolucion": "",
        "registrado_por": "admin",
        "devuelto_por": None,
    },
]

MANTENIMIENTOS = [
    {
        "equipo": "TI-LAP-002",
        "tecnico": "tecnico",
        "fecha": date(2024, 6, 10),
        "tipo": Mantenimiento.Tipo.REPARACION,
        "descripcion": "No encendía: fuente de poder reemplazada y prueba de arranque OK.",
        "observaciones": "Se recomienda cambio de batería en 6 meses.",
        "resultado": Equipo.Estado.EN_REPARACION,
        "estado_anterior": Equipo.Estado.OPERATIVO,
        "estado_nuevo": Equipo.Estado.EN_REPARACION,
        "registrado_por": "tecnico",
    },
    {
        "equipo": "TI-PC-003",
        "tecnico": "psanchez",
        "fecha": date(2024, 5, 22),
        "tipo": Mantenimiento.Tipo.REVISION,
        "descripcion": "Revisión preventiva: limpieza interna, verificación de antivirus y copias.",
        "observaciones": "",
        "resultado": Equipo.Estado.OPERATIVO,
        "estado_anterior": Equipo.Estado.OPERATIVO,
        "estado_nuevo": Equipo.Estado.OPERATIVO,
        "registrado_por": "psanchez",
    },
    {
        "equipo": "TI-LAP-001",
        "tecnico": "tecnico",
        "fecha": date(2024, 5, 15),
        "tipo": Mantenimiento.Tipo.ACTUALIZACION,
        "descripcion": "Ampliación de RAM a 16 GB y actualización del sistema operativo.",
        "observaciones": "Equipo entregado al docente.",
        "resultado": Equipo.Estado.OPERATIVO,
        "estado_anterior": Equipo.Estado.OPERATIVO,
        "estado_nuevo": Equipo.Estado.OPERATIVO,
        "registrado_por": "tecnico",
    },
    {
        "equipo": "TI-IMP-005",
        "tecnico": "rdiaz",
        "fecha": date(2024, 4, 30),
        "tipo": Mantenimiento.Tipo.REPARACION,
        "descripcion": "Atasco de papel recurrente; cabezal y rodillos dañados sin repuesto.",
        "observaciones": "En espera de repuesto para completar la reparación.",
        "resultado": Equipo.Estado.EN_REPARACION,
        "estado_anterior": Equipo.Estado.OPERATIVO,
        "estado_nuevo": Equipo.Estado.EN_REPARACION,
        "registrado_por": "rdiaz",
    },
    {
        "equipo": "TI-PRO-006",
        "tecnico": "psanchez",
        "fecha": date(2024, 4, 12),
        "tipo": Mantenimiento.Tipo.LIMPIEZA,
        "descripcion": "Limpieza de filtros y lente, ajuste de enfoque.",
        "observaciones": "",
        "resultado": Equipo.Estado.OPERATIVO,
        "estado_anterior": Equipo.Estado.OPERATIVO,
        "estado_nuevo": Equipo.Estado.OPERATIVO,
        "registrado_por": "psanchez",
    },
    {
        "equipo": "TI-PC-008",
        "tecnico": "tecnico",
        "fecha": date(2024, 3, 28),
        "tipo": Mantenimiento.Tipo.REVISION,
        "descripcion": "Diagnóstico por reinicios aleatorios: sobrecalentamiento de CPU.",
        "observaciones": "Queda pendiente cambio de pasta térmica.",
        "resultado": Equipo.Estado.EN_REPARACION,
        "estado_anterior": Equipo.Estado.OPERATIVO,
        "estado_nuevo": Equipo.Estado.EN_REPARACION,
        "registrado_por": "tecnico",
    },
]


class Command(BaseCommand):
    help = "Carga o actualiza los datos de demostración del sistema."

    def add_arguments(self, parser):
        parser.add_argument(
            "--reset",
            action="store_true",
            help="Borra los datos de las apps y los usuarios demo antes de cargar.",
        )

    def handle(self, *args, **options):
        if not settings.DEBUG and not settings.TESTING:
            raise CommandError(
                "seed_demo solo puede ejecutarse con DJANGO_DEBUG=True en una "
                "base de demostración o pruebas aislada; nunca en producción."
            )
        with transaction.atomic():
            if options["reset"]:
                self._reset()
            self._seed()

        if options["verbosity"] > 0:
            self.stdout.write(
                self.style.SUCCESS(
                    "Demo lista: "
                    f"{Usuario.objects.filter(username__in=DEMO_USERNAMES).count()} usuarios, "
                    f"{Facultad.objects.count()} facultades, "
                    f"{Equipo.objects.count()} equipos, "
                    f"{Asignacion.objects.count()} asignaciones, "
                    f"{Mantenimiento.objects.count()} mantenimientos."
                )
            )

    def _reset(self):
        SolicitudMantenimiento.objects.all().delete()
        Mantenimiento.objects.all().delete()
        Asignacion.objects.all().delete()
        Usuario.objects.filter(username__in=DEMO_USERNAMES).delete()
        Equipo.objects.all().delete()
        Facultad.objects.all().delete()

    def _seed(self):
        facultades = {}
        for nombre in FACULTADES:
            facultad, _ = Facultad.objects.update_or_create(
                nombre=nombre,
                defaults={"activo": True},
            )
            facultades[nombre] = facultad

        usuarios = {}
        for spec in USUARIOS:
            usuario = Usuario.objects.filter(username=spec["username"]).first()
            if usuario is None:
                usuario = Usuario(username=spec["username"])
            usuario.rol = spec["rol"]
            usuario.first_name = spec["first_name"]
            usuario.last_name = spec["last_name"]
            usuario.email = spec["email"]
            facultad = spec.get("facultad")
            usuario.facultad = facultades[facultad] if facultad else None
            usuario.is_active = True
            usuario.is_staff = spec.get("is_staff", False)
            usuario.is_superuser = spec.get("is_superuser", False)
            usuario.set_password(spec["password"])
            usuario.save()
            usuario.facultades.set(
                facultades[nombre] for nombre in spec.get("facultades", [])
            )
            usuarios[usuario.username] = usuario

        for spec in EQUIPOS:
            facultad_nombre = spec.get("facultad") or FACULTAD_POR_EQUIPO[
                spec["codigo_identificacion"]
            ]
            Equipo.objects.update_or_create(
                codigo_identificacion=spec["codigo_identificacion"],
                defaults={
                    "tipo": spec["tipo"],
                    "marca": spec["marca"],
                    "modelo": spec["modelo"],
                    "numero_serie": spec["numero_serie"],
                    "fecha_adquisicion": spec["fecha_adquisicion"],
                    "facultad": facultades[facultad_nombre],
                    "estado": spec["estado"],
                    "ubicacion": spec["ubicacion"],
                    "observaciones": spec["observaciones"],
                },
            )

        for spec in ASIGNACIONES:
            responsable = usuarios[spec["responsable"]]
            Asignacion.objects.update_or_create(
                equipo=Equipo.objects.get(
                    codigo_identificacion=spec["equipo"]
                ),
                fecha_entrega=spec["fecha_entrega"],
                defaults={
                    "responsable": responsable,
                    "responsable_nombre": responsable.nombre_completo,
                    "fecha_devolucion_prevista": spec["fecha_devolucion_prevista"],
                    "fecha_devolucion": spec["fecha_devolucion"],
                    "observaciones_entrega": spec["observaciones_entrega"],
                    "observaciones_devolucion": spec["observaciones_devolucion"],
                    "registrado_por": usuarios[spec["registrado_por"]],
                    "devuelto_por": (
                        usuarios[spec["devuelto_por"]]
                        if spec["devuelto_por"]
                        else None
                    ),
                },
            )

        for spec in MANTENIMIENTOS:
            Mantenimiento.objects.update_or_create(
                equipo=Equipo.objects.get(
                    codigo_identificacion=spec["equipo"]
                ),
                fecha=spec["fecha"],
                tipo=spec["tipo"],
                defaults={
                    "tecnico": usuarios[spec["tecnico"]],
                    "registrado_por": usuarios[spec["registrado_por"]],
                    "descripcion": spec["descripcion"],
                    "observaciones": spec["observaciones"],
                    "resultado": spec["resultado"],
                    "estado_anterior": spec["estado_anterior"],
                    "estado_nuevo": spec["estado_nuevo"],
                },
            )

        SolicitudMantenimiento.objects.update_or_create(
            equipo=Equipo.objects.get(codigo_identificacion="TI-LAP-001"),
            solicitante=usuarios["jperez"],
            descripcion="El teclado presenta teclas intermitentes.",
            defaults={
                "prioridad": SolicitudMantenimiento.Prioridad.MEDIA,
                "estado": SolicitudMantenimiento.Estado.PENDIENTE,
            },
        )
