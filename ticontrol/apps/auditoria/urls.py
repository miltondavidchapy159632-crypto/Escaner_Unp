from django.urls import path

from . import views

urlpatterns = [
    path("usuarios/", views.usuarios_api, name="auditoria-usuarios"),
    path(
        "usuarios/<str:username>/",
        views.usuario_detalle_api,
        name="auditoria-usuario-detalle",
    ),
    path(
        "usuarios/<str:username>/sesiones/",
        views.sesiones_api,
        name="auditoria-usuario-sesiones",
    ),
    path(
        "usuarios/<str:username>/actividad/",
        views.actividad_api,
        name="auditoria-usuario-actividad",
    ),
]
