#!/usr/bin/env bash
# Lets Docker Compose read every template with example values.
set -euo pipefail
cd "$(dirname "$0")/.."

check() {
  local file="$1"
  shift
  env "$@" docker compose --file "$file" config --quiet || { echo "invalid: $file" >&2; exit 1; }
  echo "valid: $file"
}

version="$(python3 scripts/release.py check)"
check compose.yml XYZOS_VERSION="$version" SETUP_CODE=example-code
check "packages/1panel/xyzos/$version/docker-compose.yml" \
  CONTAINER_NAME=xyzos PANEL_APP_PORT_HTTP=12781 SETUP_CODE=example-code
# The other values come from the .env next to it.
check packages/baota/xyzos/xyzos/docker-compose.yml SETUP_CODE=example-code
check "apphub/xyzos/$version/docker-compose.yml" SETUP_CODE=example-code
check packages/fnos/app/docker/docker-compose.yaml \
  TRIM_UID=1000 TRIM_GID=1000 TRIM_SERVICE_PORT=12781 TRIM_PKGVAR=/tmp/xyzos wizard_setup_code=example-code
# fnpack refuses to pack without all of them.
for name in main {install,upgrade,uninstall,config}_{init,callback}; do
  [[ -x "packages/fnos/cmd/$name" ]] || { echo "missing: packages/fnos/cmd/$name" >&2; exit 1; }
  bash -n "packages/fnos/cmd/$name"
done
python3 -c 'import json, sys; [json.load(open(name, encoding="utf-8")) for name in sys.argv[1:]]' \
  packages/fnos/wizard/* packages/fnos/config/* packages/fnos/app/ui/config
