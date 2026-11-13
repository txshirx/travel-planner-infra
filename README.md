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
