#!/usr/bin/env bash
set -euo pipefail

export SUPERSET_CONFIG_PATH="${SUPERSET_CONFIG_PATH:-/app/pythonpath/superset_config.py}"
export PYTHONPATH="${PYTHONPATH:-/app/pythonpath}"

workers="${SUPERSET_WORKERS:-2}"
threads="${SUPERSET_THREADS:-20}"
timeout="${SUPERSET_TIMEOUT:-120}"

touch /var/log/superset/app.log

exec /app/.venv/bin/opentelemetry-instrument \
  --traces_exporter otlp \
  --metrics_exporter none \
  --logs_exporter none \
  /app/.venv/bin/gunicorn \
  --bind 0.0.0.0:8088 \
  --workers "$workers" \
  --worker-class gthread \
  --threads "$threads" \
  --timeout "$timeout" \
  --access-logfile /var/log/superset/access.log \
  --error-logfile /var/log/superset/error.log \
  "superset.app:create_app()"
