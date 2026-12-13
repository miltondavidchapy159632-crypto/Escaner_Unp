from datetime import date, timedelta

from django.core.cache import cache
from django.core.management import call_command
from django.db.models import Q
from django.test import TestCase, override_settings
from django.urls import reverse
from django.utils import timezone
from rest_framework.test import APIClient, APITestCase
from rest_framework_simplejwt.token_blacklist.models import OutstandingToken
from rest_framework_simplejwt.tokens import AccessToken, RefreshToken

from apps.asignaciones.models import Asignacion
from apps.inventario.models import Equipo, Facultad
from apps.mantenimiento.models import Mantenimiento, SolicitudMantenimiento
from apps.usuarios.models import IntentoLogin, Usuario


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

    def test_correo_tiene_prioridad_sobre_un_username_coincidente(self):
        Usuario.objects.create_user(
            username="admin@ticontrol.local",
            email="otra.cuenta@ticontrol.local",
            password="otra123",
        )
        response = self._post_login(self.client, "admin@ticontrol.local", "admin123")
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(response.data["user"]["username"], "admin")

    def test_login_por_correo_distingue_administradores(self):
        Usuario.objects.create_user(
            username="admin2",
            email="admin2@ticontrol.local",
            password="admin2pass",
            first_name="Segundo",
            last_name="Administrador",
            rol=Usuario.Rol.ADMIN,
        )
        casos = [
            ("admin@ticontrol.local", "admin123", "admin"),
            ("admin2@ticontrol.local", "admin2pass", "admin2"),
        ]
        for email, password, username in casos:
            with self.subTest(email=email):
                cliente = APIClient()
                response = self._post_login(cliente, email, password)
                self.assertEqual(response.status_code, 200, response.content)
                self.assertEqual(response.data["user"]["username"], username)
                self.assertEqual(response.data["user"]["email"], email)

    def _post_login(self, client, identificador, password):
        return client.post(
            reverse("api:auth-login"),
            {"username": identificador, "password": password},
            format="json",
        )

    def test_login_rechaza_credenciales_incorrectas(self):
        response = self._post_login(self.client, "admin", "incorrecta")
        self.assertEqual(response.status_code, 401)
        self.assertEqual(response.data["detail"], "Usuario o contraseña incorrectos.")

    def test_login_acepta_correo_sin_distinguir_mayusculas(self):
        response = self._post_login(
            self.client,
            "JUAN.PEREZ@TICONTROL.LOCAL",
            "sol123",
        )
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(response.data["user"]["username"], "jperez")

    def test_correo_duplicado_no_permite_elegir_una_cuenta(self):
        Usuario.objects.create_user(
            username="correo_duplicado",
            email="admin@ticontrol.local",
            password="otra123",
        )
        response = self._post_login(self.client, "admin@ticontrol.local", "admin123")
        self.assertEqual(response.status_code, 401)
        self.assertEqual(response.data["detail"], "Usuario o contraseña incorrectos.")

        response = self._post_login(self.client, "admin", "admin123")
        self.assertEqual(response.status_code, 200, response.content)

    def test_tres_fallos_bloquean_la_cuenta_tambien_por_usuario(self):
        cliente = APIClient(REMOTE_ADDR="192.0.2.10")
        for _ in range(3):
            response = self._post_login(cliente, "admin@ticontrol.local", "incorrecta")
            self.assertEqual(response.status_code, 401)

        otra_ip = APIClient(REMOTE_ADDR="192.0.2.11")
        response = self._post_login(otra_ip, "admin", "admin123")
        self.assertEqual(response.status_code, 429)
        self.assertIn("Intente de nuevo", response.data["detail"])
        self.assertGreater(int(response["Retry-After"]), 0)

        IntentoLogin.objects.update(bloqueado_hasta=timezone.now() - timedelta(seconds=1))
        response = self._post_login(otra_ip, "admin", "admin123")
        self.assertEqual(response.status_code, 200, response.content)
        self.assertFalse(
            IntentoLogin.objects.filter(tipo=IntentoLogin.Tipo.CUENTA).exists()
        )

    def test_tres_fallos_bloquean_la_ip_para_otras_cuentas(self):
        for indice in range(3):
            response = self._post_login(
                self.client,
                f"no-existe-{indice}",
                "incorrecta",
            )
            self.assertEqual(response.status_code, 401)

        response = self._post_login(self.client, "tecnico", "tec123")
        self.assertEqual(response.status_code, 429)

    @override_settings(RENDER_EXTERNAL_HOSTNAME="ticontrol.onrender.com")
    def test_render_limita_por_ip_del_cliente_y_no_por_proxy(self):
        cliente_a = APIClient(
            REMOTE_ADDR="10.0.0.1",
            HTTP_X_FORWARDED_FOR="198.51.100.10",
        )
        for indice in range(3):
            response = self._post_login(
                cliente_a,
                f"no-existe-render-{indice}",
                "incorrecta",
            )
            self.assertEqual(response.status_code, 401)

        cliente_b = APIClient(
            REMOTE_ADDR="10.0.0.1",
            HTTP_X_FORWARDED_FOR="198.51.100.11",
        )
        response = self._post_login(cliente_b, "tecnico", "tec123")
        self.assertEqual(response.status_code, 200, response.content)

    def test_acceso_correcto_reinicia_los_intentos_fallidos(self):
        for _ in range(2):
            response = self._post_login(self.client, "tecnico", "incorrecta")
            self.assertEqual(response.status_code, 401)
        response = self._post_login(self.client, "tecnico", "tec123")
        self.assertEqual(response.status_code, 200, response.content)

        cliente = APIClient(REMOTE_ADDR="127.0.0.1")
        for _ in range(2):
            response = self._post_login(cliente, "tecnico", "incorrecta")
            self.assertEqual(response.status_code, 401)
        response = self._post_login(cliente, "tecnico", "incorrecta")
        self.assertEqual(response.status_code, 401)
        response = self._post_login(cliente, "tecnico", "tec123")
        self.assertEqual(response.status_code, 429)

    def test_usuario_inexistente_e_inactivo_no_revelan_estado(self):
        Usuario.objects.create_user(
            username="inactivo",
            email="inactivo@ticontrol.local",
            password="inactivo123",
            is_active=False,
        )
        desconocido = self._post_login(self.client, "no-existe", "cualquiera")
        inactivo = self._post_login(self.client, "inactivo", "inactivo123")
        self.assertEqual(desconocido.status_code, 401)
        self.assertEqual(inactivo.status_code, 401)
        self.assertEqual(desconocido.data["detail"], inactivo.data["detail"])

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


