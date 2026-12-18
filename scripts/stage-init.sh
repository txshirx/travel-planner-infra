#!/usr/bin/env bash
# Run once as the deployment account on a dedicated Linux VPS.
set -euo pipefail
umask 077
host=${1:?pass a staging DNS name}
[[ "$host" =~ ^[a-z0-9][a-z0-9.-]+\.[a-z]{2,}$ ]] || exit 2
for bin in docker jq curl openssl flock; do command -v "$bin" >/dev/null; done
docker compose version
root="$HOME/travel-planner-stage"
mkdir -p "$root/releases"
cd "$root"
[[ ! -e stage.env ]] || { echo 'Already initialized. Existing secrets kept.'; exit 1; }
password=$(openssl rand -hex 20)
hash=$(printf '%s' "$password" | docker run --rm -i caddy:2-alpine caddy hash-password)
[[ "$hash" == '$2'* ]]
{
 printf 'STAGE_HOST=%s\n' "$host"
 printf 'STAGE_PASSWORD=%s\n' "$password"
 printf "STAGE_HASH='%s'\n" "$hash"
 printf 'POSTGRES_PASSWORD=%s\n' "$(openssl rand -hex 32)"
 printf 'CSRF_SECRET=%s\n' "$(openssl rand -hex 32)"
} >stage.env
echo 'Initialized. Team login: team. Retrieve STAGE_PASSWORD privately from stage.env.'
