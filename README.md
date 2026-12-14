# practice_indeed

Проект производственной практики по автоматизированному развёртыванию веб-приложения Vaultwarden, базы данных PostgreSQL и системы мониторинга Prometheus + Grafana. Подготовка сервера выполняется с помощью Ansible, сервисы запускаются в Docker Compose, доступ к веб-интерфейсам осуществляется через Nginx по HTTPS.

## 1. Подготовка окружения

Для установки необходима чистая Ubuntu Server 24.04 LTS, пользователь с правами `sudo`, доступ в Интернет и свободный порт 443. Рекомендуемые ресурсы виртуальной машины: 2 ядра, 4 ГБ ОЗУ, 25 ГБ диска (ориентировочные требования).

Docker, Docker Compose, Ansible и OpenSSL заранее устанавливать не нужно.

### Если используется VirtualBox

Создайте виртуальную машину, установите Ubuntu Server 24.04 LTS и создайте пользователя с правами `sudo`. В настройках сети выберите NAT.

Если SSH-сервер не был установлен вместе с Ubuntu, выполните в консоли виртуальной машины:

```bash
sudo apt-get update
sudo apt-get install -y openssh-server
sudo systemctl enable --now ssh
```

В VirtualBox откройте «Настройки → Сеть → Адаптер 1 → Дополнительно → Проброс портов» и добавьте два правила:

| Имя | Протокол | IP хоста | Порт хоста | IP гостя | Порт гостя |
| --- | --- | --- | --- | --- | --- |
| SSH | TCP | 127.0.0.1 | 2222 | 10.0.2.15 | 22 |
| HTTPS | TCP | 127.0.0.1 | 8443 | 10.0.2.15 | 443 |

Если IP виртуальной машины отличается от `10.0.2.15`, укажите её фактический адрес. В стандартной конфигурации NAT поле IP гостя также можно оставить пустым.

Для подключения с основного компьютера выполните:

```bash
ssh -p 2222 USER@127.0.0.1
```

Вместо `USER` укажите имя своего пользователя Ubuntu. Введите пароль от Ubuntu.

### Если используется отдельный сервер

Подключитесь к нему через SSH. Для доступа к веб-интерфейсам откройте отдельный терминал на клиентском компьютере и запустите туннель:

```bash
ssh -N -o ExitOnForwardFailure=yes -L 127.0.0.1:8443:127.0.0.1:443 USER@SERVER_IP
```

Замените `USER` и `SERVER_IP` своими значениями. Оставьте терминал с туннелем открытым. Этот способ заменяет проброс HTTPS-порта VirtualBox; одновременно использовать оба способа на порту 8443 не нужно.

Проект рассчитан на локальный учебный доступ через `https://localhost:8443`. Публикация на произвольном домене или IP потребует изменения внешнего URL и TLS-настроек и не входит в стандартный сценарий.

## 2. Развёртывание проекта

Следующие команды выполняются в Ubuntu:

```bash
sudo apt-get update
sudo apt-get install -y git
cd ~
git clone https://github.com/kitheok/practice_indeed.git
cd practice_indeed
bash deploy.sh
```

При запросе `BECOME password` введите пароль своего пользователя Ubuntu с правами `sudo`.

Сценарий автоматически устанавливает необходимые компоненты, создаёт `.env` со случайными паролями, генерирует сертификаты, подготавливает PostgreSQL и мониторинг, запускает все сервисы. Редактировать конфигурационные файлы вручную не требуется.

Проверьте результат:

```bash
sudo docker compose ps
curl --cacert certs/ca.crt https://localhost/healthz
```

Должны работать все девять контейнеров. PostgreSQL и Vaultwarden должны иметь статус `healthy`, остальные — `Up` (running). Команда `curl` должна вернуть `ok`.

## 3. Настройка HTTPS на клиентском компьютере

Сертификаты создаются автоматически. Чтобы браузер доверял HTTPS, скопируйте только публичный сертификат центра сертификации `certs/ca.crt` на компьютер, с которого будете открывать сервисы.

При использовании VirtualBox выполните в терминале основного компьютера:

```bash
scp -P 2222 USER@127.0.0.1:~/practice_indeed/certs/ca.crt ./practice-ca.crt
```

При использовании отдельного сервера:

```bash
scp USER@SERVER_IP:~/practice_indeed/certs/ca.crt ./practice-ca.crt
```

Сравните отпечаток сертификата на Ubuntu и клиентском компьютере (если на клиенте доступен OpenSSL):

```bash
# На Ubuntu, в каталоге проекта
openssl x509 -in certs/ca.crt -noout -fingerprint -sha256
# На клиентском компьютере
openssl x509 -in practice-ca.crt -noout -fingerprint -sha256
```

