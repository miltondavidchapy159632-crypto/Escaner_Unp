import os
from io import StringIO
from unittest.mock import patch

from django.core.management import call_command
from django.core.management.base import CommandError
from django.test import RequestFactory, SimpleTestCase, TestCase, override_settings
from django.urls import reverse

from apps.asignaciones.models import Asignacion
from apps.inventario.models import Equipo, Facultad
from apps.mantenimiento.models import Mantenimiento
from apps.usuarios.models import Usuario

from .context_processors import ti_user


class AndroidDownloadTests(SimpleTestCase):
    @override_settings(ANDROID_APK_URL="https://downloads.example.com/ticontrol.apk")
    def test_login_publica_el_enlace_de_descarga(self):
        response = self.client.get(reverse("home"))
        self.assertContains(response, "Descargar APK para Android")
        self.assertContains(response, 'href="https://downloads.example.com/ticontrol.apk"')

    @override_settings(ANDROID_APK_URL="")
    def test_login_oculta_la_descarga_sin_apk(self):
        response = self.client.get(reverse("home"))
        self.assertNotContains(response, "Descargar APK para Android")


@override_settings(DEBUG=True)
class SeedDemoTests(TestCase):
    def test_seed_demo_crea_datos_y_es_idempotente(self):
        call_command("seed_demo", verbosity=0)
        counts = {
            "usuarios": Usuario.objects.filter(
                username__in=[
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
            ).count(),
            "facultades": Facultad.objects.count(),
            "equipos": Equipo.objects.count(),
            "asignaciones": Asignacion.objects.count(),
            "mantenimientos": Mantenimiento.objects.count(),
        }
        self.assertEqual(
            counts,
            {
                "usuarios": 9,
                "facultades": 14,
                "equipos": 140,
                "asignaciones": 5,
                "mantenimientos": 6,
            },
        )

        call_command("seed_demo", verbosity=0)
        self.assertEqual(Facultad.objects.count(), 14)
        self.assertFalse(
            Usuario.objects.filter(
                rol=Usuario.Rol.SOLICITANTE, facultad__isnull=True
            ).exists()
        )
        self.assertFalse(Equipo.objects.filter(facultad__isnull=True).exists())
        self.assertEqual(Usuario.objects.count(), 9)
        self.assertEqual(Equipo.objects.count(), 140)
        self.assertEqual(Asignacion.objects.count(), 5)
        self.assertEqual(Mantenimiento.objects.count(), 6)
        self.assertFalse(
            Equipo.objects.exclude(
                estado__in=[
                    Equipo.Estado.OPERATIVO,
                    Equipo.Estado.EN_REPARACION,
                ]
            ).exists()
        )
        for facultad in Facultad.objects.all():
            with self.subTest(facultad=facultad.nombre):
                self.assertEqual(facultad.equipos.count(), 10)

        admin = Usuario.objects.get(username="admin")
        self.assertTrue(admin.is_superuser)
        self.assertTrue(admin.check_password("admin123"))
        self.assertEqual(admin.rol, Usuario.Rol.ADMIN)

        solicitante = Usuario.objects.get(username="jperez")
        self.assertEqual(solicitante.rol, Usuario.Rol.SOLICITANTE)
        self.assertEqual(
            solicitante.facultad, Facultad.objects.get(nombre="Ciencias")
        )

    def test_seed_demo_con_reset_restaura_los_datos(self):
        call_command("seed_demo", verbosity=0)
        Equipo.objects.create(
            codigo_identificacion="TI-EXTRA-999",
            tipo=Equipo.Tipo.OTRO,
            marca="Extra",
            modelo="Extra",
            fecha_adquisicion="2024-01-01",
            estado=Equipo.Estado.OPERATIVO,
            facultad=Facultad.objects.get(nombre="Ingeniería Industrial"),
        )
        self.assertEqual(Equipo.objects.count(), 141)

        call_command("seed_demo", reset=True, verbosity=0)
        self.assertEqual(Equipo.objects.count(), 140)
        self.assertFalse(
            Equipo.objects.filter(codigo_identificacion="TI-EXTRA-999").exists()
        )


class SolicitanteContextTests(TestCase):
    def test_contexto_usa_facultad_directa(self):
        facultad = Facultad.objects.create(nombre="Facultad de Prueba")
        solicitante = Usuario.objects.create_user(
            username="sol_contexto",
            password="clave123",
            rol=Usuario.Rol.SOLICITANTE,
            facultad=facultad,
        )
        request = RequestFactory().get("/panel/")
        request.user = solicitante

        contexto = ti_user(request)["ti_user"]
        self.assertNotIn("empleadoId", contexto)
        self.assertEqual(contexto["facultadNombre"], facultad.nombre)
        self.assertEqual(contexto["facultades"], [])


@override_settings(
    DEBUG=False,
    TESTING=False,
    SECRET_KEY="clave-de-prueba-" * 6,
    ALLOWED_HOSTS=["testserver"],
    SECURE_SSL_REDIRECT=True,
    SECURE_COOKIES=True,
    SECURE_HSTS_SECONDS=31536000,
    SECURE_HSTS_INCLUDE_SUBDOMAINS=True,
    SECURE_HSTS_PRELOAD=True,
)
class ProductionSafetyTests(TestCase):
    def test_seed_demo_se_rechaza_en_produccion(self):
        with self.assertRaises(CommandError):
            call_command("seed_demo", verbosity=0)

    def test_check_production_rechaza_password_demo(self):
        Usuario.objects.create_user(
            username="demo_produccion",
            password="admin123",
            rol=Usuario.Rol.ADMIN,
        )
        with self.assertRaises(CommandError):
            call_command("check_production", stdout=StringIO())

    def test_check_production_rechaza_password_de_solicitante_demo(self):
        Usuario.objects.create_user(
            username="solicitante_demo",
            password="sol123",
            rol=Usuario.Rol.SOLICITANTE,
        )
        with self.assertRaises(CommandError):
            call_command("check_production", stdout=StringIO())

    def test_check_production_acepta_password_unica(self):
        Usuario.objects.create_superuser(
            username="admin_produccion",
            email="admin@produccion.local",
            password="ClaveUnica-Produccion-2026",
            rol=Usuario.Rol.ADMIN,
        )
        output = StringIO()
        call_command("check_production", stdout=output)
        self.assertIn("Producción segura", output.getvalue())

    def test_produccion_envia_cabeceras_de_seguridad(self):
        response = self.client.get(reverse("home"), secure=True)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response.headers["Strict-Transport-Security"],
            "max-age=31536000; includeSubDomains; preload",
        )
        self.assertEqual(response.headers["X-Content-Type-Options"], "nosniff")

    def test_produccion_rechaza_host_no_permitido(self):
        response = self.client.get(
            reverse("home"), secure=True, HTTP_HOST="no-autorizado.example"
        )
        self.assertEqual(response.status_code, 400)


