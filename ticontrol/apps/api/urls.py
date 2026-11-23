from django.urls import path

from . import views

app_name = "api"

urlpatterns = [
    path("auth/csrf/", views.csrf_api, name="auth-csrf"),
    path("auth/login/", views.login_api, name="auth-login"),
    path("auth/me/", views.me_api, name="auth-me"),
    path("auth/logout/", views.logout_api, name="auth-logout"),
    path("areas/", views.areas_api, name="areas"),
    path("empleados/", views.empleados_api, name="empleados"),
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
    path("estadisticas/", views.estadisticas_api, name="estadisticas"),
]
