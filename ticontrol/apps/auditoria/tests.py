from datetime import timedelta

from django.core.management import call_command
from django.test import RequestFactory, SimpleTestCase, override_settings
from django.urls import reverse
from django.utils import timezone
from rest_framework.test import APIClient, APITestCase
from rest_framework_simplejwt.tokens import AccessToken, RefreshToken

from apps.auditoria.device import datos_cliente, ip_cliente
from apps.auditoria.models import EventoActividad, SesionUsuario
from apps.usuarios.models import Usuario

UA_CHROME = (
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
    "AppleWebKit/537.36 Chrome/131.0.0.0 Safari/537.36"
)
CABECERAS_FLUTTER = {
    "HTTP_USER_AGENT": "Dart/3.9 (dart:io)",
    "HTTP_X_CLIENT": "flutter",
    "HTTP_X_CLIENT_PLATFORM": "android",
    "HTTP_X_CLIENT_VERSION": "3.0.0+3",
    "HTTP_X_DEVICE_NAME": "Pixel 7",
    "HTTP_X_DEVICE_OS": "Android 14",
}


class AuditoriaBaseTests(APITestCase):
    @classmethod
    def setUpTestData(cls):
        call_command("seed_demo", verbosity=0)

    def login_web(self, username="admin", password="admin123", **extra):
        cliente = APIClient(**extra)
        respuesta = cliente.post(
            reverse("api:auth-login"),
            {"username": username, "password": password, "remember": False},
            format="json",
        )
        return cliente, respuesta

    def login_jwt(self, username="admin", password="admin123", **extra):
        cliente = APIClient()
        respuesta = cliente.post(
            reverse("api:auth-token"),
            {"username": username, "password": password},
            format="json",
            **extra,
        )
        return cliente, respuesta


class AuditoriaLoginWebTests(AuditoriaBaseTests):
    def test_login_web_crea_sesion_y_evento(self):
        cliente, respuesta = self.login_web(
            REMOTE_ADDR="192.168.100.25",
            HTTP_USER_AGENT=UA_CHROME,
        )
        self.assertEqual(respuesta.status_code, 200)
        sesion = SesionUsuario.objects.get(
            usuario__username="admin", activa=True
        )
        self.assertEqual(sesion.session_key, cliente.session.session_key)
        self.assertEqual(sesion.origen, SesionUsuario.Origen.WEB)
        self.assertEqual(sesion.ip, "192.168.100.25")
        self.assertEqual(sesion.navegador, "Chrome 131")
        self.assertIn("Windows 10/11", sesion.dispositivo)
        self.assertEqual(sesion.sistema_operativo, "Windows 10/11")
        self.assertIsNotNone(sesion.expira_en)
        self.assertGreater(sesion.expira_en, timezone.now())

        evento = EventoActividad.objects.get(
            usuario__username="admin",
            accion=EventoActividad.Accion.LOGIN,
            sesion=sesion,
        )
        self.assertEqual(evento.modulo, EventoActividad.Modulo.AUTH)
        self.assertEqual(evento.resultado, EventoActividad.Resultado.EXITO)
        self.assertEqual(evento.ip, "192.168.100.25")
        self.assertIn("Chrome", evento.dispositivo)

    def test_nuevo_login_web_reemplaza_la_sesion_anterior(self):
        cliente, _ = self.login_web()
        primera = SesionUsuario.objects.get(usuario__username="admin", activa=True)

        respuesta = cliente.post(
            reverse("api:auth-login"),
            {"username": "admin", "password": "admin123", "remember": False},
            format="json",
        )
        self.assertEqual(respuesta.status_code, 200)
        primera.refresh_from_db()
        self.assertFalse(primera.activa)
        self.assertEqual(
            primera.motivo_cierre,
            SesionUsuario.MotivoCierre.REEMPLAZADA,
        )
        activas = SesionUsuario.objects.filter(
            usuario__username="admin", activa=True
        )
        self.assertEqual(activas.count(), 1)
        self.assertEqual(activas.get().session_key, cliente.session.session_key)

    def test_logout_web_cierra_sesion_y_registra_evento(self):
        cliente, _ = self.login_web(
            REMOTE_ADDR="192.168.100.25",
            HTTP_USER_AGENT=UA_CHROME,
        )
        respuesta = cliente.post(reverse("api:auth-logout"), {}, format="json")
        self.assertEqual(respuesta.status_code, 204)
        sesion = SesionUsuario.objects.get(usuario__username="admin")
        self.assertFalse(sesion.activa)
        self.assertEqual(sesion.motivo_cierre, SesionUsuario.MotivoCierre.LOGOUT)
        self.assertIsNotNone(sesion.cerrada_en)
        self.assertTrue(
            EventoActividad.objects.filter(
                usuario__username="admin",
                accion=EventoActividad.Accion.LOGOUT,
                sesion=sesion,
            ).exists()
        )

    def test_login_fallido_registra_evento_y_no_expone_password(self):
        cliente = APIClient(REMOTE_ADDR="192.168.100.25", HTTP_USER_AGENT=UA_CHROME)
        respuesta = cliente.post(
            reverse("api:auth-login"),
            {"username": "admin", "password": "incorrecta", "remember": False},
            format="json",
        )
        self.assertEqual(respuesta.status_code, 401)
        evento = EventoActividad.objects.get(
            accion=EventoActividad.Accion.LOGIN_FALLIDO
        )
        self.assertEqual(evento.resultado, EventoActividad.Resultado.FALLO)
        self.assertEqual(evento.usuario_username, "admin")
        self.assertEqual(evento.detalle, "Credenciales incorrectas.")
        self.assertNotIn("password", str(evento.metadata))


