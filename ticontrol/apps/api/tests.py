from datetime import timedelta

from django.core.management import call_command
from django.test import TestCase
from django.urls import reverse
from django.utils import timezone
from rest_framework.test import APIClient, APITestCase

from apps.asignaciones.models import Asignacion
from apps.inventario.models import Area, Empleado, Equipo
from apps.mantenimiento.models import Mantenimiento
from apps.usuarios.models import Usuario


def iniciar_sesion(client, username="admin", password="admin123"):
    response = client.post(
        reverse("api:auth-login"),
        {"username": username, "password": password, "remember": False},
        format="json",
    )
    assert response.status_code == 200, response.content
    return response


class ApiBaseTests(APITestCase):
    @classmethod
    def setUpTestData(cls):
        call_command("seed_demo", verbosity=0)

    def login(self, username="admin", password="admin123"):
        return iniciar_sesion(self.client, username, password)


class AutenticacionApiTests(ApiBaseTests):
    def test_login_crea_sesion_y_permite_consultar_usuario(self):
        response = self.login()
        self.assertEqual(response.data["user"]["username"], "admin")
        self.assertEqual(response.data["user"]["rol"], Usuario.Rol.ADMIN)

        response = self.client.get(reverse("api:auth-me"))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["user"]["username"], "admin")

    def test_login_rechaza_credenciales_incorrectas(self):
        response = self.client.post(
            reverse("api:auth-login"),
            {"username": "admin", "password": "incorrecta"},
            format="json",
        )
        self.assertEqual(response.status_code, 401)

    def test_logout_elimina_la_sesion(self):
        self.login()
        response = self.client.post(reverse("api:auth-logout"), {}, format="json")
        self.assertEqual(response.status_code, 204)
        response = self.client.get(reverse("api:auth-me"))
        self.assertEqual(response.status_code, 401)

    def test_pagina_protegida_redirige_al_login(self):
        response = self.client.get("/equipos.html")
        self.assertEqual(response.status_code, 302)
        self.assertIn("/?next=/equipos.html", response["Location"])

        self.login()
        response = self.client.get("/equipos.html")
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Inventario de equipos")

    def test_login_page_establece_cookie_csrf(self):
        response = self.client.get(reverse("home"))
        self.assertEqual(response.status_code, 200)
        self.assertIn("csrftoken", response.cookies)

    def test_csrf_es_obligatorio_para_escritura(self):
        client = APIClient(enforce_csrf_checks=True)
        client.get(reverse("api:auth-csrf"))
        response = client.post(
            reverse("api:auth-login"),
            {"username": "admin", "password": "admin123"},
            format="json",
        )
        self.assertEqual(response.status_code, 403)
        token = client.cookies["csrftoken"].value
        response = client.post(
            reverse("api:auth-login"),
            {"username": "admin", "password": "admin123"},
            format="json",
            HTTP_X_CSRFTOKEN=token,
        )
        self.assertEqual(response.status_code, 200)


