# Imagen de producción: Gunicorn + WhiteNoise, usuario sin privilegios.
FROM python:3.13-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    DJANGO_DEBUG=False

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

RUN groupadd --system ticontrol \
    && useradd --system --gid ticontrol --home-dir /app --shell /usr/sbin/nologin ticontrol \
    && mkdir -p staticfiles \
    && chown ticontrol:ticontrol staticfiles

COPY --chown=ticontrol:ticontrol . .
USER ticontrol

# Los estáticos deben existir en la imagen; WhiteNoise los sirve comprimidos.
RUN DJANGO_SECRET_KEY=collectstatic-build-only \
    python manage.py collectstatic --noinput

EXPOSE 8000

CMD ["gunicorn", "--config", "gunicorn.conf.py", "config.wsgi:application"]
