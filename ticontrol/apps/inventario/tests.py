from datetime import date

from django.db import IntegrityError, transaction
from django.test import TestCase

from .models import Area, Empleado, Equipo


class InventarioModelTests(TestCase):
    def crear_equipo(self, codigo="TI-TEST-001", serie="SN-TEST-001", estado=None):
        return Equipo.objects.create(
            codigo_identificacion=codigo,
            tipo=Equipo.Tipo.LAPTOP,
            marca="Marca",
            modelo="Modelo",
            numero_serie=serie,
            fecha_adquisicion=date(2024, 1, 1),
            estado=estado or Equipo.Estado.OPERATIVO,
        )

    def test_codigo_se_normaliza_a_mayusculas(self):
        equipo = self.crear_equipo(codigo=" ti-test-001 ")
        equipo.refresh_from_db()
        self.assertEqual(equipo.codigo_identificacion, "TI-TEST-001")

    def test_codigo_duplicado_no_se_permite(self):
        self.crear_equipo(codigo="TI-DUP-001", serie="SN-DUP-1")
        with self.assertRaises(IntegrityError):
            with transaction.atomic():
                self.crear_equipo(codigo="TI-DUP-001", serie="SN-DUP-2")

    def test_serie_unica_cuando_no_esta_vacia(self):
        self.crear_equipo(codigo="TI-SER-001", serie="sn-repetida")
        with self.assertRaises(IntegrityError):
            with transaction.atomic():
                self.crear_equipo(codigo="TI-SER-002", serie="SN-REPETIDA")

    def test_serie_vacia_no_bloquea_varios_equipos(self):
        self.crear_equipo(codigo="TI-VAC-001", serie="")
        self.crear_equipo(codigo="TI-VAC-002", serie="")
        self.assertEqual(Equipo.objects.count(), 2)

    def test_disponibilidad_respeta_estado(self):
        operativo = self.crear_equipo(codigo="TI-OPE-001", serie="SN-OPE")
        reparacion = self.crear_equipo(
            codigo="TI-REP-001",
            serie="SN-REP",
            estado=Equipo.Estado.EN_REPARACION,
        )
        self.assertTrue(operativo.disponible)
        self.assertFalse(reparacion.disponible)

    def test_empleado_relacionado_con_area(self):
        area = Area.objects.create(nombre="TI")
        empleado = Empleado.objects.create(
            nombres="Ana",
            apellidos="López",
            documento="99999999",
            cargo="Soporte",
            area=area,
        )
        self.assertEqual(empleado.nombre_completo, "Ana López")
        self.assertEqual(str(empleado), "Ana López (99999999)")
