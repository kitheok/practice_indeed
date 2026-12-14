
#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

echo "[1/5] Подготовка сервера и установка Docker"
bash bootstrap.sh

echo "[2/5] Настройка переменных окружения"
umask 077

if [[ ! -e .env ]]; then
    (
        tmp=$(mktemp .env.XXXXXX)
        trap 'rm -f "$tmp"' EXIT

        cp .env.example "$tmp"

        for key in \
            POSTGRES_PASSWORD \
            APP_DB_PASSWORD \
            PGADMIN_DEFAULT_PASSWORD \
            GRAFANA_ADMIN_PASSWORD \
            MONITOR_DB_PASSWORD
        do
            value=$(openssl rand -hex 24)
            sed -i "s/^${key}=.*/${key}=${value}/" "$tmp"
        done

        mv "$tmp" .env
    )

    echo "Файл .env создан."
    echo "Случайные пароли успешно сгенерированы."
else
    echo "Файл .env уже существует."
    echo "Текущие настройки и пароли сохранены."
fi

chmod 600 .env
#проверка обязательных переменных окружения
for key in POSTGRES_PASSWORD APP_DB_PASSWORD PGADMIN_DEFAULT_PASSWORD; do
    if ! grep -q "^${key}=." .env; then
        echo "Ошибка: не задана обязательная переменная $key" >&2
        exit 1
    fi
done

echo "[3/5] Создание центра сертификации и TLS-сертификатов"
bash scripts/generate-certs.sh

echo "[4/5] Настройка системы мониторинга"
bash scripts/prepare-monitoring.sh

echo "[5/5] Проверка конфигурации и запуск контейнеров"

sudo docker compose config --quiet
sudo docker compose up -d --wait

echo "Текущее состояние контейнеров:"
sudo docker compose ps

echo
echo "Адреса веб-сервисов:"
echo "Vaultwarden: https://localhost:8443/"
echo "pgAdmin:     https://localhost:8443/pgadmin/"
echo "Grafana:     https://localhost:8443/grafana/"
echo
echo "Учётные данные сохранены в файле .env."
echo "Для работы с HTTPS добавьте сертификат certs/ca.crt"
echo "в список доверенных сертификатов клиентского устройства."

