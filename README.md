# Travel Planner · Локальная инфраструктура

Требуются Docker Compose v2 и Node.js для генерации случайных секретов. Клонируйте три приватных репозитория в одну папку.

```sh
git clone https://github.com/txshirx/travel-planner-backend.git
git clone https://github.com/txshirx/travel-planner-frontend.git
git clone https://github.com/txshirx/travel-planner-infra.git
cd travel-planner-infra
node scripts/init.mjs
docker compose up --build -d
docker compose ps -a
```

Скрипт создаёт .env один раз, существующий файл не заменяет. Откройте http://localhost:8080 и http://localhost:8080/api/v1/health/ready. Для Origin важен именно localhost. Nginx доступен только на loopback. migrate должен завершиться с кодом 0. Сессии и поездки хранятся в PostgreSQL, служебная очередь — в Redis. Логи через `docker compose logs backend dispatcher worker`. Остановка без удаления томов через `docker compose down`.

Это локальный профиль. Перед staging требуются домен, TLS, отдельные секреты, резервное копирование, мониторинг и политика релизов.

## Staging API · TF-3

Профиль рассчитан на отдельный VPS x86-64 с DNS-именем. Базовая конфигурация для тестов — 2 vCPU, 4 ГБ RAM, 60 ГБ SSD. Образы собираются в CI. На сервере должны быть Docker Engine с Compose v2, bash, curl, jq, openssl и flock. Для SSH используйте отдельную учётную запись с доступом к Docker. Такой доступ даёт широкие права на хосте. Не размещайте на этой машине production.

1. Направьте A-запись поддомена на публичный IPv4. Добавляйте AAAA только при работающем IPv6. Откройте 80/443 для Caddy и SSH для развёртывания. PostgreSQL, Redis и порт 3000 не публикуются.
2. Запустите один раз с рабочей станции через доверенное SSH-подключение. Замените адреса на реальные.

   ```bash
   ssh deploy@stage.example.org 'bash -s -- stage.example.org' < scripts/stage-init.sh
   ```

   Файл ~/travel-planner-stage/stage.env создаётся на сервере с правами 600. Не копируйте его в Git. Передайте команде логин team и STAGE_PASSWORD через менеджер паролей. Защита действует на весь стенд, включая Swagger. Используйте только тестовые данные.
3. В GitHub Environment staging инфраструктурного репозитория задайте переменные STAGE_SSH_HOST, STAGE_SSH_USER и секреты STAGE_SSH_KEY (отдельный закрытый ключ деплоя), STAGE_KNOWN_HOSTS (строка known_hosts, отпечаток проверяется по консоли VPS). SSH-порт 22. Для приватного GHCR-пакета travel-planner-backend разрешите репозиторию travel-planner-infra чтение через Manage Actions access.
4. После слияния API и TF-3 в main бэкенда дождитесь зелёного CI и возьмите sha256:… из сводки публикации. После слияния TF-3 в main инфраструктуры запустите Actions → Deploy staging → Run workflow на main с этим digest. Автоматического выката произвольных веток нет.
5. Runner скачивает образ по digest, передаёт через SSH и запускает scripts/stage-release.sh. Образ содержит deploy/compose.yaml, Caddyfile и smoke.sh того же релиза. Скрипт проверяет конфигурацию, запускает БД и Redis, выполняет миграции один раз, обновляет процессы и проверяет TLS, Basic Auth, readiness, документацию и Secure cookie. Первый сертификат требует работающего DNS. При сбое после миграций восстанавливается предыдущая версия приложения, если она есть. Обратная SQL-миграция не выполняется. Меняйте схему совместимо с предыдущей версией.
6. Проверьте https://stage.example.org/api/docs и https://stage.example.org/api/openapi.json. Для ручного отката запустите workflow с предыдущим digest. Для диагностики на VPS используйте команды ниже.

   ```bash
   cd ~/travel-planner-stage
   export API_IMAGE="planner-stage:$(basename "$(readlink current)")"
   cd current
   docker compose --env-file ../../stage.env ps
   docker compose --env-file ../../stage.env logs --tail 80 backend dispatcher worker gateway
   ```

### Подключение локального фронтенда

Клиент обращается по относительному пути /api/v1. Для разработки используйте серверный dev proxy с локальным HTTPS. Прокси должен принимать только доверенный локальный Origin, устанавливать upstream Origin равным https://stage.example.org и направлять запросы на тот же хост. Передавайте Basic Auth только из серверного окружения прокси, не встраивайте пароль в VITE_* или браузерный JS. Передавайте Set-Cookie и X-CSRF-Token без изменения. Прямые cross-origin запросы из браузера намеренно закрыты.

Локальный профиль Nginx и staging API независимы. В staging корневой URL открывает Swagger UI. Фронтенд, резервное копирование вне VPS и мониторинг в эту поставку не входят.
