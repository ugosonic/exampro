#!/usr/bin/env bash
set -euo pipefail
bundle="${1:?Provide the web archive}"
commit="${2:?Provide the deployed commit}"
[[ "$commit" =~ ^[a-f0-9]{40}$ ]]
root=/var/www/citizentest-web
release="/var/www/citizentest-releases/$commit"
mkdir -p "$release"
tar -xzf "$bundle" -C "$release"
test -s "$release/index.html"
test -s "$release/main.dart.js"
test -s "$release/deployment.json"
chown -R www-data:www-data "$release"
chmod -R a+rX "$release"
nginx -t
if [ -d "$root" ] && [ ! -L "$root" ]; then
  mv "$root" "/var/www/citizentest-releases/previous-$(date -u +%Y%m%dT%H%M%SZ)"
fi
ln -sfn "$release" "$root.next"
mv -Tf "$root.next" "$root"
systemctl reload nginx
echo "Web release activated: $commit"
