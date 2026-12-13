"""Configuración de Django para Control TI."""
import os
import sys
from datetime import timedelta
from pathlib import Path

import dj_database_url
from corsheaders.defaults import default_headers
from django.core.exceptions import ImproperlyConfigured, ValidationError
from django.core.validators import URLValidator
from dotenv import load_dotenv

BASE_DIR = Path(__file__).resolve().parent.parent
load_dotenv(BASE_DIR / ".env")


def env_bool(name: str, default: bool = False) -> bool:
    value = os.getenv(name)
    if value is None:
        return default
    return value.strip().lower() in {"1", "true", "yes", "on"}


def env_int(name: str, default: int) -> int:
    value = os.getenv(name)
    if value is None:
        return default
    return int(value)


def env_list(name: str, default: str = "") -> list[str]:
    raw = os.getenv(name, default)
    return [item.strip() for item in raw.split(",") if item.strip()]


SECRET_KEY = os.getenv(
    "DJANGO_SECRET_KEY",
    "dev-insecure-cambia-esta-clave-antes-de-publicar",
)
DEBUG = env_bool("DJANGO_DEBUG", True)
TESTING = env_bool("DJANGO_TESTING", "test" in sys.argv[1:])
RENDER_EXTERNAL_HOSTNAME = os.getenv("RENDER_EXTERNAL_HOSTNAME", "").strip()

ALLOWED_HOSTS = env_list("DJANGO_ALLOWED_HOSTS", "localhost,127.0.0.1")
if RENDER_EXTERNAL_HOSTNAME and RENDER_EXTERNAL_HOSTNAME not in ALLOWED_HOSTS:
    ALLOWED_HOSTS.append(RENDER_EXTERNAL_HOSTNAME)

CSRF_TRUSTED_ORIGINS = env_list("DJANGO_CSRF_TRUSTED_ORIGINS")
if RENDER_EXTERNAL_HOSTNAME:
    render_origin = f"https://{RENDER_EXTERNAL_HOSTNAME}"
    if render_origin not in CSRF_TRUSTED_ORIGINS:
        CSRF_TRUSTED_ORIGINS.append(render_origin)

CORS_ALLOWED_ORIGINS = env_list("DJANGO_CORS_ALLOWED_ORIGINS")
CORS_ALLOWED_ORIGIN_REGEXES = (
    [r"^http://(?:localhost|127\.0\.0\.1):\d+$"] if DEBUG else []
)
if "*" in CORS_ALLOWED_ORIGINS:
    raise ImproperlyConfigured(
        "DJANGO_CORS_ALLOWED_ORIGINS debe listar orígenes explícitos."
    )
CORS_ALLOW_CREDENTIALS = False
CORS_URLS_REGEX = r"^/api/.*$"
CORS_ALLOW_HEADERS = (
    *default_headers,
    "x-client",
    "x-client-platform",
    "x-client-version",
    "x-device-name",
    "x-device-os",
)

# Solo se confía en X-Forwarded-For cuando el despliegue lo indica. En Render
# la variable RENDER_EXTERNAL_HOSTNAME ya activa esta confianza.
TRUST_X_FORWARDED_FOR = env_bool(
    "TRUST_X_FORWARDED_FOR", bool(RENDER_EXTERNAL_HOSTNAME)
)
AUDITORIA_RETENCION_DIAS = env_int("AUDITORIA_RETENCION_DIAS", 180)
AUDITORIA_REGISTRAR_LECTURAS = env_bool("AUDITORIA_REGISTRAR_LECTURAS", False)

if not DEBUG:
    if (
        len(SECRET_KEY) < 50
        or SECRET_KEY.startswith("dev-insecure")
        or SECRET_KEY in {"cambia-esta-clave-por-una-aleatoria"}
    ):
        raise ImproperlyConfigured(
            "Define un DJANGO_SECRET_KEY aleatorio de al menos 50 caracteres "
            "antes de ejecutar con DEBUG=False."
        )
    if not ALLOWED_HOSTS or "*" in ALLOWED_HOSTS:
        raise ImproperlyConfigured(
            "DJANGO_ALLOWED_HOSTS debe listar dominios explícitos en producción."
        )
    if not CSRF_TRUSTED_ORIGINS:
        raise ImproperlyConfigured(
            "Define DJANGO_CSRF_TRUSTED_ORIGINS antes de ejecutar con DEBUG=False."
        )
    if any(
        not origin.startswith("https://") or "*" in origin
        for origin in CSRF_TRUSTED_ORIGINS
    ):
        raise ImproperlyConfigured(
            "DJANGO_CSRF_TRUSTED_ORIGINS debe usar orígenes HTTPS explícitos."
        )

