#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -f .env ]] || { echo 'Missing .env; create deployment credentials first.' >&2; exit 1; }
[[ -s certs/ca.crt ]] || { echo 'Run scripts/generate-certs.sh first.' >&2; exit 1; }
umask 077
for key in GRAFANA_ADMIN_PASSWORD MONITOR_DB_PASSWORD; do
  if ! grep -q "^${key}=." .env; then
    value=$(openssl rand -hex 24)
    if grep -q "^${key}=" .env; then
      sed -i "s/^${key}=.*/${key}=${value}/" .env
    else
      printf '\n%s=%s\n' "$key" "$value" >> .env
    fi
  fi
done
chmod 600 .env
# Only the public CA certificate needs to be readable by the exporter.
chmod 644 certs/ca.crt
# The file is generated locally by our deployment scripts, with hex passwords.
MONITOR_DB_PASSWORD=$(sed -n 's/^MONITOR_DB_PASSWORD=//p' .env)
if (( EUID == 0 )); then DOCKER=(docker); else DOCKER=(sudo docker); fi
"${DOCKER[@]}" compose up -d --wait postgres
"${DOCKER[@]}" compose exec -T -e MONITOR_DB_PASSWORD="$MONITOR_DB_PASSWORD" postgres sh -c 'psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB"' <<'SQL'
\getenv monitor_password MONITOR_DB_PASSWORD
SELECT 'CREATE ROLE monitoring LOGIN' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'monitoring') \gexec
ALTER ROLE monitoring LOGIN PASSWORD :'monitor_password';
GRANT pg_monitor TO monitoring;
SELECT format('GRANT CONNECT ON DATABASE %I TO monitoring', current_database()) \gexec
SQL
printf 'Monitoring credentials and database role ready.\n'