Отпечатки должны совпасть. Добавьте проверенный сертификат в доверенные корневые сертификаты клиентского устройства:

- macOS: откройте «Связка ключей», импортируйте `practice-ca.crt` и установите доверие для SSL.
- Ubuntu: выполните `sudo cp practice-ca.crt /usr/local/share/ca-certificates/practice-indeed.crt`, затем `sudo update-ca-certificates`.
- Windows: импортируйте `practice-ca.crt` в хранилище «Доверенные корневые центры сертификации» для текущего пользователя.

При необходимости перезапустите браузер. Некоторые браузеры используют собственное хранилище сертификатов.

Проверка с клиентского компьютера:

```bash
curl --cacert practice-ca.crt https://localhost:8443/healthz
```

Ожидаемый результат – `ok`. Не копируйте на клиент закрытые ключи `ca.key` и `server.key`. После окончания работы с учебным стендом его CA можно удалить из доверенных сертификатов.

## 4. Вход в сервисы и проверка работы

Пароли pgAdmin, PostgreSQL и Grafana генерируются при первом запуске `deploy.sh` и сохраняются в файле `.env`. У каждого нового развёртывания свои пароли.

Все команды получения паролей ниже выполняются в терминале Ubuntu, в каталоге проекта:

```bash
cd ~/practice_indeed
```

Команды `grep` выводят строки вида `НАЗВАНИЕ_ПЕРЕМЕННОЙ=значение`. Для входа копируйте только значение после знака `=`. Не публикуйте пароли, не выводите их при демонстрации экрана и не добавляйте `.env` в Git.

### 4.1. Vaultwarden

