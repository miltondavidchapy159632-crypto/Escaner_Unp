from django.test import Client, SimpleTestCase, override_settings


class CorsFlutterTests(SimpleTestCase):
    def setUp(self):
        self.client = Client()

    @override_settings(
        ALLOWED_HOSTS=["testserver"],
        CORS_ALLOWED_ORIGINS=["https://flutter.example"],
        CORS_ALLOW_CREDENTIALS=False,
        CORS_URLS_REGEX=r"^/api/.*$",
    )
    def test_preflight_autoriza_el_origen_de_flutter_web(self):
        response = self.client.options(
            "/api/equipos/",
            HTTP_ORIGIN="https://flutter.example",
            HTTP_ACCESS_CONTROL_REQUEST_METHOD="GET",
            HTTP_ACCESS_CONTROL_REQUEST_HEADERS="authorization,content-type",
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response.headers["Access-Control-Allow-Origin"],
            "https://flutter.example",
        )
        self.assertIn(
            "authorization",
            response.headers["Access-Control-Allow-Headers"].lower(),
        )

    @override_settings(
        ALLOWED_HOSTS=["testserver"],
        CORS_ALLOWED_ORIGINS=[],
        CORS_ALLOWED_ORIGIN_REGEXES=[r"^http://(?:localhost|127\.0\.0\.1):\d+$"],
        CORS_ALLOW_CREDENTIALS=False,
        CORS_URLS_REGEX=r"^/api/.*$",
    )
    def test_desarrollo_autoriza_solo_localhost_en_cualquier_puerto(self):
        response = self.client.options(
            "/api/equipos/",
            HTTP_ORIGIN="http://localhost:43210",
            HTTP_ACCESS_CONTROL_REQUEST_METHOD="GET",
            HTTP_ACCESS_CONTROL_REQUEST_HEADERS="authorization",
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response.headers["Access-Control-Allow-Origin"],
            "http://localhost:43210",
        )

        rechazado = self.client.options(
            "/api/equipos/",
            HTTP_ORIGIN="http://localhost.ataque.example:43210",
            HTTP_ACCESS_CONTROL_REQUEST_METHOD="GET",
        )
        self.assertNotIn("Access-Control-Allow-Origin", rechazado.headers)

    @override_settings(
        ALLOWED_HOSTS=["testserver"],
        CORS_ALLOWED_ORIGINS=["https://flutter.example"],
        CORS_ALLOW_CREDENTIALS=False,
        CORS_URLS_REGEX=r"^/api/.*$",
    )
    def test_preflight_rechaza_un_origen_no_autorizado(self):
        response = self.client.options(
            "/api/equipos/",
            HTTP_ORIGIN="https://otro.example",
            HTTP_ACCESS_CONTROL_REQUEST_METHOD="GET",
        )

        self.assertEqual(response.status_code, 200)
        self.assertNotIn("Access-Control-Allow-Origin", response.headers)
