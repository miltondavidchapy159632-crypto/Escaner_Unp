from datetime import date

from django.core.exceptions import ValidationError
from django.db import IntegrityError, transaction
from django.test import TestCase

from .models import Equipo, Facultad


class InventarioModelTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        cls.facultad = Facultad.objects.create(nombre="Facultad de Prueba")

    def crear_equipo(self, codigo="TI-TEST-001", serie="SN-TEST-001", estado=None):
        return Equipo.objects.create(
            codigo_identificacion=codigo,
            tipo=Equipo.Tipo.LAPTOP,
            marca="Marca",
            modelo="Modelo",
            numero_serie=serie,
            fecha_adquisicion=date(2024, 1, 1),
            estado=estado or Equipo.Estado.OPERATIVO,
            facultad=self.facultad,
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

    def test_codigo_usa_iniciales_significativas(self):
        ciencias = Facultad.objects.create(nombre="Facultad de Ciencias")
        administrativas = Facultad.objects.create(
            nombre="Facultad de Ciencias Administrativas"
        )
        ingenieria = Facultad.objects.create(nombre="Facultad de Ingeniería")
        urbanismo = Facultad.objects.create(
            nombre="Facultad de Arquitectura y Urbanismo"
        )

        self.assertEqual(ciencias.codigo, "FC")
        self.assertEqual(administrativas.codigo, "FCA")
        self.assertEqual(ingenieria.codigo, "FI")
        self.assertEqual(urbanismo.codigo, "FAU")

    def test_colision_de_codigo_agrega_sufijo_y_no_cambia_al_renombrar(self):
        primera = Facultad.objects.create(nombre="Facultad de Ciencias")
        segunda = Facultad.objects.create(nombre="Facultad de Comunicación")

        self.assertEqual(primera.codigo, "FC")
        self.assertEqual(segunda.codigo, "FC2")

        segunda.nombre = "Facultad de Ciencias Sociales"
        segunda.save()
        segunda.refresh_from_db()
        self.assertEqual(segunda.codigo, "FC2")

    def test_nombre_duplicado_ignora_espacios_y_acentos(self):
        Facultad.objects.create(nombre="Facultad de Ingeniería")
        duplicada = Facultad(nombre="  FACULTAD   DE INGENIERIA  ")

        with self.assertRaises(ValidationError) as error:
            duplicada.clean()

        self.assertIn("nombre", error.exception.message_dict)