SERVE_API_DOCS = env_bool("DJANGO_SERVE_API_DOCS", DEBUG)
ANDROID_APK_URL = os.getenv(
    "DJANGO_ANDROID_APK_URL",
    (
        "https://github.com/miltondavidchapy159632-crypto/Escaner_Unp/"
        "releases/download/v3.0.0-demo.1/Control-TI-UNP-3.0.0-demo.apk"
        if RENDER_EXTERNAL_HOSTNAME == "ticontrol.onrender.com"
        else ""
    ),
).strip()
if ANDROID_APK_URL:
    try:
        URLValidator(schemes=["https"])(ANDROID_APK_URL)
    except ValidationError as exc:
        raise ImproperlyConfigured(
            "DJANGO_ANDROID_APK_URL debe ser una URL HTTPS válida."
        ) from exc

INSTALLED_APPS = [
    "django.contrib.admin",
    "django.contrib.auth",
    "django.contrib.contenttypes",
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",
    "rest_framework",
    "rest_framework_simplejwt.token_blacklist",
    "corsheaders",
    "drf_spectacular",
    "drf_spectacular_sidecar",
    "apps.core",
    "apps.usuarios",
    "apps.auditoria",
    "apps.inventario",
    "apps.asignaciones",
    "apps.mantenimiento",
    "apps.api",
]

MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    "corsheaders.middleware.CorsMiddleware",
    "django.contrib.sessions.middleware.SessionMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.contrib.auth.middleware.AuthenticationMiddleware",
    "apps.auditoria.middleware.AuditoriaContextMiddleware",
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]
if not DEBUG:
    # WhiteNoise sirve los estáticos recolectados desde el mismo proceso que
    # Gunicorn; en desarrollo runserver conserva su servidor habitual.
    MIDDLEWARE.insert(1, "whitenoise.middleware.WhiteNoiseMiddleware")

ROOT_URLCONF = "config.urls"

TEMPLATES = [
    {
        "BACKEND": "django.template.backends.django.DjangoTemplates",
        "DIRS": [BASE_DIR / "templates"],
        "APP_DIRS": True,
        "OPTIONS": {
            "context_processors": [
                "django.template.context_processors.request",
                "django.contrib.auth.context_processors.auth",
                "django.contrib.messages.context_processors.messages",
                "apps.core.context_processors.ti_user",
            ],
        },
    },
]

WSGI_APPLICATION = "config.wsgi.application"
ASGI_APPLICATION = "config.asgi.application"

REST_FRAMEWORK = {
    "DEFAULT_AUTHENTICATION_CLASSES": [
        "apps.api.authentication.SessionAuthentication401",
        "apps.auditoria.authentication.AuditoriaJWTAuthentication",
    ],
    "DEFAULT_PERMISSION_CLASSES": [
        "rest_framework.permissions.IsAuthenticated",
    ],
    "DEFAULT_THROTTLE_RATES": {
        "auth_token": "10/minute",
        "auth_token_refresh": "30/minute",
        "auth_token_blacklist": "30/minute",
    },
    "DEFAULT_RENDERER_CLASSES": [
        "rest_framework.renderers.JSONRenderer",
        *(
            ["rest_framework.renderers.BrowsableAPIRenderer"]
            if DEBUG
            else []
        ),
    ],
    "DEFAULT_SCHEMA_CLASS": "drf_spectacular.openapi.AutoSchema",
}

SIMPLE_JWT = {
    "ACCESS_TOKEN_LIFETIME": timedelta(minutes=20),
    "REFRESH_TOKEN_LIFETIME": timedelta(days=7),
    "ROTATE_REFRESH_TOKENS": True,
    "BLACKLIST_AFTER_ROTATION": True,
    "UPDATE_LAST_LOGIN": True,
    "AUTH_HEADER_TYPES": ("Bearer",),
    "CHECK_REVOKE_TOKEN": True,
    "REVOKE_TOKEN_CLAIM": "hash_password",
}

SPECTACULAR_SETTINGS = {
    "TITLE": "Control TI API",
    "DESCRIPTION": (
        "API del Sistema de Control de Equipos Informáticos. La web usa "
        "sesión de Django y CSRF; Flutter usa JWT con Authorization: Bearer. "
        "Los listados admiten paginación y filtros opt-in."
    ),
    "VERSION": "3.0.0",
    "SERVE_INCLUDE_SCHEMA": False,
    "SWAGGER_UI_DIST": "SIDECAR",
    "SWAGGER_UI_FAVICON_HREF": "SIDECAR",
    "REDOC_DIST": "SIDECAR",
}

