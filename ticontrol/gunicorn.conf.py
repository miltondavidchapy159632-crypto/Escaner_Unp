"""Configuración de Gunicorn para Render y ejecución local en contenedor.

Render inyecta PORT y puede ajustar WEB_CONCURRENCY. Los valores por defecto
están pensados para una demo pequeña con PostgreSQL en el plan gratuito.
"""
import os

bind = f"0.0.0.0:{os.getenv('PORT', '8000')}"
workers = int(os.getenv("WEB_CONCURRENCY", "2"))
timeout = int(os.getenv("GUNICORN_TIMEOUT", "60"))
graceful_timeout = 30
keepalive = 5
max_requests = 1000
max_requests_jitter = 100
accesslog = "-"
errorlog = "-"
loglevel = os.getenv("GUNICORN_LOG_LEVEL", "info")
# Gunicorn 26 crea un socket de control de solo lectura que no necesitamos.
# Desactivarlo evita intentar escribir en /app, que es de solo lectura para el
# usuario sin privilegios.
control_socket_disable = True
