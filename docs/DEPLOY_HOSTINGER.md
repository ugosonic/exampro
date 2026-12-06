# VPS deployment

These paths were verified on 6 December 2026. Do not deploy to the stale `/opt/exampro` tree.

## Active layout

- Repository and Compose working directory: `/opt/citizentest/app`
- Compose file: `/opt/citizentest/app/docker-compose.yml`
- VPS override: `/opt/citizentest/app/docker-compose.vps.yml`
- Server environment: `/opt/citizentest/app/.env`
- Uploaded media: `/opt/citizentest/app/server/uploads`
- Firebase Admin secrets: `/opt/citizentest/app/server/express/secrets`
- Web root: `/var/www/citizentest-web`
- Nginx site: `/etc/nginx/sites-enabled/citizentest.zenovtech.com`
- Public origin: `https://citizentest.zenovtech.com`
- API bind: `127.0.0.1:18000` to container port `8000`
- Database: host PostgreSQL through `/var/run/postgresql`, mounted read-only into the API. The VPS override sets `DB_SOCKET_PATH`; the base configuration continues to support a remote TCP database.
- PostgreSQL `pg_hba.conf` must allow the app's existing database/user pair using `local ... scram-sha-256`, before the general peer-authentication rule. Reload PostgreSQL after adding that scoped rule; a database restart and public database port are unnecessary.

## Update the API

Run these commands on the VPS:

```sh
cd /opt/citizentest/app
git pull --ff-only
bash scripts/deploy-api.sh "$(git rev-parse HEAD)"
docker compose -f docker-compose.yml -f docker-compose.vps.yml ps
curl -fsS https://citizentest.zenovtech.com/config
curl -fsS https://citizentest.zenovtech.com/sync/version
```

The root `.env` is consumed by Docker Compose and injected into the API container. The Node process does not load `server/express/.env`.

Before restarting after this release, verify the JWT secret meets the enforced minimum:

```sh
cd /opt/citizentest/app
awk -F= '$1=="JWT_SECRET" { print "JWT_SECRET length:", length(substr($0, index($0,"=")+1)) }' .env
```

If it is shorter than 32 characters, rotate it deliberately (this signs out existing sessions):

```sh
cd /opt/citizentest/app
cp -a .env ".env.backup.$(date +%Y%m%d-%H%M%S)"
NEW_JWT_SECRET="$(openssl rand -hex 48)"
sed -i "s|^JWT_SECRET=.*$|JWT_SECRET=$NEW_JWT_SECRET|" .env
unset NEW_JWT_SECRET
```

## Deploy web

The GitHub workflow builds with Flutter 3.35.7, records the source commit in `deployment.json`, and uploads a release archive. `scripts/deploy-web.sh` extracts it into `/var/www/citizentest-releases/<commit>`, checks Nginx configuration, then switches `/var/www/citizentest-web` to the release. The previous web release and API image (`citizentest-api:previous`) are retained.

GitHub repository secrets `VPS_HOST`, `VPS_USER`, and `VPS_KEY` select the server. The deployment scripts use the verified paths above. The API script records its successful deployment in `/opt/citizentest/app/DEPLOYED_API_COMMIT` only after the database-backed health check passes.

## Health checks

```sh
curl -fsS https://citizentest.zenovtech.com/config
curl -fsS --max-time 30 https://citizentest.zenovtech.com/sync/version
sudo nginx -t
docker compose -f /opt/citizentest/app/docker-compose.yml -f /opt/citizentest/app/docker-compose.vps.yml ps
curl -fsS https://citizentest.zenovtech.com/deployment.json
```