DATABASES = {
    "default": {
        "ENGINE": "django.db.backends.postgresql",
        "NAME": os.getenv("POSTGRES_DB", "ticontrol"),
        "USER": os.getenv("POSTGRES_USER", "ticontrol"),
        "PASSWORD": os.getenv("POSTGRES_PASSWORD", "ticontrol_dev"),
        "HOST": os.getenv("POSTGRES_HOST", "127.0.0.1"),
        "PORT": os.getenv("POSTGRES_PORT", "5432"),
        "CONN_MAX_AGE": env_int("POSTGRES_CONN_MAX_AGE", 60),
        "CONN_HEALTH_CHECKS": True,
        "OPTIONS": {
            "connect_timeout": env_int("POSTGRES_CONNECT_TIMEOUT", 5),
        },
    }
}

DATABASE_URL = os.getenv("DATABASE_URL", "").strip()
if DATABASE_URL:
    if DATABASE_URL.startswith("sqlite:///"):
        # Las rutas relativas de SQLite dependen del directorio de trabajo;
        # anclarlas a BASE_DIR evita bases distintas según desde dónde se
        # arranque (manage.py, Playwright, Gunicorn…).
        ruta = DATABASE_URL[len("sqlite:///") :]
        if ruta and not os.path.isabs(ruta):
            DATABASE_URL = f"sqlite:///{BASE_DIR / ruta}"
    DATABASES["default"] = dj_database_url.parse(
        DATABASE_URL,
        conn_max_age=env_int("POSTGRES_CONN_MAX_AGE", 60),
        conn_health_checks=True,
    )
if "postgresql" in DATABASES["default"].get("ENGINE", ""):
    DATABASES["default"].setdefault("OPTIONS", {}).setdefault(
        "connect_timeout", env_int("POSTGRES_CONNECT_TIMEOUT", 5)
    )

AUTH_USER_MODEL = "usuarios.Usuario"

AUTH_PASSWORD_VALIDATORS = [
    {"NAME": "django.contrib.auth.password_validation.UserAttributeSimilarityValidator"},
    {"NAME": "django.contrib.auth.password_validation.MinimumLengthValidator"},
    {"NAME": "django.contrib.auth.password_validation.CommonPasswordValidator"},
    {"NAME": "django.contrib.auth.password_validation.NumericPasswordValidator"},
]

LANGUAGE_CODE = "es-co"
TIME_ZONE = "America/Bogota"
USE_I18N = True
USE_TZ = True

STATIC_URL = "/static/"
STATIC_ROOT = BASE_DIR / "staticfiles"
STATICFILES_DIRS = [BASE_DIR / "static"]
MEDIA_URL = "/media/"
MEDIA_ROOT = BASE_DIR / "media"
if not DEBUG:
    STORAGES = {
        "default": {
            "BACKEND": "django.core.files.storage.FileSystemStorage",
        },
        "staticfiles": {
            "BACKEND": "whitenoise.storage.CompressedStaticFilesStorage",
        },
    }

DEFAULT_AUTO_FIELD = "django.db.models.BigAutoField"

LOGIN_URL = "/"
LOGIN_REDIRECT_URL = "/panel.html"
LOGOUT_REDIRECT_URL = "/"

SESSION_COOKIE_HTTPONLY = True
SESSION_COOKIE_SAMESITE = "Lax"
CSRF_COOKIE_SAMESITE = "Lax"
CSRF_COOKIE_HTTPONLY = False
X_FRAME_OPTIONS = "DENY"

# Render termina TLS en su proxy; Django confía en la cabecera del proxy y
# fuerza HTTPS, cookies Secure y HSTS en producción.
SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")
USE_X_FORWARDED_HOST = True
SECURE_SSL_REDIRECT = env_bool("DJANGO_SECURE_SSL_REDIRECT", not DEBUG)
SECURE_REDIRECT_EXEMPT = [r"^health/$"]
SECURE_COOKIES = env_bool("DJANGO_SECURE_COOKIES", not DEBUG)
SESSION_COOKIE_SECURE = SECURE_COOKIES
CSRF_COOKIE_SECURE = SECURE_COOKIES
SECURE_HSTS_SECONDS = env_int(
    "DJANGO_SECURE_HSTS_SECONDS",
    0 if DEBUG else 31_536_000,
)
SECURE_HSTS_INCLUDE_SUBDOMAINS = env_bool(
    "DJANGO_SECURE_HSTS_INCLUDE_SUBDOMAINS",
    not DEBUG,
)
SECURE_HSTS_PRELOAD = env_bool("DJANGO_SECURE_HSTS_PRELOAD", not DEBUG)
SECURE_CONTENT_TYPE_NOSNIFF = True
SECURE_REFERRER_POLICY = "same-origin"

if not DEBUG:
    if not SECURE_SSL_REDIRECT or not SECURE_COOKIES:
        raise ImproperlyConfigured(
            "Producción requiere SECURE_SSL_REDIRECT y cookies Secure."
        )
    if SECURE_HSTS_SECONDS < 31_536_000:
        raise ImproperlyConfigured(
            "Producción requiere SECURE_HSTS_SECONDS de al menos un año."
        )
