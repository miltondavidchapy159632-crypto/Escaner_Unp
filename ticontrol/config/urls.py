from django.conf import settings
from django.conf.urls.static import static
from django.contrib import admin
from django.http import Http404
from django.urls import include, path
from drf_spectacular.views import (
    SpectacularAPIView,
    SpectacularRedocView,
    SpectacularSwaggerView,
)

from .views import (
    asignaciones_page,
    equipos_page,
    escaner_page,
    health,
    login_page,
    mantenimiento_page,
    panel_page,
)

admin.site.site_header = "Control TI"
admin.site.site_title = "Control TI"
admin.site.index_title = "Administración del sistema"


def documentacion_api(vista):
    def responder(request, *args, **kwargs):
        if not settings.SERVE_API_DOCS:
            raise Http404
        return vista(request, *args, **kwargs)

    return responder


urlpatterns = [
    path("", login_page, name="home"),
    path("index.html", login_page, name="login-page"),
    path("panel.html", panel_page, name="panel-page"),
    # Páginas legacy: redirigen a la pantalla única con su sección.
    path("equipos.html", equipos_page, name="equipos-page"),
    path("asignaciones.html", asignaciones_page, name="asignaciones-page"),
    path("mantenimiento.html", mantenimiento_page, name="mantenimiento-page"),
    path("escaner.html", escaner_page, name="escaner-page"),
    path("health/", health, name="health"),
    path(
        "api/schema/",
        documentacion_api(SpectacularAPIView.as_view()),
        name="api-schema",
    ),
    path(
        "api/docs/",
        documentacion_api(
            SpectacularSwaggerView.as_view(url_name="api-schema")
        ),
        name="api-docs",
    ),
    path(
        "api/redoc/",
        documentacion_api(
            SpectacularRedocView.as_view(url_name="api-schema")
        ),
        name="api-redoc",
    ),
    path("api/", include("apps.api.urls")),
    path("admin/", admin.site.urls),
]

if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