class AuditoriaApiTests(AuditoriaBaseTests):
    def test_usuarios_solo_admin(self):
        cliente, _ = self.login_web("tecnico", "tec123")
        respuesta = cliente.get("/api/auditoria/usuarios/?page=1&pageSize=10")
        self.assertEqual(respuesta.status_code, 403)

        cliente, _ = self.login_web(
            REMOTE_ADDR="192.168.100.25",
            HTTP_USER_AGENT=UA_CHROME,
        )
        respuesta = cliente.get("/api/auditoria/usuarios/?page=1&pageSize=10")
        self.assertEqual(respuesta.status_code, 200)
        self.assertIn("resumen", respuesta.data)
        self.assertEqual(respuesta.data["resumen"]["totalUsuarios"], 9)
        self.assertEqual(len(respuesta.data["results"]), 9)
        usuario = next(
            item
            for item in respuesta.data["results"]
            if item["username"] == "admin"
        )
        self.assertEqual(usuario["ultimoDispositivo"], "Chrome 131 · Windows 10/11")
        self.assertEqual(usuario["sesionesActivas"], 1)
        self.assertNotIn("password", usuario)

    def test_resumen_acciones_respeta_rango_de_fechas(self):
        cliente, _ = self.login_web()
        usuario = Usuario.objects.get(username="admin")
        EventoActividad.objects.create(
            usuario=usuario,
            fecha=timezone.now() - timedelta(days=2),
            modulo=EventoActividad.Modulo.EQUIPO,
            accion=EventoActividad.Accion.CREAR,
            accion_label="Creación",
            referencia="TI-LAP-001",
        )
        hoy = timezone.localdate().isoformat()
        respuesta = cliente.get(
            f"/api/auditoria/usuarios/?desde={hoy}&page=1&pageSize=10"
        )
        self.assertEqual(respuesta.status_code, 200)
        self.assertEqual(respuesta.data["resumen"]["accionesPeriodo"], 1)
        admin = next(
            item
            for item in respuesta.data["results"]
            if item["username"] == "admin"
        )
        self.assertEqual(admin["acciones"], 2)

    def test_detalle_sesiones_y_actividad(self):
        cliente, _ = self.login_web(
            REMOTE_ADDR="192.168.100.25",
            HTTP_USER_AGENT=UA_CHROME,
        )
        detalle = cliente.get("/api/auditoria/usuarios/admin/")
        self.assertEqual(detalle.status_code, 200)
        self.assertEqual(detalle.data["usuario"]["username"], "admin")
        self.assertEqual(detalle.data["resumen"]["sesionesActivas"], 1)
        self.assertIn("ultimaActividad", detalle.data["resumen"])

        sesiones = cliente.get(
            "/api/auditoria/usuarios/admin/sesiones/?page=1&pageSize=10"
        )
        self.assertEqual(sesiones.status_code, 200)
        self.assertEqual(sesiones.data["count"], 1)
        self.assertEqual(sesiones.data["results"][0]["estado"], "ACTIVA")

        actividad = cliente.get(
            "/api/auditoria/usuarios/admin/actividad/?page=1&pageSize=10"
        )
        self.assertEqual(actividad.status_code, 200)
        acciones = {item["accion"] for item in actividad.data["results"]}
        self.assertIn("LOGIN", acciones)
        self.assertIn("CONSULTAR", acciones)

    def test_filtros_actividad_y_sesiones(self):
        cliente, _ = self.login_web()
        sesion = SesionUsuario.objects.get(usuario__username="admin", activa=True)
        EventoActividad.objects.create(
            usuario=sesion.usuario,
            sesion=sesion,
            modulo=EventoActividad.Modulo.EQUIPO,
            accion=EventoActividad.Accion.CREAR,
            accion_label="Creación",
            referencia="TI-LAP-001",
            detalle="Evento de prueba.",
        )
        actividad = cliente.get(
            "/api/auditoria/usuarios/admin/actividad/"
            "?page=1&pageSize=10&modulo=EQUIPO&resultado=EXITO"
        )
        self.assertEqual(actividad.status_code, 200)
        self.assertTrue(
            all(item["modulo"] == "EQUIPO" for item in actividad.data["results"])
        )
        invalido = cliente.get(
            "/api/auditoria/usuarios/admin/actividad/?modulo=NO_EXISTE"
        )
        self.assertEqual(invalido.status_code, 400)
        sesiones = cliente.get(
            "/api/auditoria/usuarios/admin/sesiones/?page=1&pageSize=10&estado=ACTIVA"
        )
        self.assertEqual(sesiones.status_code, 200)
        self.assertTrue(sesiones.data["results"])


