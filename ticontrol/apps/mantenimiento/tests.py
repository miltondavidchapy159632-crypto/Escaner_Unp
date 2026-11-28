from datetime import date, timedelta

from django.core.exceptions import ValidationError
from django.test import TestCase
from django.utils import timezone

from apps.inventario.models import Equipo, Facultad
from apps.usuarios.models import Usuario

from .models import Mantenimiento, SolicitudMantenimiento


class MantenimientoModelTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        cls.admin = Usuario.objects.create_user(
            username="admin",
            password="test12345",
            rol=Usuario.Rol.ADMIN,
        )
        cls.facultad = Facultad.objects.create(nombre="Facultad de Prueba")
        cls.tecnico = Usuario.objects.create_user(
            username="tecnico",
            password="test12345",
            rol=Usuario.Rol.TECNICO,
        )
        cls.tecnico.facultades.add(cls.facultad)
        cls.equipo = Equipo.objects.create(
            codigo_identificacion="TI-MAN-001",
            tipo=Equipo.Tipo.DESKTOP,
            marca="Dell",
            modelo="OptiPlex",
            numero_serie="SN-MAN-001",
            fecha_adquisicion=date(2024, 1, 1),
            estado=Equipo.Estado.OPERATIVO,
            facultad=cls.facultad,
        )

    def crear_mantenimiento(self, **overrides):
        data = {
            "equipo": self.equipo,
            "tecnico": self.tecnico,
            "registrado_por": self.tecnico,
            "fecha": date(2024, 1, 15),
            "tipo": Mantenimiento.Tipo.REVISION,
            "descripcion": "Revisión de prueba",
            "resultado": Equipo.Estado.OPERATIVO,
            "estado_anterior": Equipo.Estado.OPERATIVO,
            "estado_nuevo": Equipo.Estado.OPERATIVO,
        }
        data.update(overrides)
        return Mantenimiento(**data)

    def test_tecnico_debe_ser_usuario_tecnico(self):
        mantenimiento = self.crear_mantenimiento(
            tecnico=self.admin,
            registrado_por=self.admin,
        )
        with self.assertRaises(ValidationError) as ctx:
            mantenimiento.full_clean()
        self.assertIn("tecnico", ctx.exception.message_dict)

    def test_resultado_y_estado_nuevo_deben_coincidir(self):
        mantenimiento = self.crear_mantenimiento(
            resultado=Equipo.Estado.OPERATIVO,
            estado_nuevo=Equipo.Estado.EN_REPARACION,
        )
        with self.assertRaises(ValidationError) as ctx:
            mantenimiento.full_clean()
        self.assertIn("estado_nuevo", ctx.exception.message_dict)

    def test_fecha_no_puede_ser_futura(self):
        mantenimiento = self.crear_mantenimiento(
            fecha=timezone.localdate() + timedelta(days=1)
        )
        with self.assertRaises(ValidationError) as ctx:
            mantenimiento.full_clean()
        self.assertIn("fecha", ctx.exception.message_dict)

    def test_mantenimiento_valido(self):
        mantenimiento = self.crear_mantenimiento()
        mantenimiento.full_clean()
        mantenimiento.save()
        self.assertEqual(Mantenimiento.objects.count(), 1)

    def test_solicitud_exige_tecnico_con_rol_tecnico(self):
        solicitud = SolicitudMantenimiento(
            equipo=self.equipo,
            solicitante=self.admin,
            descripcion="Solicitud de prueba",
            tecnico_asignado=self.admin,
        )
        with self.assertRaises(ValidationError) as ctx:
            solicitud.full_clean()
        self.assertIn("tecnico_asignado", ctx.exception.message_dict)
