"""Contexto de cliente reutilizado por los servicios de auditoría."""

import logging

from .device import datos_cliente

logger = logging.getLogger(__name__)


class AuditoriaContextMiddleware:
    """Adjunta los datos detectados del cliente sin tocar la base de datos."""

    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        try:
            request.audit_client = datos_cliente(request)
        except Exception:
            logger.exception("No fue posible preparar el contexto de auditoría.")
            request.audit_client = {}
        return self.get_response(request)