class EquiposApiTests(ApiBaseTests):
    def test_listado_incluye_contrato_para_el_frontend(self):
        self.login()
        response = self.client.get(reverse("api:equipos"))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(response.data), 8)
        equipo = next(item for item in response.data if item["codigo"] == "TI-LAP-001")
        self.assertEqual(equipo["tipo"], "Laptop")
        self.assertEqual(equipo["estado"], "Operativo")
        self.assertEqual(equipo["tipoCodigo"], "LAPTOP")
        self.assertTrue(equipo["asignacionActiva"])

    def test_tecnico_no_puede_crear_equipo(self):
        self.login("tecnico", "tec123")
        response = self.client.post(
            reverse("api:equipos"),
            {
                "codigo": "TI-NUEVO-001",
                "tipo": "Laptop",
                "marca": "Lenovo",
                "modelo": "Nuevo",
                "serie": "SN-NUEVO-001",
                "fechaAdquisicion": "2025-01-01",
                "estado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 403)
        self.assertIn("administrador", response.data["detail"].lower())

    def test_codigo_duplicado_devuelve_400(self):
        self.login()
        response = self.client.post(
            reverse("api:equipos"),
            {
                "codigo": "TI-LAP-001",
                "tipo": "Laptop",
                "marca": "Otra",
                "modelo": "Otro",
                "serie": "SN-DUP-001",
                "fechaAdquisicion": "2025-01-01",
                "estado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("codigo", response.data)

    def test_dos_navegadores_ven_el_mismo_equipo(self):
        self.login()
        response = self.client.post(
            reverse("api:equipos"),
            {
                "codigo": "ti-compartido-001",
                "tipo": "Computadora de escritorio",
                "marca": "Dell",
                "modelo": "OptiPlex",
                "serie": "SN-COMP-001",
                "fechaAdquisicion": "2025-01-01",
                "estado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 201)
        self.assertEqual(response.data["codigo"], "TI-COMPARTIDO-001")

        disponibles = self.client.get(reverse("api:equipos-disponibles"))
        self.assertIn(
            "TI-COMPARTIDO-001",
            [equipo["codigo"] for equipo in disponibles.data],
        )

        otro = APIClient()
        iniciar_sesion(otro)
        response = otro.get(reverse("api:equipos"))
        self.assertIn(
            "TI-COMPARTIDO-001",
            [equipo["codigo"] for equipo in response.data],
        )

    def test_escanner_devuelve_404_para_codigo_inexistente(self):
        self.login()
        response = self.client.get(
            reverse("api:escaner", kwargs={"codigo": "NO-EXISTE"})
        )
        self.assertEqual(response.status_code, 404)
        self.assertIn("No existe", response.data["detail"])

    def test_escanner_devuelve_ficha_completa(self):
        self.login()
        response = self.client.get(
            reverse("api:escaner", kwargs={"codigo": "TI-LAP-001"})
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["equipo"]["codigo"], "TI-LAP-001")
        self.assertIsNotNone(response.data["asignacionActiva"])
        self.assertGreaterEqual(len(response.data["historial"]), 1)


class AsignacionesApiTests(ApiBaseTests):
    def test_crear_y_devolver_asignacion(self):
        self.login()
        hoy = timezone.localdate()
        response = self.client.post(
            reverse("api:asignaciones"),
            {
                "equipoCodigo": "TI-MON-004",
                "empleadoId": 1,
                "fechaEntrega": str(hoy - timedelta(days=5)),
                "fechaPrevista": str(hoy + timedelta(days=30)),
                "obsEntrega": "Entrega de prueba",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 201, response.content)
        asignacion_id = response.data["id"]
        self.assertTrue(response.data["activa"])

        response = self.client.post(
            reverse("api:asignaciones"),
            {
                "equipoCodigo": "TI-MON-004",
                "empleadoId": 2,
                "fechaEntrega": str(hoy),
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)

        response = self.client.post(
            reverse("api:asignacion-devolver", kwargs={"pk": asignacion_id}),
            {
                "fechaDevolucion": str(hoy),
                "obsDevolucion": "Devuelto en buen estado",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 200, response.content)
        self.assertFalse(response.data["activa"])

        response = self.client.post(
            reverse("api:asignacion-devolver", kwargs={"pk": asignacion_id}),
            {"fechaDevolucion": str(hoy)},
            format="json",
        )
        self.assertEqual(response.status_code, 400)

    def test_tecnico_no_puede_asignar(self):
        self.login("tecnico", "tec123")
        response = self.client.post(
            reverse("api:asignaciones"),
            {
                "equipoCodigo": "TI-MON-004",
                "empleadoId": 1,
                "fechaEntrega": str(timezone.localdate()),
            },
            format="json",
        )
        self.assertEqual(response.status_code, 403)


class MantenimientoApiTests(ApiBaseTests):
    def test_tecnico_solo_puede_registrarse_a_si_mismo(self):
        self.login("tecnico", "tec123")
        response = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-LAP-002",
                "tecnico": "psanchez",
                "fecha": str(timezone.localdate()),
                "tipo": "Revisión",
                "descripcion": "Diagnóstico de batería",
                "resultado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 201, response.content)
        self.assertEqual(response.data["tecnico"], "tecnico")
        equipo = Equipo.objects.get(codigo_identificacion="TI-LAP-002")
        self.assertEqual(equipo.estado, Equipo.Estado.OPERATIVO)

    def test_admin_puede_registrar_para_un_tecnico(self):
        self.login()
        response = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-PC-008",
                "tecnico": "psanchez",
                "fecha": str(timezone.localdate()),
                "tipo": "Limpieza",
                "descripcion": "Limpieza interna",
                "resultado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 201, response.content)
        self.assertEqual(response.data["tecnico"], "psanchez")
        self.assertEqual(response.data["estadoAnterior"], "En reparación")
        self.assertEqual(response.data["estadoNuevo"], "Operativo")
        self.assertEqual(
            Mantenimiento.objects.filter(
                equipo__codigo_identificacion="TI-PC-008"
            ).count(),
            2,
        )

    def test_no_permite_intervenir_equipo_dado_de_baja(self):
        self.login()
        response = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-IMP-005",
                "tecnico": "tecnico",
                "fecha": str(timezone.localdate()),
                "tipo": "Revisión",
                "descripcion": "Intento",
                "resultado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)


class EstadisticasApiTests(ApiBaseTests):
    def test_estadisticas_iniciales(self):
        self.login()
        response = self.client.get(reverse("api:estadisticas"))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["equipos"]["total"], 8)
        self.assertEqual(response.data["asignaciones"]["activas"], 3)
        self.assertEqual(response.data["asignaciones"]["devueltas"], 2)
        self.assertEqual(response.data["asignaciones"]["disponibles"], 2)
        self.assertEqual(response.data["mantenimientos"]["total"], 6)


class DocumentacionApiTests(ApiBaseTests):
    def test_schema_y_swagger_disponibles(self):
        schema = self.client.get(reverse("api-schema"))
        self.assertEqual(schema.status_code, 200)
        self.assertIn(b"openapi", schema.content)
        docs = self.client.get(reverse("api-docs"))
        self.assertEqual(docs.status_code, 200)
        self.assertContains(docs, "swagger-ui")