class AuditoriaJwtTests(AuditoriaBaseTests):
    def test_login_jwt_crea_sesion_y_agrega_sid(self):
        _, respuesta = self.login_jwt(
            "tecnico",
            "tec123",
            REMOTE_ADDR="192.168.100.40",
            **CABECERAS_FLUTTER,
        )
        self.assertEqual(respuesta.status_code, 200)
        access_sid = AccessToken(respuesta.data["access"]).payload.get("sid")
        refresh_sid = RefreshToken(respuesta.data["refresh"]).payload.get("sid")
        self.assertEqual(access_sid, refresh_sid)
        sesion = SesionUsuario.objects.get(pk=access_sid)
        self.assertEqual(sesion.usuario.username, "tecnico")
        self.assertEqual(sesion.origen, SesionUsuario.Origen.FLUTTER_ANDROID)
        self.assertEqual(sesion.ip, "192.168.100.40")
        self.assertEqual(sesion.dispositivo, "Pixel 7 · Android 14")
        self.assertEqual(sesion.app_version, "3.0.0+3")
        self.assertTrue(sesion.jwt_jti)
        self.assertTrue(
            EventoActividad.objects.filter(
                sesion=sesion,
                accion=EventoActividad.Accion.LOGIN,
            ).exists()
        )

    def test_refresh_conserva_sid_y_blacklist_cierra_sesion(self):
        _, respuesta = self.login_jwt(
            "tecnico",
            "tec123",
            REMOTE_ADDR="192.168.100.40",
            **CABECERAS_FLUTTER,
        )
        sesion_id = AccessToken(respuesta.data["access"]).payload["sid"]
        cliente = APIClient()
        refresco = cliente.post(
            reverse("api:auth-token-refresh"),
            {"refresh": respuesta.data["refresh"]},
            format="json",
        )
        self.assertEqual(refresco.status_code, 200)
        self.assertEqual(
            AccessToken(refresco.data["access"]).payload.get("sid"), sesion_id
        )
        self.assertEqual(
            RefreshToken(refresco.data["refresh"]).payload.get("sid"), sesion_id
        )

        cierre = cliente.post(
            reverse("api:auth-token-blacklist"),
            {"refresh": refresco.data["refresh"]},
            format="json",
        )
        self.assertEqual(cierre.status_code, 200)
        sesion = SesionUsuario.objects.get(pk=sesion_id)
        self.assertFalse(sesion.activa)
        self.assertEqual(sesion.motivo_cierre, SesionUsuario.MotivoCierre.LOGOUT)
        self.assertTrue(
            EventoActividad.objects.filter(
                sesion=sesion,
                accion=EventoActividad.Accion.LOGOUT,
            ).exists()
        )


