#!/usr/bin/env bash
# Run on the staging server after loading a verified image.
set -euo pipefail
umask 077
cd "$HOME/travel-planner-stage"
exec 9>.deploy.lock
flock -n 9 || { echo 'Deployment in progress'; exit 1; }
set -a
# shellcheck disable=SC1091
source ./stage.env
set +a
unset CI_EXERCISE
root=$PWD
previous=$(readlink current || true)
sha=${1:?pass the image digest without sha256 prefix}
[[ "$sha" =~ ^[a-f0-9]{64}$ ]] || exit 2
export API_IMAGE="planner-stage:$sha"
release="releases/$sha"
docker image inspect "$API_IMAGE" >/dev/null
if [[ ! -d "$release" ]]; then
  tmp=$(mktemp -d "$root/releases/.next.XXXXXX")
  id=$(docker create "$API_IMAGE")
  trap 'docker rm "$id" >/dev/null' EXIT
  docker cp "$id:/app/deploy/." "$tmp/"
  mv "$tmp" "$release"
fi
cd "$release"
docker compose config --quiet
docker compose up -d --wait --wait-timeout 90 postgres redis
docker compose run --rm --no-deps migrate
rollout(){
  docker compose up -d --wait --wait-timeout 120 --force-recreate --no-deps backend worker dispatcher &&
  docker compose up -d --wait --no-deps --force-recreate gateway &&
  bash smoke.sh &&
  test "$(docker compose ps --status running -q worker dispatcher | wc -l)" -eq 2
}
if ! rollout; then
  echo 'Staging check failed.'
  if [[ -n "$previous" && "$previous" != "$release" ]]; then
    cd "$root/$previous"
    export API_IMAGE="planner-stage:${previous##*/}"
    rollout || { echo 'Rollback failed. Inspect containers.'; exit 2; }
    echo 'Previous application restored. No database rollback.'
  else
    docker compose stop gateway || true
  fi
  exit 1
fi
cd "$root"
ln -sfn "$release" current
echo "Ready: https://$STAGE_HOST/api/docs"