@override_settings(SERVE_API_DOCS=False)
@override_settings(DEBUG=False)
class BootstrapAdminTests(TestCase):
    credentials = {
        "DJANGO_SUPERUSER_USERNAME": "responsable-ticontrol",
        "DJANGO_SUPERUSER_EMAIL": "responsable@example.com",
        "DJANGO_SUPERUSER_PASSWORD": "Clave-aislada-42-para-inicio",
    }

    def test_crea_administrador_y_el_reinicio_no_reemplaza_su_clave(self):
        with patch.dict(os.environ, self.credentials):
            call_command("bootstrap_admin", stdout=StringIO())
        usuario = Usuario.objects.get()
        self.assertEqual(usuario.rol, Usuario.Rol.ADMIN)
        self.assertTrue(usuario.is_staff and usuario.is_superuser and usuario.is_active)
        self.assertTrue(
            usuario.check_password(self.credentials["DJANGO_SUPERUSER_PASSWORD"])
        )

        with patch.dict(
            os.environ, {"DJANGO_SUPERUSER_PASSWORD": "otra-clave-para-el-reinicio"}
        ):
            call_command("bootstrap_admin", stdout=StringIO())
        usuario.refresh_from_db()
        self.assertEqual(Usuario.objects.count(), 1)
        self.assertTrue(
            usuario.check_password(self.credentials["DJANGO_SUPERUSER_PASSWORD"])
        )

    def test_rechaza_variables_vacias_y_clave_demo(self):
        for password in ("", "admin123"):
            with self.subTest(password=password), patch.dict(
                os.environ, {**self.credentials, "DJANGO_SUPERUSER_PASSWORD": password}
            ):
                with self.assertRaises(CommandError):
                    call_command("bootstrap_admin", stdout=StringIO())
        self.assertFalse(Usuario.objects.exists())

    def test_omite_inicializacion_si_la_base_ya_tiene_cuentas(self):
        usuario = Usuario.objects.create_user(username="tecnico-existente")
        with patch.dict(os.environ, self.credentials):
            call_command("bootstrap_admin", stdout=StringIO())
        self.assertEqual(
            list(Usuario.objects.values_list("pk", flat=True)), [usuario.pk]
        )


class ApiDocumentationVisibilityTests(SimpleTestCase):
    @override_settings(DEBUG=False, SERVE_API_DOCS=False)
    def test_documentacion_oculta_en_produccion(self):
        for nombre in ("api-schema", "api-docs", "api-redoc"):
            with self.subTest(nombre=nombre):
                self.assertEqual(
                    self.client.get(reverse(nombre)).status_code, 404
                )

    @override_settings(SERVE_API_DOCS=True)
    def test_documentacion_se_puede_habilitar_explicitamente(self):
        for nombre in ("api-schema", "api-docs", "api-redoc"):
            with self.subTest(nombre=nombre):
                self.assertEqual(
                    self.client.get(reverse(nombre)).status_code, 200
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
            reverse("admin:inventario_equipo_changelist"),
            reverse("admin:asignaciones_asignacion_changelist"),
            reverse("admin:mantenimiento_mantenimiento_changelist"),
        ]
        for url in urls:
            with self.subTest(url=url):
                response = self.client.get(url)
                self.assertEqual(response.status_code, 200)

    def test_admin_alta_usuario_usa_facultad_sin_empleado(self):
        self.client.force_login(self.admin)
        response = self.client.get(reverse("admin:usuarios_usuario_add"))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'id="id_facultad"')
        self.assertNotContains(response, 'id="id_empleado"')
        self.assertNotContains(response, 'id="id_usable_password"')

    def test_admin_alta_asignacion_usa_responsable(self):
        self.client.force_login(self.admin)
        response = self.client.get(reverse("admin:asignaciones_asignacion_add"))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'id="id_responsable"')
        self.assertNotContains(response, 'id="id_empleado"')
