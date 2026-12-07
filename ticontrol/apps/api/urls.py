from django.urls import include, path

from . import views
from .jwt_auth import TokenBlacklistView, TokenObtainPairView, TokenRefreshView

app_name = "api"

urlpatterns = [
    path("auth/csrf/", views.csrf_api, name="auth-csrf"),
    path("auth/login/", views.login_api, name="auth-login"),
    path("auth/me/", views.me_api, name="auth-me"),
    path("auth/logout/", views.logout_api, name="auth-logout"),
    path("auth/password/", views.cambiar_password_api, name="auth-password"),
    path("auth/token/", TokenObtainPairView.as_view(), name="auth-token"),
    path(
        "auth/token/refresh/",
        TokenRefreshView.as_view(),
        name="auth-token-refresh",
    ),
    path(
        "auth/token/blacklist/",
        TokenBlacklistView.as_view(),
        name="auth-token-blacklist",
    ),
    path("facultades/", views.facultades_api, name="facultades"),
    path(
        "facultades/<int:pk>/",
        views.facultad_detalle_api,
        name="facultad-detalle",
    ),
    path("tecnicos/", views.tecnicos_api, name="tecnicos"),
    path("equipos/", views.equipos_api, name="equipos"),
    path(
        "equipos/disponibles/",
        views.equipos_disponibles_api,
        name="equipos-disponibles",
    ),
    path("equipos/<str:codigo>/", views.equipo_detalle_api, name="equipo-detalle"),
    path("escaner/<str:codigo>/", views.escaner_api, name="escaner"),
    path("usuarios/", views.usuarios_api, name="usuarios"),
    path(
        "usuarios/<str:username>/",
        views.usuario_detalle_api,
        name="usuario-detalle",
    ),
    path("asignaciones/", views.asignaciones_api, name="asignaciones"),
    path(
        "asignaciones/<int:pk>/devolver/",
        views.devolver_asignacion_api,
        name="asignacion-devolver",
    ),
    path(
        "asignaciones/<int:pk>/",
        views.asignacion_detalle_api,
        name="asignacion-detalle",
    ),
    path("mantenimientos/", views.mantenimientos_api, name="mantenimientos"),
    path(
        "mantenimientos/<int:pk>/",
        views.mantenimiento_detalle_api,
        name="mantenimiento-detalle",
    ),
    path("mis-equipos/", views.mis_equipos_api, name="mis-equipos"),
    path("solicitudes/", views.solicitudes_api, name="solicitudes"),
    path(
        "solicitudes/<int:pk>/",
        views.solicitud_detalle_api,
        name="solicitud-detalle",
    ),
    path(
        "estadisticas/facultades/",
        views.estadisticas_facultades_api,
        name="estadisticas-facultades",
    ),
    path("estadisticas/", views.estadisticas_api, name="estadisticas"),
    path("perfil/", views.perfil_api, name="perfil"),
    path("auditoria/", include("apps.auditoria.urls")),
    path("auditoria/", views.auditoria_api, name="auditoria"),
]