Адрес: [https://localhost:8443/](https://localhost:8443/)

1. Откройте страницу и зарегистрируйте новую учётную запись.
2. Войдите с указанными при регистрации почтой и паролем.
3. Создайте тестовую запись в хранилище, например `Test service`.
4. Убедитесь, что запись появилась в списке.

Учётная запись Vaultwarden создаётся пользователем, а не скриптом. Пароль от неё не хранится в `.env`. Используйте вымышленные данные для проверки.

### 4.2. pgAdmin

Адрес: [https://localhost:8443/pgadmin/](https://localhost:8443/pgadmin/)

Для получения логина и пароля выполните на Ubuntu:

```bash
grep '^PGADMIN_DEFAULT_EMAIL=' .env
grep '^PGADMIN_DEFAULT_PASSWORD=' .env
```

Логин по умолчанию — `admin@example.com`. Пароль — значение `PGADMIN_DEFAULT_PASSWORD`.

Введите полученные данные на странице входа в pgAdmin.

### 4.3. Подключение pgAdmin к PostgreSQL

Пароль PostgreSQL отличается от пароля для входа в pgAdmin. Получите параметры подключения в терминале Ubuntu:

```bash
grep '^POSTGRES_USER=' .env
grep '^POSTGRES_PASSWORD=' .env
grep '^POSTGRES_DB=' .env
```

В pgAdmin нажмите правой кнопкой мыши на `Servers → Register → Server`. Заполните поля:

| Вкладка | Поле | Значение |
| --- | --- | --- |
| General | Name | `Vaultwarden DB` |
| Connection | Host name/address | `postgres` |
| Connection | Port | `5432` |
| Connection | Maintenance database | `postgres` |
| Connection | Username | Значение `POSTGRES_USER` (по умолчанию `postgres`) |
| Connection | Password | Значение `POSTGRES_PASSWORD` |

Нажмите `Save`. Откройте `Servers → Vaultwarden DB → Databases → vaultwarden → Schemas → public → Tables`. Здесь должны отображаться таблицы приложения.

Имя `postgres` используется вместо `localhost`, поскольку pgAdmin подключается к другому контейнеру по имени сервиса внутри сети Docker.

Для дополнительной проверки можно открыть Query Tool для базы `vaultwarden` и выполнить:

```sql
SELECT current_database(), current_user;
SELECT tablename FROM pg_tables WHERE schemaname = 'public';
```

### 4.4. Grafana

Адрес: [https://localhost:8443/grafana/](https://localhost:8443/grafana/)

Логин: `admin`.

Для получения пароля выполните на Ubuntu:

```bash
grep '^GRAFANA_ADMIN_PASSWORD=' .env
```

После входа откройте `Dashboards → DevOps Practice → Мониторинг DevOps Practice`. На дашборде должны отображаться показатели Nginx, Vaultwarden и PostgreSQL. Источник данных Prometheus и дашборд настраиваются автоматически.

> Пароли из `.env` соответствуют первоначальной настройке сервисов. Если после установки пароль был изменён через интерфейс сервиса или средствами PostgreSQL, используйте новый пароль. Не удаляйте `.env` и не генерируйте новые пароли поверх существующих данных.

## 5. Проверка мониторинга и сохранности данных

### Мониторинг

Prometheus собирает метрики каждые 15 секунд и хранит их 7 дней. Grafana получает данные через внутренний адрес `http://prometheus:9090`.

| Метрика | Что проверяет |
| --- | --- |
| `up` | Доступность источников метрик для Prometheus |
| `probe_success{job="nginx_https"}` | Доступность HTTPS Nginx и проверку TLS |
| `probe_success{job="vaultwarden"}` | Доступность Vaultwarden |
| `pg_up` | Доступность PostgreSQL |
| `nginx_up` | Доступность статистики Nginx |
| `rate(nginx_http_requests_total[2m])` | Частоту запросов к Nginx |
| `nginx_connections_active` | Активные соединения Nginx |
| `probe_duration_seconds` | Продолжительность проверок доступности |
| `pg_stat_database_numbackends` | Подключения к PostgreSQL |

Также в Grafana отображается интенсивность транзакций PostgreSQL на основе счётчиков `pg_stat_database_xact_commit` и `pg_stat_database_xact_rollback`.

Для метрик доступности `1` означает успешную проверку, `0` — неудачную. `NO DATA` означает отсутствие данных. Метрика `up` не доказывает доступность самого приложения, поэтому необходимо смотреть и остальные показатели.

Проверка через API Prometheus из Ubuntu:

```bash
for metric in up probe_success pg_up nginx_up; do
    echo "$metric"
    sudo docker compose exec -T prometheus wget -qO- "http://127.0.0.1:9090/api/v1/query?query=$metric"
    echo
done
```

Ожидаются ответы со статусом `success`, непустыми результатами и значениями `1`. После запуска метрики могут появиться не сразу.

Для проверки обнаружения сбоя на учебном стенде можно временно остановить приложение:

```bash
sudo docker compose stop vaultwarden
```

После нескольких циклов опроса Grafana должна показать недоступность Vaultwarden. Восстановите сервис:

```bash
sudo docker compose up -d --wait vaultwarden
```

Проверьте возвращение показателя в состояние UP. Автоматические уведомления о сбоях не настроены, состояние отображается на дашборде.

### Сохранность данных

Создайте тестовую запись в Vaultwarden, затем выполните:

```bash
sudo docker compose restart
sudo docker compose ps
```

После запуска и проверки состояния контейнеров снова откройте Vaultwarden. Созданная запись должна сохраниться.

Для PostgreSQL, pgAdmin, Vaultwarden, Prometheus и Grafana используются именованные Docker Volumes. Команда `sudo docker compose down` удаляет контейнеры и сеть, но сохраняет именованные тома.

**Не выполняйте `sudo docker compose down -v`, если необходимо сохранить данные:** эта команда удаляет тома проекта.

## 6. Архитектура и автоматизация

```mermaid
flowchart TD
    U[Пользователь] -->|HTTPS| N[Nginx]
    N --> V[Vaultwarden]
    N --> A[pgAdmin]
    N --> G[Grafana]
    V --> D[(PostgreSQL)]
    A --> D
    G --> P[Prometheus]
    P --> NE[Nginx Exporter]
    P --> PE[PostgreSQL Exporter]
    P --> BE[Blackbox Exporter]
    NE -->|stub_status| N
    PE --> D
    BE -->|HTTPS /healthz| N
    BE -->|HTTP /alive| V
```

| Компонент | Назначение |
| --- | --- |
| Nginx | Обратный прокси, HTTPS и маршрутизация запросов |
| Vaultwarden | Веб-приложение для хранения учётных данных |
| PostgreSQL | База данных приложения |
| pgAdmin | Управление PostgreSQL через веб-интерфейс |
| Prometheus | Сбор и хранение метрик |
| Grafana | Отображение метрик на дашборде |
| Nginx Exporter | Сбор статистики Nginx через `stub_status` |
| PostgreSQL Exporter | Сбор статистики PostgreSQL |
| Blackbox Exporter | Проверка HTTP/HTTPS-доступности Vaultwarden и Nginx |

Все девять контейнеров взаимодействуют во внутренней сети Docker. Наружу публикуется только HTTPS-порт Nginx (443); HTTP-порт 80 на хосте не опубликован. Для администрирования сервера может использоваться SSH (22). Остальные порты являются внутренними: Vaultwarden и pgAdmin — 80, PostgreSQL — 5432, Grafana — 3000, Prometheus — 9090, Nginx `stub_status` — 8080, экспортёры — 9113, 9187 и 9115 соответственно.

В PostgreSQL используются отдельные роли: `postgres` для администрирования, `vaultwarden` для приложения и `monitoring` с ролью `pg_monitor` для сбора статистики без административных прав.

### Основные файлы

| Файл | Назначение |
| --- | --- |
| `deploy.sh` | Единый сценарий развёртывания |
| `bootstrap.sh` | Установка Ansible и запуск плейбука |
| `ansible/install-docker.yml` | Проверка ОС, установка Docker и Compose, запуск Docker |
| `.env.example` | Шаблон переменных окружения |
| `scripts/generate-certs.sh` | Создание CA и серверного TLS-сертификата для localhost |
| `scripts/prepare-monitoring.sh` | Подготовка паролей и роли мониторинга |
| `compose.yaml` | Описание сервисов, зависимостей, сети по умолчанию и томов |
| `postgres/init/01-app-user.sh` | Создание пользователя приложения при первой инициализации PostgreSQL |
| `nginx/default.conf` | Маршрутизация запросов и выдача статистики Nginx |
| `prometheus/prometheus.yml` | Настройка сбора метрик |
| `prometheus/blackbox.yml` | Настройка проверок доступности |
| `grafana/provisioning/` | Автоматическая настройка источника данных и загрузка дашборда |
| `grafana/dashboards/practice.json` | Конфигурация дашборда |

Секреты и сертификаты создаются локально. Файл `.env` и каталог `certs/` исключены из Git через `.gitignore`. При повторном запуске `deploy.sh` существующий `.env` сохраняется, а тома не удаляются.

## 7. Устранение ошибок

Все команды этого раздела выполняются в Ubuntu, если не указано иное.

| Проблема | Что проверить |
| --- | --- |
| Контейнеры не запускаются | Состояние контейнеров, конфигурацию Compose и журналы |
| `ERR_CONNECTION_REFUSED` в браузере | Доступность Nginx внутри Ubuntu, проброс 8443 → 443 или SSH-туннель |
| Браузер не доверяет сертификату | Установлен ли CA текущего развёртывания и используется ли адрес `localhost` |
| pgAdmin не подключается к БД | Host `postgres`, порт 5432, логин и пароль PostgreSQL (раздел 4.3) |
| В Grafana отсутствуют метрики | Состояние Prometheus и экспортёров, источник данных и запросы из раздела 5 |
| Не скачиваются пакеты или репозиторий | Подключение к Интернету и DNS |

Основные команды диагностики:

```bash
sudo docker compose config --quiet
sudo docker compose ps -a
sudo docker compose logs --tail=50
```

Журнал конкретного сервиса (например, pgAdmin):

```bash
sudo docker compose logs --tail=50 pgadmin
```

Проверка HTTPS и сертификата:

```bash
curl --cacert certs/ca.crt https://localhost/healthz
openssl x509 -in certs/server.crt -noout -dates
openssl verify -purpose sslserver -verify_hostname localhost -CAfile certs/ca.crt certs/server.crt
```

После обновления сертификата необходимо перезапустить Nginx для его загрузки: `sudo docker compose restart nginx`.

Проверка DNS контейнера и работы PostgreSQL:

```bash
sudo docker compose exec pgadmin getent hosts postgres
sudo docker compose logs --tail=50 postgres pgadmin
```

Проверка мониторинга:

```bash
sudo docker compose logs --tail=50 prometheus blackbox-exporter nginx-exporter postgres-exporter grafana
```

Проверка доступа к репозиториям:

```bash
getent hosts github.com
getent hosts download.docker.com
```

Для клонирования публичного репозитория авторизация на GitHub не требуется. Не публикуйте журналы и конфигурацию, если они содержат секреты.

## 8. Итоговый чек-лист

- [ ] `deploy.sh` успешно выполняется на чистой Ubuntu 24.04 LTS.
- [ ] Все девять контейнеров запущены.
- [ ] PostgreSQL и Vaultwarden имеют статус `healthy`.
- [ ] HTTPS доступен с проверкой сертификата.
- [ ] В Vaultwarden создана учётная запись и тестовая запись.
- [ ] Через pgAdmin открывается база данных приложения.
- [ ] В Grafana отображаются метрики Nginx, Vaultwarden и PostgreSQL.
- [ ] Мониторинг обнаруживает временную недоступность сервиса и его восстановление.
- [ ] После перезапуска тестовая запись сохраняется.
- [ ] Развёртывание не требует ручного редактирования конфигурационных файлов.
