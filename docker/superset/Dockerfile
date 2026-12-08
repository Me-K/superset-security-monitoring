FROM apache/superset:latest

USER root

RUN uv pip install --python /app/.venv/bin/python \
    psycopg2-binary \
    opentelemetry-distro \
    opentelemetry-exporter-otlp \
    opentelemetry-instrumentation-flask \
    opentelemetry-instrumentation-requests \
    opentelemetry-instrumentation-sqlalchemy \
    opentelemetry-instrumentation-redis \
    opentelemetry-instrumentation-psycopg2

RUN mkdir -p /app/pythonpath /var/log/superset && \
    chown -R superset:superset /app/pythonpath /var/log/superset

COPY docker/superset/superset_config.py /app/pythonpath/superset_config.py
COPY docker/superset/start_superset.sh /app/start_superset.sh

RUN chmod +x /app/start_superset.sh

USER superset
