"""Carga los datos de demostración del sistema en PostgreSQL.

La fuente de verdad del esquema son las migraciones de Django. Este comando
crea/actualiza datos de ejemplo para que el admin y las pruebas tengan un
estado reproducible.
"""
from datetime import date

from django.core.management.base import BaseCommand
from django.db import transaction

from apps.asignaciones.models import Asignacion
from apps.inventario.models import Area, Empleado, Equipo
from apps.mantenimiento.models import Mantenimiento, SolicitudMantenimiento
from apps.usuarios.models import Usuario

DEMO_USERNAMES = ["admin", "tecnico", "psanchez", "rdiaz", "jperez"]

AREAS = [
    "Matemáticas",
    "Secretaría",
    "Ciencias",
    "Biblioteca",
    "TI",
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
        "first_name": "Luis",
        "last_name": "García",
        "email": "luis.garcia@ticontrol.local",
    },
    {
        "username": "psanchez",
        "password": "tec123",
        "rol": Usuario.Rol.TECNICO,
        "first_name": "Pedro",
        "last_name": "Sánchez",
        "email": "pedro.sanchez@ticontrol.local",
    },
    {
        "username": "rdiaz",
        "password": "tec123",
        "rol": Usuario.Rol.TECNICO,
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
        "empleado_documento": "10000001",
    },
]

EMPLEADOS = [
    {
        "nombres": "Juan",
        "apellidos": "Pérez",
        "documento": "10000001",
        "cargo": "Docente",
        "area": "Matemáticas",
        "email": "juan.perez@ticontrol.local",
    },
    {
        "nombres": "María",
        "apellidos": "Torres",
        "documento": "10000002",
        "cargo": "Administrativa",
        "area": "Secretaría",
        "email": "maria.torres@ticontrol.local",
    },
    {
        "nombres": "Carlos",
        "apellidos": "Ruiz",
        "documento": "10000003",
        "cargo": "Docente",
        "area": "Ciencias",
        "email": "carlos.ruiz@ticontrol.local",
    },
    {
        "nombres": "Ana",
        "apellidos": "López",
        "documento": "10000004",
        "cargo": "Administrativa",
        "area": "Biblioteca",
        "email": "ana.lopez@ticontrol.local",
    },
    {
        "nombres": "Luis",
        "apellidos": "García",
        "documento": "10000005",
        "cargo": "Soporte",
        "area": "TI",
        "email": "luis.garcia@ticontrol.local",
    },
]

EQUIPOS = [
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
        "estado": Equipo.Estado.DADO_DE_BAJA,
        "ubicacion": "Almacén de baja",
        "observaciones": "Costo de reparación superior al valor del equipo.",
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

ASIGNACIONES = [
    {
        "equipo": "TI-LAP-001",
        "documento": "10000001",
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
        "documento": "10000002",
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
        "documento": "10000003",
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
        "documento": "10000004",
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
        "documento": "10000005",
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
        "observaciones": "Costo de reparación supera el valor del equipo.",
        "resultado": Equipo.Estado.DADO_DE_BAJA,
        "estado_anterior": Equipo.Estado.OPERATIVO,
        "estado_nuevo": Equipo.Estado.DADO_DE_BAJA,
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
        with transaction.atomic():
            if options["reset"]:
                self._reset()
            self._seed()

        if options["verbosity"] > 0:
            self.stdout.write(
                self.style.SUCCESS(
                    "Demo lista: "
                    f"{Usuario.objects.filter(username__in=DEMO_USERNAMES).count()} usuarios, "
                    f"{Area.objects.count()} áreas, "
                    f"{Empleado.objects.count()} empleados, "
                    f"{Equipo.objects.count()} equipos, "
                    f"{Asignacion.objects.count()} asignaciones, "
                    f"{Mantenimiento.objects.count()} mantenimientos."
                )
            )

    def _reset(self):
        SolicitudMantenimiento.objects.all().delete()
        Mantenimiento.objects.all().delete()
        Asignacion.objects.all().delete()
        Equipo.objects.all().delete()
        Empleado.objects.all().delete()
        Area.objects.all().delete()
        Usuario.objects.filter(username__in=DEMO_USERNAMES).delete()

    def _seed(self):
        areas = {}
        for nombre in AREAS:
            area, _ = Area.objects.update_or_create(
                nombre=nombre,
                defaults={"activo": True},
            )
            areas[nombre] = area

        empleados_por_doc = {}
        for spec in EMPLEADOS:
            empleado, _ = Empleado.objects.update_or_create(
                documento=spec["documento"],
                defaults={
                    "nombres": spec["nombres"],
                    "apellidos": spec["apellidos"],
                    "cargo": spec["cargo"],
                    "area": areas[spec["area"]],
                    "email": spec["email"],
                    "activo": True,
                },
            )
            empleados_por_doc[spec["documento"]] = empleado

        usuarios = {}
        for spec in USUARIOS:
            usuario = Usuario.objects.filter(username=spec["username"]).first()
            if usuario is None:
                usuario = Usuario(username=spec["username"])
            usuario.rol = spec["rol"]
            usuario.first_name = spec["first_name"]
            usuario.last_name = spec["last_name"]
            usuario.email = spec["email"]
            doc = spec.get("empleado_documento")
            usuario.empleado = empleados_por_doc[doc] if doc else None
            usuario.is_active = True
            usuario.is_staff = spec.get("is_staff", False)
            usuario.is_superuser = spec.get("is_superuser", False)
            usuario.set_password(spec["password"])
            usuario.save()
            usuarios[usuario.username] = usuario

        for spec in EQUIPOS:
            Equipo.objects.update_or_create(
                codigo_identificacion=spec["codigo_identificacion"],
                defaults={
                    "tipo": spec["tipo"],
                    "marca": spec["marca"],
                    "modelo": spec["modelo"],
                    "numero_serie": spec["numero_serie"],
                    "fecha_adquisicion": spec["fecha_adquisicion"],
                    "estado": spec["estado"],
                    "ubicacion": spec["ubicacion"],
                    "observaciones": spec["observaciones"],
                },
            )

        for spec in ASIGNACIONES:
            Asignacion.objects.update_or_create(
                equipo=Equipo.objects.get(
                    codigo_identificacion=spec["equipo"]
                ),
                empleado=Empleado.objects.get(documento=spec["documento"]),
                fecha_entrega=spec["fecha_entrega"],
                defaults={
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
