from django.core.exceptions import ValidationError
from django.db import connection
from django.db.migrations.executor import MigrationExecutor
from django.test import TestCase, TransactionTestCase

from apps.inventario.models import Facultad
from apps.usuarios.models import Usuario


class UsuarioFacultadTests(TestCase):
    def setUp(self):
        self.facultad = Facultad.objects.create(nombre="Facultad de Prueba")

    def test_solicitante_no_requiere_empleado_pero_si_facultad(self):
        solicitante = Usuario(
            username="sol_modelo",
            password="clave123",
            rol=Usuario.Rol.SOLICITANTE,
            facultad=self.facultad,
        )
        solicitante.full_clean()

        solicitante.facultad = None
        with self.assertRaises(ValidationError) as error:
            solicitante.full_clean()
        self.assertIn("facultad", error.exception.message_dict)

    def test_otro_rol_no_puede_tener_facultad_directa(self):
        tecnico = Usuario(
            username="tec_modelo",
            password="clave123",
            rol=Usuario.Rol.TECNICO,
            facultad=self.facultad,
        )
        with self.assertRaises(ValidationError) as error:
            tecnico.full_clean()
        self.assertIn("facultad", error.exception.message_dict)


class UsuarioFacultadMigrationTests(TransactionTestCase):
    migrate_from = [
        ("inventario", "0003_facultad_codigo"),
        ("usuarios", "0004_usuario_facultades"),
    ]
    migrate_to = [("usuarios", "0005_usuario_facultad")]

    def setUp(self):
        executor = MigrationExecutor(connection)
        executor.migrate(self.migrate_from)
        apps = executor.loader.project_state(self.migrate_from).apps
        FacultadHistorica = apps.get_model("inventario", "Facultad")
        AreaHistorica = apps.get_model("inventario", "Area")
        EmpleadoHistorico = apps.get_model("inventario", "Empleado")
        UsuarioHistorico = apps.get_model("usuarios", "Usuario")

        facultad = FacultadHistorica.objects.create(
            nombre="Facultad Migrada", codigo="FM"
        )
        area = AreaHistorica.objects.create(nombre="Área Migrada")
        empleado = EmpleadoHistorico.objects.create(
            nombres="Migrado",
            apellidos="Completo",
            documento="MIG-001",
            cargo="Docente",
            area=area,
            facultad=facultad,
        )
        empleado_sin_facultad = EmpleadoHistorico.objects.create(
            nombres="Migrado",
            apellidos="Sin facultad",
            documento="MIG-002",
            cargo="Docente",
            area=area,
        )
        self.usuario_completo = UsuarioHistorico.objects.create(
            username="migrado_completo",
            rol="SOLICITANTE",
            empleado=empleado,
        )
        self.usuario_incompleto = UsuarioHistorico.objects.create(
            username="migrado_incompleto",
            rol="SOLICITANTE",
            empleado=empleado_sin_facultad,
        )
        self.usuario_sin_empleado = UsuarioHistorico.objects.create(
            username="migrado_sin_empleado",
            rol="SOLICITANTE",
        )
        self.facultad_id = facultad.pk

        executor = MigrationExecutor(connection)
        executor.migrate(self.migrate_to)
        self.apps = executor.loader.project_state(self.migrate_to).apps

    def tearDown(self):
        executor = MigrationExecutor(connection)
        executor.migrate(executor.loader.graph.leaf_nodes())

    def test_backfill_solo_copia_facultad_real_del_empleado(self):
        UsuarioMigrado = self.apps.get_model("usuarios", "Usuario")
        self.assertEqual(
            UsuarioMigrado.objects.get(pk=self.usuario_completo.pk).facultad_id,
            self.facultad_id,
        )
        self.assertIsNone(
            UsuarioMigrado.objects.get(pk=self.usuario_incompleto.pk).facultad_id
        )
        self.assertIsNone(
            UsuarioMigrado.objects.get(pk=self.usuario_sin_empleado.pk).facultad_id
        )
