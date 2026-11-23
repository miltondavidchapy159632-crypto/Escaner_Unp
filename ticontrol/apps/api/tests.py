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
        response = self.client.get("/panel.html")
        self.assertEqual(response.status_code, 302)
        self.assertIn("/?next=/panel.html", response["Location"])

        self.login()
        response = self.client.get("/panel.html")
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Panel de control")

    def test_paginas_legacy_redirigen_al_panel(self):
        self.login()
        for pagina in ["equipos.html", "asignaciones.html", "mantenimiento.html", "escaner.html"]:
            response = self.client.get(f"/{pagina}")
            self.assertEqual(response.status_code, 302)
            self.assertIn("/panel.html?seccion=", response["Location"])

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

    def test_tecnico_no_puede_ver_asignaciones(self):
        self.login("tecnico", "tec123")
        response = self.client.get(reverse("api:asignaciones"))
        self.assertEqual(response.status_code, 403)
        response = self.client.get(
            reverse("api:asignacion-detalle", kwargs={"pk": 1})
        )
        self.assertEqual(response.status_code, 403)
        response = self.client.get(reverse("api:equipos-disponibles"))
        self.assertEqual(response.status_code, 403)

    def test_tecnico_no_accede_a_catalogos(self):
        self.login("tecnico", "tec123")
        for nombre in ["api:areas", "api:empleados", "api:tecnicos"]:
            response = self.client.get(reverse(nombre))
            self.assertEqual(response.status_code, 403, nombre)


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

    def test_tecnico_solo_ve_sus_mantenimientos(self):
        self.login("tecnico", "tec123")
        response = self.client.get(reverse("api:mantenimientos"))
        self.assertEqual(response.status_code, 200)
        registrados_por = {item["registradoPor"] for item in response.data}
        self.assertEqual(registrados_por, {"tecnico"})

    def test_tecnico_no_puede_ver_mantenimiento_ajeno(self):
        ajeno = Mantenimiento.objects.exclude(
            registrado_por__username="tecnico"
        ).first()
        self.assertIsNotNone(ajeno)
        self.login("tecnico", "tec123")
        response = self.client.get(
            reverse("api:mantenimiento-detalle", kwargs={"pk": ajeno.pk})
        )
        self.assertEqual(response.status_code, 404)