class CambioPasswordApiTests(ApiBaseTests):
    def test_requiere_autenticacion(self):
        response = self.client.post(
            reverse("api:auth-password"),
            {
                "passwordActual": "admin123",
                "passwordNueva": "NuevaClaveSegura123!",
                "passwordConfirmacion": "NuevaClaveSegura123!",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 401)

    def test_rechaza_contrasena_actual_incorrecta(self):
        self.login()
        response = self.client.post(
            reverse("api:auth-password"),
            {
                "passwordActual": "incorrecta",
                "passwordNueva": "NuevaClaveSegura123!",
                "passwordConfirmacion": "NuevaClaveSegura123!",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("passwordActual", response.data)

    def test_valida_confirmacion_clave_anterior_y_seguridad(self):
        self.login()
        casos = [
            {
                "passwordActual": "admin123",
                "passwordNueva": "NuevaClaveSegura123!",
                "passwordConfirmacion": "OtraClaveSegura123!",
            },
            {
                "passwordActual": "admin123",
                "passwordNueva": "admin123",
                "passwordConfirmacion": "admin123",
            },
            {
                "passwordActual": "admin123",
                "passwordNueva": "12345678",
                "passwordConfirmacion": "12345678",
            },
        ]
        for datos in casos:
            with self.subTest(datos=datos["passwordNueva"]):
                response = self.client.post(
                    reverse("api:auth-password"),
                    datos,
                    format="json",
                )
                self.assertEqual(response.status_code, 400)

    def test_cambio_valido_mantiene_sesion_y_actualiza_credenciales(self):
        self.login()
        response = self.client.post(
            reverse("api:auth-password"),
            {
                "passwordActual": "admin123",
                "passwordNueva": "NuevaClaveSegura123!",
                "passwordConfirmacion": "NuevaClaveSegura123!",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(
            self.client.get(reverse("api:auth-me")).status_code,
            200,
        )

        anterior = self.client.post(
            reverse("api:auth-login"),
            {"username": "admin", "password": "admin123"},
            format="json",
        )
        self.assertEqual(anterior.status_code, 401)

        nueva = self.client.post(
            reverse("api:auth-login"),
            {"username": "admin", "password": "NuevaClaveSegura123!"},
            format="json",
        )
        self.assertEqual(nueva.status_code, 200, nueva.content)


class JwtApiTests(ApiBaseTests):
    def setUp(self):
        cache.clear()

    def obtener_tokens(self, identificador="admin", password="admin123"):
        response = self.client.post(
            reverse("api:auth-token"),
            {"username": identificador, "password": password},
            format="json",
        )
        self.assertEqual(response.status_code, 200, response.content)
        self.assertIn("access", response.data)
        self.assertIn("refresh", response.data)
        return response.data

    def test_token_acepta_usuario_o_correo(self):
        for identificador in ("admin", "admin@ticontrol.local"):
            with self.subTest(identificador=identificador):
                tokens = self.obtener_tokens(identificador)
                self.assertTrue(tokens["access"])
                self.assertTrue(tokens["refresh"])
        self.assertIsNotNone(Usuario.objects.get(username="admin").last_login)

    def test_me_funciona_con_bearer_sin_sesion(self):
        tokens = self.obtener_tokens()
        cliente = APIClient()
        cliente.credentials(
            HTTP_AUTHORIZATION=f"Bearer {tokens['access']}"
        )
        response = cliente.get(reverse("api:auth-me"))
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(response.data["user"]["username"], "admin")

    def test_token_invalido_y_expirado_devuelve_401(self):
        cliente = APIClient()
        cliente.credentials(HTTP_AUTHORIZATION="Bearer no-es-un-token")
        self.assertEqual(
            cliente.get(reverse("api:auth-me")).status_code,
            401,
        )

        usuario = Usuario.objects.get(username="admin")
        token = AccessToken.for_user(usuario)
        token.set_exp(
            from_time=timezone.now() - timedelta(hours=2),
            lifetime=timedelta(minutes=1),
        )
        cliente.credentials(HTTP_AUTHORIZATION=f"Bearer {token}")
        self.assertEqual(
            cliente.get(reverse("api:auth-me")).status_code,
            401,
        )

        refresh = RefreshToken.for_user(usuario)
        refresh.set_exp(
            from_time=timezone.now() - timedelta(days=8),
            lifetime=timedelta(days=7),
        )
        response = self.client.post(
            reverse("api:auth-token-refresh"),
            {"refresh": str(refresh)},
            format="json",
        )
        self.assertEqual(response.status_code, 401)

    def test_refresh_rota_y_blacklist(self):
        tokens = self.obtener_tokens()
        refresh_1 = tokens["refresh"]

        response = self.client.post(
            reverse("api:auth-token-refresh"),
            {"refresh": refresh_1},
            format="json",
        )
        self.assertEqual(response.status_code, 200, response.content)
        self.assertIn("access", response.data)
        refresh_2 = response.data["refresh"]
        self.assertNotEqual(refresh_1, refresh_2)

        response = self.client.post(
            reverse("api:auth-token-refresh"),
            {"refresh": refresh_1},
            format="json",
        )
        self.assertEqual(response.status_code, 401)

        response = self.client.post(
            reverse("api:auth-token-blacklist"),
            {"refresh": refresh_2},
            format="json",
        )
        self.assertEqual(response.status_code, 200, response.content)

        response = self.client.post(
            reverse("api:auth-token-refresh"),
            {"refresh": refresh_2},
            format="json",
        )
        self.assertEqual(response.status_code, 401)

    def test_token_tiene_throttling(self):
        for _ in range(10):
            self.obtener_tokens()

        response = self.client.post(
            reverse("api:auth-token"),
            {"username": "admin", "password": "admin123"},
            format="json",
        )
        self.assertEqual(response.status_code, 429)

    def test_tecnico_con_jwt_respeta_permisos(self):
        tokens = self.obtener_tokens("tecnico", "tec123")
        cliente = APIClient()
        cliente.credentials(
            HTTP_AUTHORIZATION=f"Bearer {tokens['access']}"
        )

        self.assertEqual(
            cliente.get(reverse("api:equipos")).status_code,
            200,
        )
        self.assertEqual(
            cliente.get(reverse("api:asignaciones")).status_code,
            403,
        )
        self.assertEqual(
            cliente.get(reverse("api:usuarios")).status_code,
            403,
        )
        response = cliente.get(reverse("api:auth-me"))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["user"]["username"], "tecnico")

    def test_credenciales_incorrectas_bloquean_temporalmente(self):
        for _ in range(3):
            response = self.client.post(
                reverse("api:auth-token"),
                {"username": "admin", "password": "incorrecta"},
                format="json",
            )
            self.assertEqual(response.status_code, 401)

        response = self.client.post(
            reverse("api:auth-token"),
            {"username": "admin", "password": "admin123"},
            format="json",
        )
        self.assertEqual(response.status_code, 429)
        self.assertIn("Retry-After", response)

    def test_cambio_password_invalida_tokens_anteriores(self):
        tokens = self.obtener_tokens()
        cliente = APIClient()
        cliente.credentials(
            HTTP_AUTHORIZATION=f"Bearer {tokens['access']}"
        )

        cambio = cliente.post(
            reverse("api:auth-password"),
            {
                "passwordActual": "admin123",
                "passwordNueva": "NuevaClaveSegura123!",
                "passwordConfirmacion": "NuevaClaveSegura123!",
            },
            format="json",
        )
        self.assertEqual(cambio.status_code, 200, cambio.content)
        self.assertEqual(
            cliente.get(reverse("api:auth-me")).status_code,
            401,
        )

        refresh_viejo = self.client.post(
            reverse("api:auth-token-refresh"),
            {"refresh": tokens["refresh"]},
            format="json",
        )
        self.assertEqual(refresh_viejo.status_code, 401)


class LimpiezaTokensApiTests(TestCase):
    def test_flushexpiredtokens_elimina_vencidos_y_conserva_vigentes(self):
        ahora = timezone.now()
        vencido = OutstandingToken.objects.create(
            jti="token-vencido-e2e",
            token="contenido-vencido",
            created_at=ahora - timedelta(days=8),
            expires_at=ahora - timedelta(days=1),
        )
        vigente = OutstandingToken.objects.create(
            jti="token-vigente-e2e",
            token="contenido-vigente",
            created_at=ahora,
            expires_at=ahora + timedelta(days=7),
        )

        call_command("flushexpiredtokens", verbosity=0)

        self.assertFalse(
            OutstandingToken.objects.filter(pk=vencido.pk).exists()
        )
        self.assertTrue(
            OutstandingToken.objects.filter(pk=vigente.pk).exists()
        )


class ListadosApiTests(ApiBaseTests):
    def setUp(self):
        self.login()

    def test_listado_sin_parametros_conserva_array(self):
        response = self.client.get(reverse("api:equipos"))
        self.assertEqual(response.status_code, 200)
        self.assertIsInstance(response.data, list)
        self.assertEqual(len(response.data), 140)

    def test_paginacion_opt_in(self):
        response = self.client.get(
            reverse("api:equipos"),
            {"pageSize": 50},
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            set(response.data),
            {"count", "next", "previous", "results"},
        )
        self.assertEqual(response.data["count"], 140)
        self.assertEqual(len(response.data["results"]), 50)
        self.assertIsNotNone(response.data["next"])

        ultima = self.client.get(
            reverse("api:equipos"),
            {"page": 3, "pageSize": 50},
        )
        self.assertEqual(ultima.status_code, 200)
        self.assertEqual(len(ultima.data["results"]), 40)
        self.assertIsNone(ultima.data["next"])

    def test_filtros_equipos_y_validacion(self):
        estado = self.client.get(
            reverse("api:equipos"),
            {"estado": "EN_REPARACION", "pageSize": 100},
        )
        self.assertEqual(estado.status_code, 200)
        self.assertTrue(estado.data["results"])
        for equipo in estado.data["results"]:
            self.assertEqual(equipo["estadoCodigo"], "EN_REPARACION")

        tipo = self.client.get(
            reverse("api:equipos"),
            {"tipo": "LAPTOP", "pageSize": 100},
        )
        self.assertEqual(tipo.status_code, 200)
        self.assertTrue(tipo.data["results"])
        for equipo in tipo.data["results"]:
            self.assertEqual(equipo["tipoCodigo"], "LAPTOP")

        busqueda = self.client.get(
            reverse("api:equipos"),
            {"search": "lenovo", "pageSize": 100},
        )
        self.assertEqual(busqueda.status_code, 200)
        self.assertTrue(busqueda.data["results"])
        for equipo in busqueda.data["results"]:
            texto = " ".join(
                str(equipo.get(campo, ""))
                for campo in (
                    "codigo",
                    "marca",
                    "modelo",
                    "serie",
                    "ubicacion",
                    "observaciones",
                )
            ).lower()
            self.assertIn("lenovo", texto)

        invalido = self.client.get(
            reverse("api:equipos"),
            {"estado": "NO_EXISTE"},
        )
        self.assertEqual(invalido.status_code, 400)
        self.assertIn("estado", invalido.data)

    def test_filtros_mantenimientos_y_solicitudes(self):
        revision = self.client.get(
            reverse("api:mantenimientos"),
            {"tipo": "REVISION"},
        )
        self.assertEqual(revision.status_code, 200)
        self.assertTrue(revision.data)
        for item in revision.data:
            self.assertEqual(item["tipoCodigo"], "REVISION")

        tecnico = self.client.get(
            reverse("api:mantenimientos"),
            {"tecnico": "psanchez"},
        )
        self.assertEqual(tecnico.status_code, 200)
        self.assertTrue(tecnico.data)
        for item in tecnico.data:
            self.assertEqual(item["tecnico"], "psanchez")

        self.login("jperez", "sol123")
        solicitudes = self.client.get(
            reverse("api:solicitudes"),
            {"estado": "PENDIENTE"},
        )
        self.assertEqual(solicitudes.status_code, 200)
        self.assertTrue(solicitudes.data)
        for item in solicitudes.data:
            self.assertEqual(item["estadoCodigo"], "PENDIENTE")

    def test_filtro_rol_usuarios(self):
        response = self.client.get(
            reverse("api:usuarios"),
            {"rol": "TECNICO"},
        )
        self.assertEqual(response.status_code, 200)
        self.assertTrue(response.data)
        for usuario in response.data:
            self.assertEqual(usuario["rolLabel"], "Técnico")

    def test_paginacion_tecnico_no_revela_intervenciones_ajenas(self):
        self.login("tecnico", "tec123")
        response = self.client.get(
            reverse("api:mantenimientos"),
            {"pageSize": 100},
        )
        self.assertEqual(response.status_code, 200)
        for item in response.data["results"]:
            self.assertTrue(
                item["tecnico"] == "tecnico"
                or item["registradoPor"] == "tecnico"
            )

    def test_mis_equipos_paginado_sin_asignaciones(self):
        response = self.client.get(
            reverse("api:mis-equipos"),
            {"page": 1},
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["count"], 0)
        self.assertEqual(response.data["results"], [])


class EquiposApiTests(ApiBaseTests):
    def test_listado_incluye_contrato_para_el_frontend(self):
        self.login()
        response = self.client.get(reverse("api:equipos"))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(response.data), 140)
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
                "facultadId": Facultad.objects.get(
                    nombre="Ingeniería Industrial"
                ).pk,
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
        self.assertEqual(
            response.data["detail"],
            "El equipo no existe o no está disponible para tu cuenta.",
        )

    def test_escanner_devuelve_ficha_completa(self):
        self.login()
        response = self.client.get(
            reverse("api:escaner", kwargs={"codigo": "TI-LAP-001"})
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["equipo"]["codigo"], "TI-LAP-001")
        self.assertIsNotNone(response.data["asignacionActiva"])
        self.assertGreaterEqual(len(response.data["historial"]), 1)

    def test_escanner_filtra_historial_segun_rol(self):
        equipo = Equipo.objects.get(codigo_identificacion="TI-LAP-001")
        tecnico = Usuario.objects.get(username="tecnico")
        otro_tecnico = Usuario.objects.get(username="psanchez")
        admin = Usuario.objects.get(username="admin")
        propio = equipo.mantenimientos.get(tecnico=tecnico)
        ajeno = Mantenimiento.objects.create(
            equipo=equipo,
            tecnico=otro_tecnico,
            registrado_por=admin,
            fecha=timezone.localdate(),
            tipo=Mantenimiento.Tipo.REVISION,
            descripcion="Intervención registrada por administración.",
            resultado=Equipo.Estado.OPERATIVO,
            estado_anterior=Equipo.Estado.OPERATIVO,
            estado_nuevo=Equipo.Estado.OPERATIVO,
        )
        registrado = Mantenimiento.objects.create(
            equipo=equipo,
            tecnico=otro_tecnico,
            registrado_por=tecnico,
            fecha=timezone.localdate(),
            tipo=Mantenimiento.Tipo.LIMPIEZA,
            descripcion="Intervención registrada por el técnico.",
            resultado=Equipo.Estado.OPERATIVO,
            estado_anterior=Equipo.Estado.OPERATIVO,
            estado_nuevo=Equipo.Estado.OPERATIVO,
        )
        endpoint = reverse("api:escaner", kwargs={"codigo": equipo.codigo_identificacion})

        self.login()
        response = self.client.get(endpoint)
        self.assertEqual(
            {item["id"] for item in response.data["historial"]},
            {propio.pk, ajeno.pk, registrado.pk},
        )

        self.login("tecnico", "tec123")
        response = self.client.get(endpoint)
        self.assertEqual(
            {item["id"] for item in response.data["historial"]},
            {propio.pk, registrado.pk},
        )

        self.login("psanchez", "tec123")
        response = self.client.get(endpoint)
        self.assertEqual(
            {item["id"] for item in response.data["historial"]},
            {ajeno.pk, registrado.pk},
        )

        self.login("jperez", "sol123")
        response = self.client.get(endpoint)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["historial"], [])


class AsignacionesApiTests(ApiBaseTests):
    def test_crear_y_devolver_asignacion(self):
        self.login()
        hoy = timezone.localdate()
        responsable = Usuario.objects.get(username="alopez")
        response = self.client.post(
            reverse("api:asignaciones"),
            {
                "equipoCodigo": "TI-MON-004",
                "responsableId": responsable.pk,
                "fechaEntrega": str(hoy - timedelta(days=5)),
                "fechaPrevista": str(hoy + timedelta(days=30)),
                "obsEntrega": "Entrega de prueba",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 201, response.content)
        asignacion_id = response.data["id"]
        self.assertTrue(response.data["activa"])
        self.assertEqual(response.data["responsableId"], responsable.pk)
        self.assertEqual(response.data["responsableNombre"], "Ana López")
        self.assertEqual(response.data["responsableUsername"], "alopez")
        self.assertEqual(
            Asignacion.objects.get(pk=asignacion_id).responsable_nombre,
            "Ana López",
        )

        response = self.client.post(
            reverse("api:asignaciones"),
            {
                "equipoCodigo": "TI-MON-004",
                "responsableId": responsable.pk,
                "fechaEntrega": str(hoy),
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("equipoCodigo", response.data)

        responsable.first_name = "Ana María"
        responsable.last_name = "López Ruiz"
        responsable.save(update_fields=["first_name", "last_name"])
        detalle = self.client.get(
            reverse("api:asignacion-detalle", kwargs={"pk": asignacion_id})
        )
        self.assertEqual(detalle.status_code, 200, detalle.content)
        self.assertEqual(detalle.data["responsableNombre"], "Ana López")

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

    def test_alta_rechaza_responsable_inactivo(self):
        self.login()
        facultad = Facultad.objects.get(nombre="Ingeniería Industrial")
        inactivo = Usuario.objects.create_user(
            username="sol_inactivo",
            password="clave123",
            rol=Usuario.Rol.SOLICITANTE,
            first_name="Solicitante",
            last_name="Inactivo",
            email="sol.inactivo@ticontrol.local",
            facultad=facultad,
            is_active=False,
        )
        total = Asignacion.objects.count()
        response = self.client.post(
            reverse("api:asignaciones"),
            {
                "equipoCodigo": "TI-MON-004",
                "responsableId": inactivo.pk,
                "fechaEntrega": str(timezone.localdate()),
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400, response.content)
        self.assertIn("responsableId", response.data)
        self.assertEqual(Asignacion.objects.count(), total)

    def test_alta_rechaza_responsable_con_rol_incorrecto(self):
        self.login()
        response = self.client.post(
            reverse("api:asignaciones"),
            {
                "equipoCodigo": "TI-MON-004",
                "responsableId": Usuario.objects.get(username="rdiaz").pk,
                "fechaEntrega": str(timezone.localdate()),
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400, response.content)
        self.assertIn("responsableId", response.data)

    def test_tecnico_no_puede_asignar(self):
        self.login("tecnico", "tec123")
        response = self.client.post(
            reverse("api:asignaciones"),
            {
                "equipoCodigo": "TI-MON-004",
                "responsableId": Usuario.objects.get(username="jperez").pk,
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

    def test_catalogos_eliminados_no_estan_disponibles(self):
        self.login("tecnico", "tec123")
        response = self.client.get(reverse("api:tecnicos"))
        self.assertEqual(response.status_code, 403)
        for endpoint in ["/api/areas/", "/api/empleados/"]:
            with self.subTest(endpoint=endpoint):
                self.assertEqual(self.client.get(endpoint).status_code, 404)

    def test_mis_equipos_filtra_por_responsable_y_excluye_historico(self):
        solicitante = Usuario.objects.get(username="jperez")
        historica = Asignacion.objects.create(
            equipo=Equipo.objects.get(codigo_identificacion="TI-PC-003"),
            responsable=None,
            responsable_nombre="Docente Histórico",
            fecha_entrega=date(2024, 1, 10),
            registrado_por=Usuario.objects.get(username="admin"),
        )

        self.login("jperez", "sol123")
        propios = self.client.get(reverse("api:mis-equipos"))
        self.assertEqual(propios.status_code, 200, propios.content)
        self.assertEqual(
            [item["equipoCodigo"] for item in propios.data],
            ["TI-LAP-001"],
        )
        self.assertEqual(
            {item["responsableId"] for item in propios.data},
            {solicitante.pk},
        )

        self.login()
        listado = self.client.get(reverse("api:asignaciones"))
        self.assertEqual(listado.status_code, 200, listado.content)
        snapshot = next(item for item in listado.data if item["id"] == historica.pk)
        self.assertIsNone(snapshot["responsableId"])
        self.assertIsNone(snapshot["responsableUsername"])
        self.assertEqual(snapshot["responsableNombre"], "Docente Histórico")
        self.assertEqual(
            snapshot["responsableDetalle"],
            "Docente Histórico · Sin cuenta",
        )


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
                "tecnico": "rdiaz",
                "fecha": str(timezone.localdate()),
                "tipo": "Limpieza",
                "descripcion": "Limpieza interna",
                "resultado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 201, response.content)
        self.assertEqual(response.data["tecnico"], "rdiaz")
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
        Equipo.objects.filter(codigo_identificacion="TI-IMP-005").update(
            estado=Equipo.Estado.DADO_DE_BAJA
        )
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
        for item in response.data:
            self.assertTrue(
                item["tecnico"] == "tecnico"
                or item["registradoPor"] == "tecnico"
            )

    def test_tecnico_ve_mantenimiento_asignado_por_admin(self):
        self.login()
        creado = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-PC-008",
                "tecnico": "tecnico",
                "fecha": str(timezone.localdate()),
                "tipo": "Revisión",
                "descripcion": "Asignado por administrador",
                "resultado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(creado.status_code, 201, creado.content)
        mant_id = creado.data["id"]

        self.login("tecnico", "tec123")
        lista = self.client.get(reverse("api:mantenimientos"))
        self.assertEqual(lista.status_code, 200)
        self.assertIn(mant_id, [item["id"] for item in lista.data])

        detalle = self.client.get(
            reverse("api:mantenimiento-detalle", kwargs={"pk": mant_id})
        )
        self.assertEqual(detalle.status_code, 200)
        self.assertEqual(detalle.data["registradoPor"], "admin")

    def test_tecnico_no_puede_dar_de_baja_en_mantenimiento(self):
        self.login("tecnico", "tec123")
        resp_tec = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-MON-004",
                "tecnico": "tecnico",
                "fecha": str(timezone.localdate()),
                "tipo": "Revisión",
                "descripcion": "Intento de baja por técnico",
                "resultado": "Dado de baja",
            },
            format="json",
        )
        self.assertEqual(resp_tec.status_code, 400)
        self.assertIn("resultado", resp_tec.data)
        equipo = Equipo.objects.get(codigo_identificacion="TI-MON-004")
        self.assertEqual(equipo.estado, Equipo.Estado.OPERATIVO)

        self.login()
        resp_adm = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-MON-004",
                "tecnico": "tecnico",
                "fecha": str(timezone.localdate()),
                "tipo": "Revisión",
                "descripcion": "Baja confirmada por administrador",
                "resultado": "Dado de baja",
            },
            format="json",
        )
        self.assertEqual(resp_adm.status_code, 201, resp_adm.content)
        equipo.refresh_from_db()
        self.assertEqual(equipo.estado, Equipo.Estado.DADO_DE_BAJA)

    def test_tecnico_no_puede_ver_mantenimiento_ajeno(self):
        ajeno = (
            Mantenimiento.objects.exclude(registrado_por__username="tecnico")
            .exclude(tecnico__username="tecnico")
            .first()
        )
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
                "facultadesIds": [
                    Facultad.objects.get(nombre="Ingeniería Industrial").pk
                ],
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

    def test_usuario_requiere_correo_registrado(self):
        self.login()
        response = self.client.post(
            reverse("api:usuarios"),
            {
                "username": "admin_sin_correo",
                "password": "clave123",
                "rol": "Administrador",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("email", response.data)

        response = self.client.patch(
            reverse("api:usuario-detalle", kwargs={"username": "tecnico"}),
            {"email": ""},
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("email", response.data)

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

    def test_correo_duplicado_devuelve_400_al_crear_y_editar(self):
        self.login()
        response = self.client.post(
            reverse("api:usuarios"),
            {
                "username": "correo_repetido",
                "password": "clave123",
                "rol": "Técnico",
                "email": "ADMIN@TICONTROL.LOCAL",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("email", response.data)

        response = self.client.patch(
            reverse("api:usuario-detalle", kwargs={"username": "tecnico"}),
            {"email": "admin@ticontrol.local"},
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("email", response.data)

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


class EstadisticasApiTests(ApiBaseTests):
    def test_estadisticas_iniciales(self):
        self.login()
        response = self.client.get(reverse("api:estadisticas"))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["equipos"]["total"], 140)
        self.assertEqual(response.data["asignaciones"]["activas"], 3)
        self.assertEqual(response.data["asignaciones"]["devueltas"], 2)
        operativos = Equipo.objects.filter(estado=Equipo.Estado.OPERATIVO).count()
        self.assertEqual(
            response.data["asignaciones"]["disponibles"], operativos - 3
        )
        self.assertEqual(response.data["mantenimientos"]["total"], 6)

    def test_administrador_recibe_resumen_completo(self):
        self.login()
        response = self.client.get(reverse("api:estadisticas"))
        self.assertEqual(response.status_code, 200)
        data = response.data

        self.assertEqual(data["alcance"], "administrador")
        operativos = Equipo.objects.filter(estado=Equipo.Estado.OPERATIVO).count()
        self.assertEqual(
            data["equipos"]["porcentajeOperativo"],
            round(operativos / Equipo.objects.count() * 100),
        )
        self.assertEqual(
            sum(fila["total"] for fila in data["equipos"]["porTipo"]),
            data["equipos"]["total"],
        )
        self.assertIn("porMes", data["mantenimientos"])
        self.assertIn("recientes", data["mantenimientos"])
        self.assertLessEqual(len(data["mantenimientos"]["recientes"]), 5)
        self.assertIn("vencidas", data["asignaciones"])
        self.assertIn("porVencer", data["asignaciones"])
        self.assertIn("tasaDevolucion", data["asignaciones"])
        self.assertEqual(data["usuarios"]["tecnicos"], 3)
        self.assertEqual(data["usuarios"]["administradores"], 1)
        self.assertTrue(data["responsables"])
        self.assertTrue(data["tecnicos"])
        self.assertTrue(data["actividad"])
        self.assertIn("responsables", data)
        self.assertIn("usuarios", data)

    def test_administrador_detecta_asignaciones_vencidas(self):
        self.login()
        hoy = timezone.localdate()
        Asignacion.objects.filter(fecha_devolucion__isnull=True).update(
            fecha_devolucion_prevista=hoy - timedelta(days=3)
        )
        response = self.client.get(reverse("api:estadisticas"))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["asignaciones"]["vencidas"], 3)
        self.assertEqual(response.data["asignaciones"]["porVencer"], 0)

        listado = self.client.get(reverse("api:asignaciones"))
        self.assertEqual(listado.status_code, 200)
        self.assertEqual(sum(fila["vencida"] for fila in listado.data), 3)
        for fila in listado.data:
            self.assertEqual(fila["vencida"], fila["activa"])

    def test_tecnico_recibe_solo_sus_indicadores(self):
        self.login("tecnico", "tec123")
        response = self.client.get(reverse("api:estadisticas"))
        self.assertEqual(response.status_code, 200)
        self.assertNotIn("asignaciones", response.data)
        self.assertNotIn("usuarios", response.data)
        self.assertNotIn("responsables", response.data)
        self.assertEqual(response.data["alcance"], "tecnico")
        propios = Mantenimiento.objects.filter(
            Q(tecnico__username="tecnico")
            | Q(registrado_por__username="tecnico")
        )
        self.assertEqual(
            response.data["mantenimientos"]["total"], propios.count()
        )
        self.assertIn("porMes", response.data["mantenimientos"])
        self.assertIn("recientes", response.data["mantenimientos"])
        self.assertIn("actividad", response.data)


class DocumentacionApiTests(ApiBaseTests):
    def test_schema_y_swagger_disponibles(self):
        schema = self.client.get(reverse("api-schema"))
        self.assertEqual(schema.status_code, 200)
        self.assertIn(b"openapi", schema.content)
        docs = self.client.get(reverse("api-docs"))
        self.assertEqual(docs.status_code, 200)
        self.assertContains(docs, "swagger-ui")


class PerfilApiTests(ApiBaseTests):
    def test_requiere_autenticacion(self):
        self.assertEqual(
            self.client.get(reverse("api:perfil")).status_code,
            401,
        )
        self.assertEqual(
            self.client.patch(
                reverse("api:perfil"),
                {"first_name": "Sin sesión"},
                format="json",
            ).status_code,
            401,
        )

    def test_contenido_se_adapta_al_rol(self):
        casos = [
            (
                "admin",
                "admin123",
                {
                    "asignaciones_registradas",
                    "mantenimientos_registrados",
                    "acciones_registradas",
                },
            ),
            (
                "tecnico",
                "tec123",
                {
                    "intervenciones",
                    "solicitudes_asignadas",
                    "equipos_atendidos",
                    "intervenciones_mes",
                },
            ),
            (
                "jperez",
                "sol123",
                {
                    "equipos_activos",
                    "solicitudes_pendientes",
                    "solicitudes_proceso",
                    "solicitudes_resueltas",
                },
            ),
        ]
        for username, password, claves in casos:
            with self.subTest(username=username):
                self.login(username, password)
                response = self.client.get(reverse("api:perfil"))
                self.assertEqual(response.status_code, 200, response.content)
                self.assertEqual(response.data["usuario"]["username"], username)
                self.assertEqual(
                    {tarjeta["clave"] for tarjeta in response.data["tarjetas"]},
                    claves,
                )

        self.login()
        response = self.client.get(reverse("api:perfil"))
        acciones = next(
            tarjeta
            for tarjeta in response.data["tarjetas"]
            if tarjeta["clave"] == "acciones_registradas"
        )
        self.assertEqual(acciones["etiqueta"], "Acciones de equipos")

    def test_dos_solicitantes_no_ven_datos_del_otro(self):
        otro = Usuario.objects.create_user(
            username="otro_solicitante",
            password="sol123",
            rol=Usuario.Rol.SOLICITANTE,
            first_name="Carlos",
            last_name="Ruiz",
            email="carlos.ruiz@ticontrol.local",
            facultad=Facultad.objects.get(nombre="Ciencias"),
        )
        equipo = Equipo.objects.get(codigo_identificacion="TI-PC-003")
        Asignacion.objects.create(
            equipo=equipo,
            responsable=otro,
            fecha_entrega=timezone.localdate(),
            registrado_por=Usuario.objects.get(username="admin"),
        )
        solicitud_ajena = SolicitudMantenimiento.objects.create(
            equipo=equipo,
            solicitante=otro,
            descripcion="El proyector no enciende.",
            prioridad=SolicitudMantenimiento.Prioridad.ALTA,
            estado=SolicitudMantenimiento.Estado.PENDIENTE,
        )

        self.login("otro_solicitante", "sol123")
        response = self.client.get(reverse("api:perfil"))
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(
            [equipo["equipoCodigo"] for equipo in response.data["equipos"]],
            ["TI-PC-003"],
        )
        self.assertEqual(
            [solicitud["id"] for solicitud in response.data["solicitudes"]],
            [solicitud_ajena.pk],
        )

        self.login("jperez", "sol123")
        response = self.client.get(reverse("api:perfil"))
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(
            [equipo["equipoCodigo"] for equipo in response.data["equipos"]],
            ["TI-LAP-001"],
        )
        self.assertNotIn(
            solicitud_ajena.pk,
            [solicitud["id"] for solicitud in response.data["solicitudes"]],
        )
        self.assertTrue(
            all(
                solicitud["solicitante"] == "jperez"
                for solicitud in response.data["solicitudes"]
            )
        )

    def test_ignora_parametros_para_consultar_a_otro_usuario(self):
        self.login("jperez", "sol123")
        response = self.client.get(
            reverse("api:perfil"),
            {"username": "admin", "user": "admin"},
        )
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(response.data["usuario"]["username"], "jperez")
        self.assertEqual(response.data["usuario"]["email"], "juan.perez@ticontrol.local")
        self.assertNotIn("empleado", response.data["usuario"])

    def test_usuario_edita_sus_datos_personales(self):
        self.login("jperez", "sol123")
        response = self.client.patch(
            reverse("api:perfil"),
            {
                "first_name": "Juan Alberto",
                "last_name": "Pérez Soto",
                "email": "juan.alberto@ticontrol.local",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(response.data["usuario"]["nombre"], "Juan Alberto Pérez Soto")
        self.assertEqual(
            response.data["usuario"]["email"],
            "juan.alberto@ticontrol.local",
        )
        usuario = Usuario.objects.get(username="jperez")
        self.assertEqual(usuario.first_name, "Juan Alberto")
        self.assertEqual(usuario.last_name, "Pérez Soto")
        self.assertEqual(usuario.email, "juan.alberto@ticontrol.local")
        self.assertEqual(usuario.rol, Usuario.Rol.SOLICITANTE)

    def test_rechaza_campos_protegidos_sin_guardar_cambios(self):
        self.login()
        response = self.client.patch(
            reverse("api:perfil"),
            {
                "first_name": "No debe guardarse",
                "username": "otro_admin",
                "rol": Usuario.Rol.TECNICO,
                "is_active": False,
                "is_superuser": False,
                "facultadId": 1,
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        for campo in [
            "username",
            "rol",
            "is_active",
            "is_superuser",
            "facultadId",
        ]:
            self.assertIn(campo, response.data)

        usuario = Usuario.objects.get(username="admin")
        self.assertEqual(usuario.first_name, "Administrador")
        self.assertEqual(usuario.rol, Usuario.Rol.ADMIN)
        self.assertTrue(usuario.is_active)
        self.assertTrue(usuario.is_superuser)

    def test_rechaza_correo_invalido(self):
        self.login()
        response = self.client.patch(
            reverse("api:perfil"),
            {"email": "correo-invalido"},
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("email", response.data)
        self.assertEqual(
            Usuario.objects.get(username="admin").email,
            "admin@ticontrol.local",
        )

    def test_rechaza_correo_de_otro_usuario(self):
        self.login("jperez", "sol123")
        response = self.client.patch(
            reverse("api:perfil"),
            {"email": "admin@ticontrol.local"},
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("email", response.data)
        self.assertEqual(
            Usuario.objects.get(username="jperez").email,
            "juan.perez@ticontrol.local",
        )

    def test_edicion_exige_csrf(self):
        client = APIClient(enforce_csrf_checks=True)
        client.get(reverse("api:auth-csrf"))
        token = client.cookies["csrftoken"].value
        login = client.post(
            reverse("api:auth-login"),
            {"username": "admin", "password": "admin123"},
            format="json",
            HTTP_X_CSRFTOKEN=token,
        )
        self.assertEqual(login.status_code, 200)
        token = client.cookies["csrftoken"].value

        sin_token = client.patch(
            reverse("api:perfil"),
            {"first_name": "Sin CSRF"},
            format="json",
        )
        self.assertEqual(sin_token.status_code, 403)

        con_token = client.patch(
            reverse("api:perfil"),
            {"first_name": "Administrador"},
            format="json",
            HTTP_X_CSRFTOKEN=token,
        )
        self.assertEqual(con_token.status_code, 200, con_token.content)


class SolicitanteYSolicitudesApiTests(ApiBaseTests):
    def _crear_solicitante_por_facultad(
        self,
        username="sol_facultad",
        facultad_nombre="Ciencias",
    ):
        return Usuario.objects.create_user(
            username=username,
            password="clave123",
            rol=Usuario.Rol.SOLICITANTE,
            first_name="Solicitante",
            last_name="Facultad",
            email=f"{username}@ticontrol.local",
            facultad=Facultad.objects.get(nombre=facultad_nombre),
        )

    def test_admin_crea_solicitante_con_facultad_directa(self):
        self.login()
        facultad = Facultad.objects.get(nombre="Ciencias")
        sin_facultad = self.client.post(
            reverse("api:usuarios"),
            {
                "username": "sol_facultad",
                "password": "clave123",
                "rol": "Solicitante",
                "first_name": "Sin",
                "last_name": "Facultad",
                "email": "sol.facultad@ticontrol.local",
            },
            format="json",
        )
        self.assertEqual(sin_facultad.status_code, 400)
        self.assertIn("facultadId", sin_facultad.data)

        creado = self.client.post(
            reverse("api:usuarios"),
            {
                "username": "sol_facultad",
                "password": "clave123",
                "rol": "Solicitante",
                "first_name": "Sin",
                "last_name": "Facultad",
                "email": "sol.facultad@ticontrol.local",
                "facultadId": facultad.pk,
            },
            format="json",
        )
        self.assertEqual(creado.status_code, 201, creado.content)
        self.assertNotIn("empleadoId", creado.data)
        self.assertEqual(creado.data["facultadId"], facultad.pk)
        self.assertEqual(creado.data["facultadNombre"], facultad.nombre)

        self.login("sol_facultad", "clave123")
        sesion = self.client.get(reverse("api:auth-me"))
        self.assertEqual(sesion.data["user"]["facultadId"], facultad.pk)
        perfil = self.client.get(reverse("api:perfil"))
        self.assertEqual(perfil.data["usuario"]["facultadNombre"], facultad.nombre)
        inventario = self.client.get(reverse("api:equipos"))
        self.assertTrue(inventario.data)
        self.assertEqual(
            {equipo["facultadId"] for equipo in inventario.data}, {facultad.pk}
        )
        self.assertEqual(self.client.get(reverse("api:mis-equipos")).data, [])

    def test_solicitante_permisos_minimo_privilegio(self):
        self.login("jperez", "sol123")
        for nombre in [
            "api:asignaciones",
            "api:mantenimientos",
            "api:usuarios",
            "api:tecnicos",
        ]:
            resp = self.client.get(reverse(nombre))
            self.assertEqual(resp.status_code, 403, f"Falló 403 en {nombre}")

        inventario = self.client.get(reverse("api:equipos"))
        self.assertEqual(inventario.status_code, 200)
        self.assertTrue(inventario.data)
        self.assertEqual(
            {equipo["facultadId"] for equipo in inventario.data},
            {Facultad.objects.get(nombre="Ciencias").pk},
        )
        self.assertEqual(
            self.client.post(reverse("api:equipos"), {}, format="json").status_code,
            403,
        )

        ajeno = self.client.get(
            reverse("api:escaner", kwargs={"codigo": "TI-MON-004"})
        )
        self.assertEqual(ajeno.status_code, 404)

        propio = self.client.get(
            reverse("api:escaner", kwargs={"codigo": "TI-LAP-001"})
        )
        self.assertEqual(propio.status_code, 200)

        mis_equipos = self.client.get(reverse("api:mis-equipos"))
        self.assertEqual(mis_equipos.status_code, 200)
        self.assertEqual(
            [item["equipoCodigo"] for item in mis_equipos.data],
            ["TI-LAP-001"],
        )

    def test_solicitante_crea_y_cancela_solicitud_sobre_equipo_de_su_facultad(self):
        self.login("jperez", "sol123")
        ajeno = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-MON-004",
                "descripcion": "No es mi equipo",
                "prioridad": "Alta",
            },
            format="json",
        )
        self.assertEqual(ajeno.status_code, 400)

        creada = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-PC-003",
                "descripcion": "Falla en puerto USB",
                "prioridad": "Alta",
            },
            format="json",
        )
        self.assertEqual(creada.status_code, 201, creada.content)
        self.assertEqual(creada.data["estadoCodigo"], "PENDIENTE")
        sol_id = creada.data["id"]

        cancelada = self.client.patch(
            reverse("api:solicitud-detalle", kwargs={"pk": sol_id}),
            {"estado": "Cancelada"},
            format="json",
        )
        self.assertEqual(cancelada.status_code, 200, cancelada.content)
        self.assertEqual(cancelada.data["estadoCodigo"], "CANCELADA")

    def test_solicitante_por_facultad_crea_solicitud_sin_asignacion_personal(self):
        solicitante = self._crear_solicitante_por_facultad()
        self.login(solicitante.username, "clave123")
        creada = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-PC-003",
                "descripcion": "Falla en equipo sin asignación personal",
                "prioridad": "Alta",
                "estado": "En proceso",
                "tecnicoAsignado": "psanchez",
            },
            format="json",
        )
        self.assertEqual(creada.status_code, 201, creada.content)
        self.assertEqual(creada.data["estadoCodigo"], "PENDIENTE")
        self.assertIsNone(creada.data["tecnicoAsignado"])
        solicitud = SolicitudMantenimiento.objects.get(pk=creada.data["id"])
        self.assertEqual(solicitud.solicitante, solicitante)
        self.assertEqual(self.client.get(reverse("api:mis-equipos")).data, [])

    def test_solicitante_no_reporta_equipo_de_otra_facultad(self):
        solicitante = self._crear_solicitante_por_facultad()
        self.login(solicitante.username, "clave123")
        total = SolicitudMantenimiento.objects.count()
        response = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-MON-004",
                "descripcion": "Equipo de otra facultad",
                "prioridad": "Media",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertEqual(SolicitudMantenimiento.objects.count(), total)

    def test_solicitante_sin_facultad_no_puede_reportar(self):
        solicitante = Usuario.objects.create_user(
            username="sol_legacy",
            password="clave123",
            rol=Usuario.Rol.SOLICITANTE,
            first_name="Solicitante",
            last_name="Legado",
            email="sol.legacy@ticontrol.local",
        )
        self.login(solicitante.username, "clave123")
        response = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-LAP-001",
                "descripcion": "Cuenta sin facultad",
                "prioridad": "Media",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("equipoCodigo", response.data)
        self.assertIn("facultad", str(response.data).lower())

    def test_solicitante_no_reporta_equipo_dado_de_baja(self):
        solicitante = self._crear_solicitante_por_facultad(
            facultad_nombre="Ingeniería Industrial"
        )
        Equipo.objects.filter(codigo_identificacion="TI-IMP-005").update(
            estado=Equipo.Estado.DADO_DE_BAJA
        )
        self.login(solicitante.username, "clave123")
        response = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-IMP-005",
                "descripcion": "Equipo dado de baja",
                "prioridad": "Media",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("dado de baja", str(response.data).lower())

    def test_solicitante_puede_reportar_equipo_en_reparacion(self):
        solicitante = self._crear_solicitante_por_facultad(
            facultad_nombre="Ingeniería Industrial"
        )
        self.login(solicitante.username, "clave123")
        response = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-LAP-002",
                "descripcion": "Seguimiento a equipo en reparación",
                "prioridad": "Media",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 201, response.content)

    def test_solicitud_pendiente_llega_solo_al_tecnico_de_la_facultad(self):
        solicitante = self._crear_solicitante_por_facultad()
        self.login(solicitante.username, "clave123")
        creada = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-PC-003",
                "descripcion": "Solicitud para Ciencias",
                "prioridad": "Media",
            },
            format="json",
        )
        self.assertEqual(creada.status_code, 201, creada.content)
        endpoint = reverse(
            "api:solicitud-detalle", kwargs={"pk": creada.data["id"]}
        )

        self.login("rdiaz", "tec123")
        visibles = self.client.get(reverse("api:solicitudes")).data
        self.assertNotIn(creada.data["id"], [item["id"] for item in visibles])
        rechazo = self.client.patch(endpoint, {"estado": "En proceso"})
        self.assertEqual(rechazo.status_code, 404)

        self.login("psanchez", "tec123")
        visibles = self.client.get(reverse("api:solicitudes")).data
        self.assertIn(creada.data["id"], [item["id"] for item in visibles])
        tomada = self.client.patch(endpoint, {"estado": "En proceso"}, format="json")
        self.assertEqual(tomada.status_code, 200, tomada.content)
        self.assertEqual(tomada.data["tecnicoAsignado"], "psanchez")
        self.assertEqual(tomada.data["estadoCodigo"], "EN_PROCESO")

    def test_admin_asigna_solicitud_solo_a_tecnico_de_la_facultad(self):
        solicitante = self._crear_solicitante_por_facultad()
        self.login(solicitante.username, "clave123")
        creada = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-PC-003",
                "descripcion": "Asignación administrativa",
                "prioridad": "Media",
            },
            format="json",
        )
        self.assertEqual(creada.status_code, 201, creada.content)
        endpoint = reverse(
            "api:solicitud-detalle", kwargs={"pk": creada.data["id"]}
        )

        self.login()
        rechazada = self.client.patch(
            endpoint,
            {"tecnicoAsignado": "rdiaz", "estado": "En proceso"},
            format="json",
        )
        self.assertEqual(rechazada.status_code, 400)
        self.assertIn("tecnicoAsignado", rechazada.data)
        asignada = self.client.patch(
            endpoint,
            {"tecnicoAsignado": "psanchez", "estado": "En proceso"},
            format="json",
        )
        self.assertEqual(asignada.status_code, 200, asignada.content)

    def test_flujo_completo_solicitud_admin_y_tecnico(self):
        self.login("jperez", "sol123")
        creada = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-LAP-001",
                "descripcion": "Pantalla parpadea",
                "prioridad": "Media",
            },
            format="json",
        )
        self.assertEqual(creada.status_code, 201)
        sol_id = creada.data["id"]

        self.login()
        asignada = self.client.patch(
            reverse("api:solicitud-detalle", kwargs={"pk": sol_id}),
            {"tecnicoAsignado": "psanchez", "estado": "En proceso"},
            format="json",
        )
        self.assertEqual(asignada.status_code, 200, asignada.content)
        self.assertEqual(asignada.data["tecnicoAsignado"], "psanchez")

        self.login("psanchez", "tec123")
        mant = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-LAP-001",
                "tecnico": "psanchez",
                "fecha": str(timezone.localdate()),
                "tipo": "Reparación",
                "descripcion": "Reemplazo de flex de video",
                "resultado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(mant.status_code, 201, mant.content)

        resuelta = self.client.patch(
            reverse("api:solicitud-detalle", kwargs={"pk": sol_id}),
            {"estado": "Resuelta", "mantenimientoId": mant.data["id"]},
            format="json",
        )
        self.assertEqual(resuelta.status_code, 200, resuelta.content)
        self.assertEqual(resuelta.data["estadoCodigo"], "RESUELTA")
        self.assertEqual(resuelta.data["mantenimientoId"], mant.data["id"])

    def test_mantenimiento_vinculado_resuelve_solicitud(self):
        self.login("jperez", "sol123")
        creada = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-LAP-001",
                "descripcion": "Batería no carga",
                "prioridad": "Alta",
            },
            format="json",
        )
        self.assertEqual(creada.status_code, 201, creada.content)
        sol_id = creada.data["id"]

        self.login()
        asignada = self.client.patch(
            reverse("api:solicitud-detalle", kwargs={"pk": sol_id}),
            {"tecnicoAsignado": "psanchez", "estado": "En proceso"},
            format="json",
        )
        self.assertEqual(asignada.status_code, 200, asignada.content)

        self.login("psanchez", "tec123")
        mantenimiento = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-LAP-001",
                "tecnico": "psanchez",
                "fecha": str(timezone.localdate()),
                "tipo": "Reparación",
                "descripcion": "Conector de carga reemplazado",
                "resultado": "Operativo",
                "solicitudId": sol_id,
            },
            format="json",
        )
        self.assertEqual(mantenimiento.status_code, 201, mantenimiento.content)
        self.assertEqual(mantenimiento.data["solicitudOrigenId"], sol_id)

        solicitud = SolicitudMantenimiento.objects.get(pk=sol_id)
        self.assertEqual(solicitud.estado, SolicitudMantenimiento.Estado.RESUELTA)
        self.assertEqual(solicitud.mantenimiento_id, mantenimiento.data["id"])
        self.assertEqual(solicitud.tecnico_asignado.username, "psanchez")

    def test_resolucion_exige_intervencion_valida(self):
        self.login("jperez", "sol123")
        creada = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-LAP-001",
                "descripcion": "Teclado intermitente",
                "prioridad": "Media",
            },
            format="json",
        )
        sol_id = creada.data["id"]

        self.login()
        self.client.patch(
            reverse("api:solicitud-detalle", kwargs={"pk": sol_id}),
            {"tecnicoAsignado": "psanchez", "estado": "En proceso"},
            format="json",
        )

        self.login("psanchez", "tec123")
        endpoint = reverse("api:solicitud-detalle", kwargs={"pk": sol_id})
        sin_intervencion = self.client.patch(
            endpoint, {"estado": "Resuelta"}, format="json"
        )
        self.assertEqual(sin_intervencion.status_code, 400)
        self.assertIn("mantenimientoId", sin_intervencion.data)

        otra_equipo = Mantenimiento.objects.exclude(
            equipo__codigo_identificacion="TI-LAP-001"
        ).first()
        self.assertIsNotNone(otra_equipo)
        incorrecta = self.client.patch(
            endpoint,
            {"estado": "Resuelta", "mantenimientoId": otra_equipo.pk},
            format="json",
        )
        self.assertEqual(incorrecta.status_code, 400)
        self.assertIn("mantenimientoId", incorrecta.data)

        en_reparacion = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-LAP-001",
                "tecnico": "psanchez",
                "fecha": str(timezone.localdate()),
                "tipo": "Reparación",
                "descripcion": "Pieza pendiente de reposición",
                "resultado": "En reparación",
                "solicitudId": sol_id,
            },
            format="json",
        )
        self.assertEqual(en_reparacion.status_code, 201, en_reparacion.content)
        desvincular = self.client.patch(
            endpoint, {"mantenimientoId": None}, format="json"
        )
        self.assertEqual(desvincular.status_code, 400)
        solicitud = SolicitudMantenimiento.objects.get(pk=sol_id)
        self.assertEqual(solicitud.mantenimiento_id, en_reparacion.data["id"])
        self.assertEqual(solicitud.estado, SolicitudMantenimiento.Estado.EN_PROCESO)

        propia = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-LAP-001",
                "tecnico": "psanchez",
                "fecha": str(timezone.localdate()),
                "tipo": "Reparación",
                "descripcion": "Teclado reemplazado",
                "resultado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(propia.status_code, 201, propia.content)
        resuelta = self.client.patch(
            endpoint,
            {"estado": "Resuelta", "mantenimientoId": propia.data["id"]},
            format="json",
        )
        self.assertEqual(resuelta.status_code, 200, resuelta.content)
        self.assertEqual(resuelta.data["estadoCodigo"], "RESUELTA")

    def test_estados_terminales_no_se_reabren(self):
        self.login("jperez", "sol123")
        creada = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-LAP-001",
                "descripcion": "Pantalla rota",
                "prioridad": "Media",
            },
            format="json",
        )
        sol_id = creada.data["id"]
        endpoint = reverse("api:solicitud-detalle", kwargs={"pk": sol_id})

        self.login()
        self.client.patch(
            endpoint,
            {"tecnicoAsignado": "psanchez", "estado": "En proceso"},
            format="json",
        )
        self.login("psanchez", "tec123")
        mantenimiento = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-LAP-001",
                "tecnico": "psanchez",
                "fecha": str(timezone.localdate()),
                "tipo": "Reparación",
                "descripcion": "Pantalla reemplazada",
                "resultado": "Operativo",
                "solicitudId": sol_id,
            },
            format="json",
        )
        self.assertEqual(mantenimiento.status_code, 201, mantenimiento.content)

        self.login()
        reabrir_admin = self.client.patch(
            endpoint, {"estado": "Pendiente"}, format="json"
        )
        self.assertEqual(reabrir_admin.status_code, 400)
        self.login("psanchez", "tec123")
        reabrir_tecnico = self.client.patch(
            endpoint, {"estado": "En proceso"}, format="json"
        )
        self.assertEqual(reabrir_tecnico.status_code, 400)
        self.login("jperez", "sol123")
        reabrir_solicitante = self.client.patch(
            endpoint, {"estado": "Pendiente"}, format="json"
        )
        self.assertEqual(reabrir_solicitante.status_code, 400)

        segunda = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-LAP-001",
                "descripcion": "Cargador perdido",
                "prioridad": "Baja",
            },
            format="json",
        )
        self.assertEqual(segunda.status_code, 201, segunda.content)
        endpoint_segunda = reverse(
            "api:solicitud-detalle", kwargs={"pk": segunda.data["id"]}
        )
        cancelada = self.client.patch(
            endpoint_segunda, {"estado": "Cancelada"}, format="json"
        )
        self.assertEqual(cancelada.status_code, 200, cancelada.content)
        self.login()
        reabrir_cancelada = self.client.patch(
            endpoint_segunda, {"estado": "En proceso"}, format="json"
        )
        self.assertEqual(reabrir_cancelada.status_code, 400)

    def test_tecnico_no_edita_datos_de_solicitud_ajena(self):
        self.login("jperez", "sol123")
        creada = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-LAP-001",
                "descripcion": "Puerto HDMI sin señal",
                "prioridad": "Media",
            },
            format="json",
        )
        sol_id = creada.data["id"]
        endpoint = reverse("api:solicitud-detalle", kwargs={"pk": sol_id})

        self.login()
        self.client.patch(
            endpoint,
            {"tecnicoAsignado": "psanchez", "estado": "En proceso"},
            format="json",
        )
        self.login("psanchez", "tec123")
        for payload in [
            {"descripcion": "Descripción modificada"},
            {"prioridad": "Alta"},
            {"equipoCodigo": "TI-PC-003"},
            {"estado": "Cancelada"},
        ]:
            response = self.client.patch(endpoint, payload, format="json")
            self.assertEqual(response.status_code, 400, payload)

        solicitud = SolicitudMantenimiento.objects.get(pk=sol_id)
        self.assertEqual(solicitud.descripcion, "Puerto HDMI sin señal")
        self.assertEqual(solicitud.prioridad, SolicitudMantenimiento.Prioridad.MEDIA)
        self.assertEqual(solicitud.estado, SolicitudMantenimiento.Estado.EN_PROCESO)

    def test_intervencion_no_se_vincula_dos_veces(self):
        self.login("jperez", "sol123")
        creada = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-LAP-001",
                "descripcion": "Ventilador ruidoso",
                "prioridad": "Media",
            },
            format="json",
        )
        self.assertEqual(creada.status_code, 201, creada.content)
        solicitud = SolicitudMantenimiento.objects.get(pk=creada.data["id"])

        self.login()
        mantenimiento = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-LAP-001",
                "tecnico": "psanchez",
                "fecha": str(timezone.localdate()),
                "tipo": "Limpieza",
                "descripcion": "Limpieza de ventilador",
                "resultado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(mantenimiento.status_code, 201, mantenimiento.content)
        asignada = self.client.patch(
            reverse("api:solicitud-detalle", kwargs={"pk": solicitud.pk}),
            {"tecnicoAsignado": "psanchez", "estado": "En proceso"},
            format="json",
        )
        self.assertEqual(asignada.status_code, 200, asignada.content)
        duplicada = SolicitudMantenimiento.objects.create(
            equipo=solicitud.equipo,
            solicitante=solicitud.solicitante,
            descripcion="Otra solicitud del mismo equipo",
            estado=SolicitudMantenimiento.Estado.EN_PROCESO,
            tecnico_asignado=Usuario.objects.get(username="psanchez"),
        )

        self.login("psanchez", "tec123")
        primera = self.client.patch(
            reverse("api:solicitud-detalle", kwargs={"pk": solicitud.pk}),
            {"estado": "Resuelta", "mantenimientoId": mantenimiento.data["id"]},
            format="json",
        )
        self.assertEqual(primera.status_code, 200, primera.content)
        segunda = self.client.patch(
            reverse("api:solicitud-detalle", kwargs={"pk": duplicada.pk}),
            {"estado": "Resuelta", "mantenimientoId": mantenimiento.data["id"]},
            format="json",
        )
        self.assertEqual(segunda.status_code, 400)
        self.assertIn("mantenimientoId", segunda.data)

    def test_estadisticas_alcance_solicitante(self):
        self.login("jperez", "sol123")
        resp = self.client.get(reverse("api:estadisticas"))
        self.assertEqual(resp.status_code, 200)
        self.assertEqual(resp.data["alcance"], "solicitante")
        self.assertEqual(resp.data["equiposAsignados"], 1)
        self.assertGreaterEqual(resp.data["solicitudes"]["total"], 1)


    def test_listado_usuarios_filtra_y_busca_por_facultad_directa(self):
        facultad = Facultad.objects.get(nombre="Ingeniería Industrial")
        self.login()
        creado = self.client.post(
            reverse("api:usuarios"),
            {
                "username": "sol_ingenieria",
                "password": "clave123",
                "rol": "Solicitante",
                "email": "sol.ingenieria@ticontrol.local",
                "facultadId": facultad.pk,
            },
            format="json",
        )
        self.assertEqual(creado.status_code, 201, creado.content)

        filtro = self.client.get(reverse("api:usuarios"), {"facultad": facultad.pk})
        usernames = {usuario["username"] for usuario in filtro.data}
        self.assertIn("sol_ingenieria", usernames)
        self.assertIn("rdiaz", usernames)
        self.assertNotIn("jperez", usernames)

        busqueda = self.client.get(
            reverse("api:usuarios"), {"search": "Ingeniería Industrial"}
        )
        self.assertIn(
            "sol_ingenieria", {usuario["username"] for usuario in busqueda.data}
        )

    def test_facultad_directa_y_coberturas_no_se_mezclan(self):
        facultad = Facultad.objects.get(nombre="Ciencias")
        self.login()
        solicitante = self.client.post(
            reverse("api:usuarios"),
            {
                "username": "sol_cobertura",
                "password": "clave123",
                "rol": "Solicitante",
                "email": "sol.cobertura@ticontrol.local",
                "facultadesIds": [facultad.pk],
            },
            format="json",
        )
        self.assertEqual(solicitante.status_code, 400)
        self.assertIn("facultadId", solicitante.data)

        tecnico = self.client.post(
            reverse("api:usuarios"),
            {
                "username": "tec_facultad_directa",
                "password": "clave123",
                "rol": "Tecnico",
                "email": "tec.directa@ticontrol.local",
                "facultadId": facultad.pk,
                "facultadesIds": [facultad.pk],
            },
            format="json",
        )
        self.assertEqual(tecnico.status_code, 400)
        self.assertIn("facultadId", tecnico.data)

    def test_perfil_no_permite_cambiar_la_facultad(self):
        self.login("jperez", "sol123")
        otra = Facultad.objects.get(nombre="Ingeniería Industrial")
        response = self.client.patch(
            reverse("api:perfil"), {"facultadId": otra.pk}, format="json"
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("facultadId", response.data)
        self.assertEqual(
            Usuario.objects.get(username="jperez").facultad_id,
            Facultad.objects.get(nombre="Ciencias").pk,
        )


class FacultadesApiTests(ApiBaseTests):
    def facultad(self, nombre):
        return Facultad.objects.get(nombre=nombre)

    def datos_equipo(self, codigo, facultad_id):
        return {
            "codigo": codigo,
            "tipo": "Laptop",
            "marca": "Lenovo",
            "modelo": "Prueba",
            "serie": f"SN-{codigo}",
            "fechaAdquisicion": "2025-01-01",
            "facultadId": facultad_id,
            "estado": "Operativo",
        }

    def test_administrador_gestiona_facultades_y_restringe_escritura(self):
        self.login()
        creada = self.client.post(
            reverse("api:facultades"),
            {"nombre": "  Facultad de Prueba  "},
            format="json",
        )
        self.assertEqual(creada.status_code, 201, creada.content)
        self.assertEqual(creada.data["nombre"], "Facultad de Prueba")
        self.assertEqual(creada.data["codigo"], "FP")
        facultad_id = creada.data["id"]

        duplicada = self.client.post(
            reverse("api:facultades"),
            {"nombre": "facultad de prueba"},
            format="json",
        )
        self.assertEqual(duplicada.status_code, 400)
        self.assertIn("nombre", duplicada.data)

        editada = self.client.patch(
            reverse("api:facultad-detalle", kwargs={"pk": facultad_id}),
            {"activo": False},
            format="json",
        )
        self.assertEqual(editada.status_code, 200)
        self.assertFalse(editada.data["activo"])

        self.login("tecnico", "tec123")
        self.assertEqual(
            self.client.post(reverse("api:facultades"), {"nombre": "Intruso"}).status_code,
            403,
        )
        self.login("jperez", "sol123")
        self.assertEqual(
            self.client.patch(
                reverse("api:facultad-detalle", kwargs={"pk": facultad_id}),
                {"nombre": "Intruso"},
                format="json",
            ).status_code,
            403,
        )

    def test_codigo_se_genera_se_muestra_y_no_puede_editarse(self):
        self.login()
        creada = self.client.post(
            reverse("api:facultades"),
            {
                "nombre": "Facultad de Ciencias Exactas",
                "codigo": "CODIGO-MANUAL",
            },
            format="json",
        )
        self.assertEqual(creada.status_code, 201, creada.content)
        self.assertEqual(creada.data["codigo"], "FCE")

        editada = self.client.patch(
            reverse("api:facultad-detalle", kwargs={"pk": creada.data["id"]}),
            {"nombre": "Facultad de Ciencias Naturales", "codigo": "OTRO"},
            format="json",
        )
        self.assertEqual(editada.status_code, 200, editada.content)
        self.assertEqual(editada.data["codigo"], "FCE")

        listada = self.client.get(reverse("api:facultades"))
        facultad = next(item for item in listada.data if item["id"] == creada.data["id"])
        self.assertEqual(facultad["codigo"], "FCE")

    def test_nombre_duplicado_ignora_acentos_desde_la_api(self):
        self.login()
        response = self.client.post(
            reverse("api:facultades"),
            {"nombre": "  INGENIERIA   INDUSTRIAL  "},
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("nombre", response.data)

    def test_equipo_nuevo_exige_facultad_activa(self):
        self.login()
        facultad = self.facultad("Ingeniería Industrial")
        sin_facultad = self.datos_equipo("TI-SIN-FAC-001", None)
        response = self.client.post(
            reverse("api:equipos"), sin_facultad, format="json"
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("facultadId", response.data)

        creado = self.client.post(
            reverse("api:equipos"),
            self.datos_equipo("TI-CON-FAC-001", facultad.pk),
            format="json",
        )
        self.assertEqual(creado.status_code, 201, creado.content)
        self.assertEqual(creado.data["facultadId"], facultad.pk)
        self.assertEqual(creado.data["facultadNombre"], facultad.nombre)

        facultad.activo = False
        facultad.save(update_fields=["activo", "actualizado_en"])
        inactiva = self.client.post(
            reverse("api:equipos"),
            self.datos_equipo("TI-FAC-INACTIVA-001", facultad.pk),
            format="json",
        )
        self.assertEqual(inactiva.status_code, 400)
        self.assertIn("facultadId", inactiva.data)

    def test_tecnico_limitado_no_amplia_alcance_con_filtros_o_urls(self):
        self.login("rdiaz", "tec123")
        ingenieria = self.facultad("Ingeniería Industrial")
        ciencias = self.facultad("Ciencias")
        esperados = set(
            Equipo.objects.filter(facultad=ingenieria).values_list(
                "codigo_identificacion", flat=True
            )
        )

        listado = self.client.get(reverse("api:equipos"))
        self.assertEqual(listado.status_code, 200)
        self.assertEqual({equipo["codigo"] for equipo in listado.data}, esperados)

        otra_facultad = self.client.get(
            reverse("api:equipos"), {"facultad": ciencias.pk}
        )
        self.assertEqual(otra_facultad.status_code, 200)
        self.assertEqual(otra_facultad.data, [])

        for endpoint in [
            reverse("api:equipo-detalle", kwargs={"codigo": "TI-LAP-001"}),
            reverse("api:escaner", kwargs={"codigo": "TI-LAP-001"}),
        ]:
            self.assertEqual(self.client.get(endpoint).status_code, 404)

    def test_tecnico_con_todas_las_facultades_ve_el_inventario(self):
        self.login("tecnico", "tec123")
        response = self.client.get(reverse("api:equipos"))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(response.data), 140)
        self.assertEqual(
            len({equipo["facultadNombre"] for equipo in response.data}),
            14,
        )

        perfil = self.client.get(reverse("api:perfil"))
        self.assertEqual(len(perfil.data["usuario"]["facultades"]), 14)

    def test_tecnico_sin_cobertura_recibe_inventario_vacio(self):
        Usuario.objects.get(username="rdiaz").facultades.clear()
        self.login("rdiaz", "tec123")
        response = self.client.get(reverse("api:equipos"))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data, [])

        estadisticas = self.client.get(reverse("api:estadisticas"))
        self.assertEqual(estadisticas.data["equipos"]["total"], 0)

    def test_solicitante_lee_su_facultad_pero_mis_equipos_sigue_siendo_personal(self):
        self.login("jperez", "sol123")
        facultad = self.facultad("Ciencias")
        inventario = self.client.get(reverse("api:equipos"))
        self.assertEqual(
            {equipo["codigo"] for equipo in inventario.data},
            set(
                Equipo.objects.filter(facultad=facultad).values_list(
                    "codigo_identificacion", flat=True
                )
            ),
        )
        detalle = self.client.get(
            reverse("api:equipo-detalle", kwargs={"codigo": "TI-PC-003"})
        )
        self.assertEqual(detalle.status_code, 200)

        propios = self.client.get(reverse("api:mis-equipos"))
        self.assertEqual(
            [equipo["equipoCodigo"] for equipo in propios.data],
            ["TI-LAP-001"],
        )
        perfil = self.client.get(reverse("api:perfil"))
        self.assertEqual(perfil.data["usuario"]["facultadNombre"], facultad.nombre)

    def test_equipo_sin_facultad_solo_es_visible_para_administrador(self):
        Equipo.objects.create(
            codigo_identificacion="TI-LEGACY-001",
            tipo=Equipo.Tipo.LAPTOP,
            marca="Acer",
            modelo="Legacy",
            fecha_adquisicion=date(2020, 1, 1),
        )
        self.login("tecnico", "tec123")
        self.assertEqual(self.client.get(reverse("api:equipos")).status_code, 200)
        self.assertNotIn(
            "TI-LEGACY-001",
            [equipo["codigo"] for equipo in self.client.get(reverse("api:equipos")).data],
        )

        self.login()
        self.assertIn(
            "TI-LEGACY-001",
            [equipo["codigo"] for equipo in self.client.get(reverse("api:equipos")).data],
        )
        resumen = self.client.get(reverse("api:estadisticas-facultades"))
        sin_facultad = next(
            fila for fila in resumen.data if fila["facultadId"] is None
        )
        self.assertEqual(sin_facultad["total"], 1)
        self.assertIsNone(sin_facultad["facultadCodigo"])

    def test_solicitante_sin_facultad_no_ve_equipos_legacy(self):
        Equipo.objects.create(
            codigo_identificacion="TI-LEGACY-002",
            tipo=Equipo.Tipo.LAPTOP,
            marca="Acer",
            modelo="Legacy",
            fecha_adquisicion=date(2020, 1, 1),
        )
        solicitante = Usuario.objects.get(username="jperez")
        solicitante.facultad = None
        solicitante.save(update_fields=["facultad", "actualizado_en"])

        self.login("jperez", "sol123")
        self.assertEqual(self.client.get(reverse("api:equipos")).data, [])
        for endpoint in [
            reverse("api:equipo-detalle", kwargs={"codigo": "TI-LEGACY-002"}),
            reverse("api:escaner", kwargs={"codigo": "TI-LEGACY-002"}),
        ]:
            self.assertEqual(self.client.get(endpoint).status_code, 404)
        self.assertEqual(self.client.get(reverse("api:facultades")).data, [])
        estadisticas = self.client.get(reverse("api:estadisticas"))
        self.assertEqual(estadisticas.data["inventario"]["total"], 0)

    def test_equipos_disponibles_exponen_facultad_activa_para_asignaciones(self):
        ingenieria = self.facultad("Ingeniería Industrial")
        ingenieria.activo = False
        ingenieria.save(update_fields=["activo", "actualizado_en"])
        self.login()

        equipos = self.client.get(reverse("api:equipos-disponibles"))
        self.assertEqual(equipos.status_code, 200)
        estados_equipos = {
            item["facultadId"]: item["facultadActiva"] for item in equipos.data
        }
        self.assertIs(estados_equipos[ingenieria.pk], False)

    def test_asignacion_exige_la_misma_facultad(self):
        self.login()
        solicitante = Usuario.objects.get(username="jperez")
        response = self.client.post(
            reverse("api:asignaciones"),
            {
                "equipoCodigo": "TI-MON-004",
                "responsableId": solicitante.pk,
                "fechaEntrega": str(timezone.localdate()),
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("responsableId", response.data)
        self.assertIn("misma facultad", str(response.data).lower())

    def test_mantenimiento_respeta_cobertura_del_tecnico(self):
        self.login("psanchez", "tec123")
        response = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-LAP-002",
                "tecnico": "psanchez",
                "fecha": str(timezone.localdate()),
                "tipo": "Revisión",
                "descripcion": "Fuera de cobertura",
                "resultado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)

        self.login()
        response = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-LAP-002",
                "tecnico": "psanchez",
                "fecha": str(timezone.localdate()),
                "tipo": "Revisión",
                "descripcion": "Técnico sin cobertura",
                "resultado": "Operativo",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("tecnico", response.data)

    def test_mantenimiento_no_vincula_solicitud_fuera_de_alcance(self):
        self.login()
        solicitud = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-MON-004",
                "descripcion": "Solicitud de otra facultad.",
                "prioridad": "Media",
            },
            format="json",
        )
        self.assertEqual(solicitud.status_code, 201, solicitud.content)

        self.login("psanchez", "tec123")
        response = self.client.post(
            reverse("api:mantenimientos"),
            {
                "equipoCodigo": "TI-LAP-001",
                "tecnico": "psanchez",
                "fecha": str(timezone.localdate()),
                "tipo": "Revisión",
                "descripcion": "No debe revelar la solicitud oculta.",
                "resultado": "Operativo",
                "solicitudId": solicitud.data["id"],
            },
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertEqual(
            str(response.data["solicitudId"][0]),
            "La solicitud no existe o no está disponible.",
        )
        self.assertNotIn("TI-MON-004", response.content.decode())

    def test_solicitudes_pendientes_y_autoasignacion_respetan_facultad(self):
        self.login()
        creada = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-MON-004",
                "descripcion": "Monitor sin señal",
                "prioridad": "Media",
            },
            format="json",
        )
        self.assertEqual(creada.status_code, 201, creada.content)
        solicitud_id = creada.data["id"]
        endpoint = reverse("api:solicitud-detalle", kwargs={"pk": solicitud_id})

        self.login("psanchez", "tec123")
        self.assertNotIn(
            solicitud_id,
            [solicitud["id"] for solicitud in self.client.get(reverse("api:solicitudes")).data],
        )
        self.assertEqual(self.client.get(endpoint).status_code, 404)

        self.login()
        invalida = self.client.patch(
            endpoint,
            {"tecnicoAsignado": "psanchez", "estado": "En proceso"},
            format="json",
        )
        self.assertEqual(invalida.status_code, 400)
        self.assertIn("tecnicoAsignado", invalida.data)

        self.login("rdiaz", "tec123")
        tomada = self.client.patch(
            endpoint, {"estado": "En proceso"}, format="json"
        )
        self.assertEqual(tomada.status_code, 200, tomada.content)
        self.assertEqual(tomada.data["tecnicoAsignado"], "rdiaz")

    def test_solicitud_asignada_permanece_visible_sin_cobertura(self):
        self.login()
        creada = self.client.post(
            reverse("api:solicitudes"),
            {
                "equipoCodigo": "TI-LAP-001",
                "descripcion": "Seguimiento de una tarea ya asignada.",
                "prioridad": "Media",
            },
            format="json",
        )
        self.assertEqual(creada.status_code, 201, creada.content)
        solicitud_id = creada.data["id"]
        endpoint = reverse("api:solicitud-detalle", kwargs={"pk": solicitud_id})
        asignada = self.client.patch(
            endpoint,
            {"tecnicoAsignado": "psanchez", "estado": "En proceso"},
            format="json",
        )
        self.assertEqual(asignada.status_code, 200, asignada.content)
        Usuario.objects.get(username="psanchez").facultades.clear()

        self.login("psanchez", "tec123")
        listado = self.client.get(reverse("api:solicitudes"))
        self.assertIn(solicitud_id, [item["id"] for item in listado.data])
        self.assertEqual(self.client.get(endpoint).status_code, 200)

    def test_usuario_tecnico_exige_cobertura_y_cambio_de_rol_la_limpia(self):
        self.login()
        facultad = self.facultad("Ingeniería Industrial")
        creado = self.client.post(
            reverse("api:usuarios"),
            {
                "username": "nuevo_tecnico",
                "password": "clave123",
                "rol": "Técnico",
                "email": "nuevo.tecnico@ticontrol.local",
                "facultadesIds": [facultad.pk],
            },
            format="json",
        )
        self.assertEqual(creado.status_code, 201, creado.content)
        self.assertEqual(creado.data["facultadesIds"], [facultad.pk])
        endpoint = reverse(
            "api:usuario-detalle", kwargs={"username": "nuevo_tecnico"}
        )

        vacio = self.client.patch(
            endpoint, {"facultadesIds": []}, format="json"
        )
        self.assertEqual(vacio.status_code, 400)
        self.assertIn("facultadesIds", vacio.data)

        cambiado = self.client.patch(
            endpoint, {"rol": "Administrador"}, format="json"
        )
        self.assertEqual(cambiado.status_code, 200, cambiado.content)
        self.assertEqual(cambiado.data["facultades"], [])
        self.assertFalse(Usuario.objects.get(username="nuevo_tecnico").facultades.exists())

    def test_actualizacion_conserva_cobertura_inactiva_pero_no_anade_otra(self):
        ingenieria = self.facultad("Ingeniería Industrial")
        ciencias = self.facultad("Ciencias")
        rdiaz = Usuario.objects.get(username="rdiaz")
        rdiaz.facultades.add(ciencias)
        ingenieria.activo = False
        ingenieria.save(update_fields=["activo", "actualizado_en"])

        self.login()
        response = self.client.patch(
            reverse("api:usuario-detalle", kwargs={"username": "rdiaz"}),
            {"facultadesIds": [ingenieria.pk, ciencias.pk]},
            format="json",
        )
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(
            set(response.data["facultadesIds"]),
            {ingenieria.pk, ciencias.pk},
        )

        response = self.client.patch(
            reverse("api:usuario-detalle", kwargs={"username": "psanchez"}),
            {"facultadesIds": [ciencias.pk, ingenieria.pk]},
            format="json",
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn("facultadesIds", response.data)

    def test_solicitante_exige_facultad_directa_y_activa(self):
        self.login()
        datos = {
            "username": "legacy_solicitante",
            "password": "clave123",
            "rol": "Solicitante",
            "email": "legacy.solicitante@ticontrol.local",
        }
        sin_facultad = self.client.post(
            reverse("api:usuarios"), datos, format="json"
        )
        self.assertEqual(sin_facultad.status_code, 400)
        self.assertIn("facultadId", sin_facultad.data)

        inactiva = Facultad.objects.create(
            nombre="Facultad Inactiva para Solicitantes", activo=False
        )
        con_inactiva = self.client.post(
            reverse("api:usuarios"),
            {**datos, "facultadId": inactiva.pk},
            format="json",
        )
        self.assertEqual(con_inactiva.status_code, 400)
        self.assertIn("facultadId", con_inactiva.data)

    def test_actualizacion_conserva_facultad_inactiva_del_solicitante(self):
        inactiva = Facultad.objects.create(
            nombre="Facultad Histórica del Solicitante", activo=False
        )
        solicitante = Usuario.objects.get(username="jperez")
        solicitante.facultad = inactiva
        solicitante.save(update_fields=["facultad", "actualizado_en"])
        self.login()

        response = self.client.patch(
            reverse("api:usuario-detalle", kwargs={"username": "jperez"}),
            {"first_name": "Juan Actualizado"},
            format="json",
        )
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(response.data["facultadId"], inactiva.pk)
        self.assertEqual(response.data["facultadNombre"], inactiva.nombre)

    def test_cambio_de_rol_limpia_la_facultad_directa(self):
        facultad = Facultad.objects.get(nombre="Ciencias")
        self.login()
        creado = self.client.post(
            reverse("api:usuarios"),
            {
                "username": "sol_temporal",
                "password": "clave123",
                "rol": "Solicitante",
                "email": "sol.temporal@ticontrol.local",
                "facultadId": facultad.pk,
            },
            format="json",
        )
        self.assertEqual(creado.status_code, 201, creado.content)

        response = self.client.patch(
            reverse("api:usuario-detalle", kwargs={"username": "sol_temporal"}),
            {"rol": "Administrador"},
            format="json",
        )
        self.assertEqual(response.status_code, 200, response.content)
        self.assertIsNone(response.data["facultadId"])
        self.assertIsNone(Usuario.objects.get(username="sol_temporal").facultad_id)

    def test_resumen_administrativo_y_filtro_no_amplian_alcance(self):
        self.login()
        resumen = self.client.get(reverse("api:estadisticas-facultades"))
        self.assertEqual(resumen.status_code, 200)
        filas = {fila["facultadNombre"]: fila for fila in resumen.data}
        self.assertEqual(len(filas), 14)
        for fila in filas.values():
            self.assertEqual(fila["total"], 10)
            self.assertEqual(fila["dadosDeBaja"], 0)
        self.assertEqual(filas["Ingeniería Industrial"]["facultadCodigo"], "FII")
        self.assertEqual(filas["Ingeniería Industrial"]["operativos"], 7)
        self.assertEqual(filas["Ingeniería Industrial"]["enMantenimiento"], 3)
        self.assertEqual(filas["Ciencias"]["facultadCodigo"], "FC")
        self.assertEqual(filas["Ciencias"]["operativos"], 8)
        self.assertEqual(filas["Ciencias"]["enMantenimiento"], 2)

        ciencias = self.facultad("Ciencias")
        filtrado = self.client.get(
            reverse("api:estadisticas"), {"facultad": ciencias.pk}
        )
        self.assertEqual(filtrado.data["equipos"]["total"], 10)

        self.login("rdiaz", "tec123")
        filtrado = self.client.get(
            reverse("api:estadisticas"), {"facultad": ciencias.pk}
        )
        self.assertEqual(filtrado.status_code, 200)
        self.assertEqual(filtrado.data["equipos"]["total"], 0)


class AuditoriaApiTests(ApiBaseTests):
    def test_solo_admin_puede_consultar_auditoria(self):
        self.login("tecnico", "tec123")
        self.assertEqual(
            self.client.get(reverse("api:auditoria")).status_code, 403
        )

        self.login("jperez", "sol123")
        self.assertEqual(
            self.client.get(reverse("api:auditoria")).status_code, 403
        )

        self.login()
        resp = self.client.get(reverse("api:auditoria"))
        self.assertEqual(resp.status_code, 200, resp.content)
        self.assertIn("resumen", resp.data)
        self.assertIn("eventos", resp.data)
        self.assertGreater(resp.data["resumen"]["totalEventos"], 0)

        filtrado = self.client.get(
            reverse("api:auditoria"), {"tipo": "mantenimiento"}
        )
        self.assertEqual(filtrado.status_code, 200)
        self.assertTrue(
            all(e["modulo"] == "mantenimiento" for e in filtrado.data["eventos"])
        )

    def test_filtros_y_paginacion_de_auditoria(self):
        self.login()
        response = self.client.get(
            reverse("api:auditoria"),
            {
                "page": 1,
                "pageSize": 2,
                "modulo": "mantenimiento",
                "accion": "registrar",
            },
        )
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(len(response.data["results"]), 2)
        self.assertEqual(response.data["count"], response.data["resumen"]["totalEventos"])
        self.assertTrue(
            all(e["modulo"] == "mantenimiento" for e in response.data["results"])
        )
        self.assertTrue(
            all(e["accion"] == "registrar" for e in response.data["results"])
        )

        por_usuario = self.client.get(
            reverse("api:auditoria"), {"usuario": "admin", "pageSize": 100}
        )
        self.assertEqual(por_usuario.status_code, 200, por_usuario.content)
        self.assertTrue(por_usuario.data["results"])
        self.assertTrue(
            all(
                "admin" in evento["responsable"].lower()
                or "admin" in evento["referencia"].lower()
                for evento in por_usuario.data["results"]
            )
        )
