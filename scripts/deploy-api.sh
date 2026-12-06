#!/usr/bin/env bash
set -euo pipefail
cd /opt/citizentest/app
commit="${1:?Provide the deployed commit}"
test -f .env
test -S /var/run/postgresql/.s.PGSQL.5432
compose=(docker compose -p citizentest -f docker-compose.yml -f docker-compose.vps.yml)
"${compose[@]}" config --quiet
if docker image inspect citizentest-api >/dev/null 2>&1; then
  docker tag citizentest-api citizentest-api:previous
fi
"${compose[@]}" build api
"${compose[@]}" up -d --no-deps api
for attempt in $(seq 1 30); do
  if curl -fsS --max-time 5 http://127.0.0.1:18000/sync/version >/dev/null; then
    printf '%s\n' "$commit" > DEPLOYED_API_COMMIT
    "${compose[@]}" ps
    exit 0
  fi
  sleep 2
done
echo 'API health check failed; previous image is saved as citizentest-api:previous' >&2
exit 1
