from django.core.management import call_command
from django.test import TestCase
from django.urls import reverse

from apps.asignaciones.models import Asignacion
from apps.inventario.models import Area, Empleado, Equipo
from apps.mantenimiento.models import Mantenimiento
from apps.usuarios.models import Usuario


class SeedDemoTests(TestCase):
    def test_seed_demo_crea_datos_y_es_idempotente(self):
        call_command("seed_demo", verbosity=0)
        counts = {
            "usuarios": Usuario.objects.filter(
                username__in=["admin", "tecnico", "psanchez", "rdiaz"]
            ).count(),
            "areas": Area.objects.count(),
            "empleados": Empleado.objects.count(),
            "equipos": Equipo.objects.count(),
            "asignaciones": Asignacion.objects.count(),
            "mantenimientos": Mantenimiento.objects.count(),
        }
        self.assertEqual(
            counts,
            {
                "usuarios": 4,
                "areas": 5,
                "empleados": 5,
                "equipos": 8,
                "asignaciones": 5,
                "mantenimientos": 6,
            },
        )

        call_command("seed_demo", verbosity=0)
        self.assertEqual(Area.objects.count(), 5)
        self.assertEqual(Empleado.objects.count(), 5)
        self.assertEqual(Equipo.objects.count(), 8)
        self.assertEqual(Asignacion.objects.count(), 5)
        self.assertEqual(Mantenimiento.objects.count(), 6)

        admin = Usuario.objects.get(username="admin")
        self.assertTrue(admin.is_superuser)
        self.assertTrue(admin.check_password("admin123"))
        self.assertEqual(admin.rol, Usuario.Rol.ADMIN)

    def test_seed_demo_con_reset_restaura_los_datos(self):
        call_command("seed_demo", verbosity=0)
        Equipo.objects.create(
            codigo_identificacion="TI-EXTRA-999",
            tipo=Equipo.Tipo.OTRO,
            marca="Extra",
            modelo="Extra",
            fecha_adquisicion="2024-01-01",
            estado=Equipo.Estado.OPERATIVO,
        )
        self.assertEqual(Equipo.objects.count(), 9)

        call_command("seed_demo", reset=True, verbosity=0)
        self.assertEqual(Equipo.objects.count(), 8)
        self.assertFalse(
            Equipo.objects.filter(codigo_identificacion="TI-EXTRA-999").exists()
        )


class AdminSmokeTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        cls.admin = Usuario.objects.create_superuser(
            username="admin_test",
            email="admin@test.local",
            password="test12345",
            rol=Usuario.Rol.ADMIN,
        )

    def test_home_muestra_el_login_del_sistema(self):
        response = self.client.get(reverse("home"))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Sistema de Control TI")
        self.assertContains(response, "Iniciar sesión")

    def test_health_responde_ok(self):
        response = self.client.get(reverse("health"))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"status": "ok", "database": "ok"})

    def test_admin_changelists_autenticados(self):
        self.client.force_login(self.admin)
        urls = [
            reverse("admin:index"),
            reverse("admin:usuarios_usuario_changelist"),
            reverse("admin:inventario_area_changelist"),
            reverse("admin:inventario_empleado_changelist"),
            reverse("admin:inventario_equipo_changelist"),
            reverse("admin:asignaciones_asignacion_changelist"),
            reverse("admin:mantenimiento_mantenimiento_changelist"),
        ]
        for url in urls:
            with self.subTest(url=url):
                response = self.client.get(url)
                self.assertEqual(response.status_code, 200)
