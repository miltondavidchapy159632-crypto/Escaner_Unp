from datetime import date, timedelta

from django.core.exceptions import ValidationError
from django.db import IntegrityError, transaction
from django.test import TestCase
from django.utils import timezone

from apps.inventario.models import Equipo, Facultad
from apps.usuarios.models import Usuario

from .models import Asignacion


class AsignacionModelTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        cls.usuario = Usuario.objects.create_user(
            username="admin",
            password="test12345",
            rol=Usuario.Rol.ADMIN,
        )
        cls.facultad = Facultad.objects.create(nombre="Facultad de Prueba")
        cls.responsable = Usuario.objects.create_user(
            username="jperez",
            password="test12345",
            rol=Usuario.Rol.SOLICITANTE,
            first_name="Juan",
            last_name="Pérez",
            facultad=cls.facultad,
        )
        cls.equipo = Equipo.objects.create(
            codigo_identificacion="TI-ASI-001",
            tipo=Equipo.Tipo.LAPTOP,
            marca="Lenovo",
            modelo="ThinkPad",
            numero_serie="SN-ASI-001",
            fecha_adquisicion=date(2024, 1, 1),
            estado=Equipo.Estado.OPERATIVO,
            facultad=cls.facultad,
        )

    def crear_asignacion(self, **overrides):
        data = {
            "equipo": self.equipo,
            "responsable": self.responsable,
            "fecha_entrega": date(2024, 1, 10),
            "fecha_devolucion_prevista": date(2024, 6, 10),
            "registrado_por": self.usuario,
        }
        data.update(overrides)
        return Asignacion.objects.create(**data)

    def test_una_sola_asignacion_activa_por_equipo(self):
        self.crear_asignacion()
        with self.assertRaises(IntegrityError):
            with transaction.atomic():
                self.crear_asignacion(fecha_entrega=date(2024, 2, 1))

    def test_devolucion_anterior_a_entrega_es_rechazada_por_la_bd(self):
        with self.assertRaises(IntegrityError):
            with transaction.atomic():
                self.crear_asignacion(fecha_devolucion=date(2024, 1, 1))

    def test_clean_rechaza_fecha_de_entrega_futura(self):
        asignacion = Asignacion(
            equipo=self.equipo,
            responsable=self.responsable,
            fecha_entrega=timezone.localdate() + timedelta(days=1),
            registrado_por=self.usuario,
        )
        with self.assertRaises(ValidationError) as ctx:
            asignacion.full_clean()
        self.assertIn("fecha_entrega", ctx.exception.message_dict)

    def test_clean_rechaza_equipo_no_operativo(self):
        self.equipo.estado = Equipo.Estado.EN_REPARACION
        self.equipo.save(update_fields=["estado"])
        asignacion = Asignacion(
            equipo=self.equipo,
            responsable=self.responsable,
            fecha_entrega=date(2024, 1, 10),
            registrado_por=self.usuario,
        )
        with self.assertRaises(ValidationError) as ctx:
            asignacion.full_clean()
        self.assertIn("equipo", ctx.exception.message_dict)

    def test_devolucion_libera_el_equipo(self):
        asignacion = self.crear_asignacion()
        asignacion.fecha_devolucion = timezone.localdate()
        asignacion.save(update_fields=["fecha_devolucion"])
        self.assertFalse(asignacion.activa)
        self.assertTrue(self.equipo.disponible)

    def test_clean_rechaza_alta_sin_responsable(self):
        asignacion = Asignacion(
            equipo=self.equipo,
            fecha_entrega=date(2024, 1, 10),
            registrado_por=self.usuario,
        )
        with self.assertRaises(ValidationError) as ctx:
            asignacion.full_clean()
        self.assertIn("responsable", ctx.exception.message_dict)

    def test_clean_rechaza_responsable_inactivo(self):
        self.responsable.is_active = False
        self.responsable.save(update_fields=["is_active"])
        asignacion = Asignacion(
            equipo=self.equipo,
            responsable=self.responsable,
            fecha_entrega=date(2024, 1, 10),
            registrado_por=self.usuario,
        )
        with self.assertRaises(ValidationError) as ctx:
            asignacion.full_clean()
        self.assertIn("responsable", ctx.exception.message_dict)

    def test_clean_rechaza_responsable_con_rol_incorrecto(self):
        self.responsable.rol = Usuario.Rol.TECNICO
        self.responsable.facultad = None
        self.responsable.save(update_fields=["rol", "facultad"])
        asignacion = Asignacion(
            equipo=self.equipo,
            responsable=self.responsable,
            fecha_entrega=date(2024, 1, 10),
            registrado_por=self.usuario,
        )
        with self.assertRaises(ValidationError) as ctx:
            asignacion.full_clean()
        self.assertIn("responsable", ctx.exception.message_dict)

    def test_clean_rechaza_responsable_de_otra_facultad(self):
        otra_facultad = Facultad.objects.create(nombre="Otra Facultad")
        self.responsable.facultad = otra_facultad
        self.responsable.save(update_fields=["facultad"])
        asignacion = Asignacion(
            equipo=self.equipo,
            responsable=self.responsable,
            fecha_entrega=date(2024, 1, 10),
            registrado_por=self.usuario,
        )
        with self.assertRaises(ValidationError) as ctx:
            asignacion.full_clean()
        self.assertIn("equipo", ctx.exception.message_dict)

    def test_alta_guarda_snapshot_historico_del_responsable(self):
        asignacion = self.crear_asignacion()
        self.assertEqual(asignacion.responsable_nombre, "Juan Pérez")

        self.responsable.first_name = "Juan Alberto"
        self.responsable.last_name = "Pérez Soto"
        self.responsable.save(update_fields=["first_name", "last_name"])
        asignacion.refresh_from_db()
        self.assertEqual(asignacion.responsable_nombre, "Juan Pérez")

    def test_asignacion_historica_sin_responsable_conserva_nombre(self):
        asignacion = Asignacion.objects.create(
            equipo=self.equipo,
            responsable=None,
            responsable_nombre="Docente Migrado",
            fecha_entrega=date(2024, 1, 10),
            registrado_por=self.usuario,
        )
        asignacion.full_clean()
        self.assertIsNone(asignacion.responsable_id)
        self.assertEqual(asignacion.responsable_nombre, "Docente Migrado")
        self.assertIn("Docente Migrado", str(asignacion))