class AuditoriaDispositivoTests(SimpleTestCase):
    def test_x_forwarded_for_solo_si_esta_configurado(self):
        request = RequestFactory().get(
            "/",
            REMOTE_ADDR="10.0.0.5",
            HTTP_X_FORWARDED_FOR="203.0.113.7, 10.0.0.5",
        )
        with override_settings(
            TRUST_X_FORWARDED_FOR=False,
            RENDER_EXTERNAL_HOSTNAME="",
        ):
            self.assertEqual(ip_cliente(request), "10.0.0.5")
        with override_settings(
            TRUST_X_FORWARDED_FOR=True,
            RENDER_EXTERNAL_HOSTNAME="",
        ):
            self.assertEqual(ip_cliente(request), "203.0.113.7")

    def test_detecta_flutter_y_navegador(self):
        request = RequestFactory().get(
            "/",
            REMOTE_ADDR="192.168.100.40",
            **CABECERAS_FLUTTER,
        )
        datos = datos_cliente(request)
        self.assertEqual(datos["origen"], "FLUTTER_ANDROID")
        self.assertEqual(datos["dispositivo"], "Pixel 7 · Android 14")
        self.assertEqual(datos["navegador"], "App Flutter")
        self.assertEqual(datos["sistema_operativo"], "Android 14")

        request_web = RequestFactory().get(
            "/",
            REMOTE_ADDR="192.168.100.25",
            HTTP_USER_AGENT=UA_CHROME,
        )
        datos_web = datos_cliente(request_web)
        self.assertEqual(datos_web["origen"], "WEB")
        self.assertEqual(datos_web["navegador"], "Chrome 131")
        self.assertEqual(datos_web["sistema_operativo"], "Windows 10/11")


class AuditoriaComandosTests(AuditoriaBaseTests):
    def test_cierra_sesiones_expiradas(self):
        usuario = Usuario.objects.get(username="admin")
        sesion = SesionUsuario.objects.create(
            usuario=usuario,
            origen=SesionUsuario.Origen.WEB,
            ip="192.168.100.25",
            dispositivo="Chrome · Windows",
            expira_en=timezone.now() - timedelta(minutes=5),
        )
        call_command("cerrar_sesiones_expiradas", verbosity=0)
        sesion.refresh_from_db()
        self.assertFalse(sesion.activa)
        self.assertEqual(sesion.motivo_cierre, SesionUsuario.MotivoCierre.EXPIRADA)
        self.assertTrue(
            EventoActividad.objects.filter(
                sesion=sesion,
                accion=EventoActividad.Accion.SESION_EXPIRADA,
            ).exists()
        )

    def test_limpieza_respeta_retencion_y_sesiones_activas(self):
        usuario = Usuario.objects.get(username="admin")
        antiguo = timezone.now() - timedelta(days=200)
        sesion_cerrada = SesionUsuario.objects.create(
            usuario=usuario,
            origen=SesionUsuario.Origen.WEB,
            iniciada_en=antiguo,
            activa=False,
            motivo_cierre=SesionUsuario.MotivoCierre.LOGOUT,
        )
        sesion_activa = SesionUsuario.objects.create(
            usuario=usuario,
            origen=SesionUsuario.Origen.WEB,
            iniciada_en=antiguo,
            activa=True,
        )
        evento_antiguo = EventoActividad.objects.create(
            usuario=usuario,
            sesion=sesion_cerrada,
            fecha=antiguo,
            modulo=EventoActividad.Modulo.EQUIPO,
            accion=EventoActividad.Accion.CREAR,
            accion_label="Creación",
        )
        evento_reciente = EventoActividad.objects.create(
            usuario=usuario,
            sesion=sesion_activa,
            modulo=EventoActividad.Modulo.EQUIPO,
            accion=EventoActividad.Accion.CREAR,
            accion_label="Creación",
        )
        call_command("limpiar_auditoria", dias=180, verbosity=0)
        self.assertFalse(EventoActividad.objects.filter(pk=evento_antiguo.pk).exists())
        self.assertTrue(EventoActividad.objects.filter(pk=evento_reciente.pk).exists())
        self.assertFalse(SesionUsuario.objects.filter(pk=sesion_cerrada.pk).exists())
        self.assertTrue(SesionUsuario.objects.filter(pk=sesion_activa.pk).exists())