class UsuariosApiTests(ApiBaseTests):
    def test_tecnico_no_puede_gestionar_usuarios(self):
        self.login("tecnico", "tec123")
        response = self.client.get(reverse("api:usuarios"))
        self.assertEqual(response.status_code, 403)
        response = self.client.post(
            reverse("api:usuarios"),
            {
                "username": "intruso",
                "password": "clave123",
                "rol": "Técnico",
                "first_name": "Intruso",
                "last_name": "Test",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 403)

    def test_admin_lista_y_crea_usuarios(self):
        self.login()
        response = self.client.get(reverse("api:usuarios"))
        self.assertEqual(response.status_code, 200)
        self.assertGreaterEqual(len(response.data), 4)

        response = self.client.post(
            reverse("api:usuarios"),
            {
                "username": "ntecnico",
                "password": "clave123",
                "rol": "Técnico",
                "first_name": "Nuevo",
                "last_name": "Técnico",
                "email": "nuevo.tecnico@ticontrol.local",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 201, response.content)
        self.assertEqual(response.data["username"], "ntecnico")
        self.assertEqual(response.data["rol"], Usuario.Rol.TECNICO)
        self.assertTrue(response.data["is_active"])
        self.assertNotIn("password", response.data)

        usuario = Usuario.objects.get(username="ntecnico")
        self.assertTrue(usuario.check_password("clave123"))

    def test_admin_edita_rol_activo_y_contrasena(self):
        self.login()
        usuario = Usuario.objects.get(username="psanchez")
        response = self.client.patch(
            reverse("api:usuario-detalle", kwargs={"username": "psanchez"}),
            {
                "rol": "Administrador",
                "is_active": False,
                "password": "nueva123",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 200, response.content)
        usuario.refresh_from_db()
        self.assertEqual(usuario.rol, Usuario.Rol.ADMIN)
        self.assertFalse(usuario.is_active)
        self.assertTrue(usuario.check_password("nueva123"))

    def test_admin_no_puede_desactivarse_a_si_mismo(self):
        self.login()
        response = self.client.patch(
            reverse("api:usuario-detalle", kwargs={"username": "admin"}),
            {"is_active": False},
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("is_active", response.data)

    def test_admin_no_puede_quitarse_su_propio_rol(self):
        self.login()
        response = self.client.patch(
            reverse("api:usuario-detalle", kwargs={"username": "admin"}),
            {"rol": "Técnico"},
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("rol", response.data)

    def test_username_no_se_puede_modificar(self):
        self.login()
        response = self.client.patch(
            reverse("api:usuario-detalle", kwargs={"username": "psanchez"}),
            {"username": "otro"},
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("username", response.data)

    def test_username_duplicado_devuelve_400(self):
        self.login()
        response = self.client.post(
            reverse("api:usuarios"),
            {
                "username": "tecnico",
                "password": "clave123",
                "rol": "Técnico",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("username", response.data)

    def test_no_puede_quedar_sin_administradores_activos(self):
        # Desactivar al resto de admins deja a "admin" como único activo.
        for username in ["tecnico", "psanchez", "rdiaz"]:
            Usuario.objects.filter(username=username).update(is_active=False)
        self.login()
        response = self.client.patch(
            reverse("api:usuario-detalle", kwargs={"username": "admin"}),
            {"is_active": False},
            format="json",
        )
        self.assertEqual(response.status_code, 400)


class CatalogosApiTests(ApiBaseTests):
    def test_admin_crea_area_y_empleado(self):
        self.login()
        response = self.client.post(
            reverse("api:areas"),
            {"nombre": "Logística"},
            format="json",
        )
        self.assertEqual(response.status_code, 201, response.content)
        area_id = response.data["id"]

        response = self.client.post(
            reverse("api:empleados"),
            {
                "nombres": "Pedro",
                "apellidos": "Núñez",
                "documento": "20000001",
                "cargo": "Almacenero",
                "areaId": area_id,
                "email": "pedro.nunez@ticontrol.local",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 201, response.content)
        self.assertEqual(response.data["areaNombre"], "Logística")

    def test_area_duplicada_devuelve_400(self):
        self.login()
        response = self.client.post(
            reverse("api:areas"),
            {"nombre": "Matemáticas"},
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("nombre", response.data)

    def test_documento_duplicado_devuelve_400(self):
        self.login()
        response = self.client.post(
            reverse("api:empleados"),
            {
                "nombres": "Juan",
                "apellidos": "Pérez",
                "documento": "10000001",
                "cargo": "Docente",
                "areaId": Area.objects.get(nombre="Matemáticas").pk,
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("documento", response.data)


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

    def test_tecnico_recibe_solo_sus_indicadores(self):
        self.login("tecnico", "tec123")
        response = self.client.get(reverse("api:estadisticas"))
        self.assertEqual(response.status_code, 200)
        self.assertNotIn("asignaciones", response.data)
        propios = Mantenimiento.objects.filter(
            registrado_por__username="tecnico"
        )
        self.assertEqual(
            response.data["mantenimientos"]["total"], propios.count()
        )


class DocumentacionApiTests(ApiBaseTests):
    def test_schema_y_swagger_disponibles(self):
        schema = self.client.get(reverse("api-schema"))
        self.assertEqual(schema.status_code, 200)
        self.assertIn(b"openapi", schema.content)
        docs = self.client.get(reverse("api-docs"))
        self.assertEqual(docs.status_code, 200)
        self.assertContains(docs, "swagger-ui")
