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
check compose.yml XYZOS_VERSION="$version"
check "packages/1panel/xyzos/$version/docker-compose.yml" \
  CONTAINER_NAME=xyzos PANEL_APP_PORT_HTTP=12781
# The other values come from the .env next to it.
check packages/baota/xyzos/xyzos/docker-compose.yml
check "apphub/xyzos/$version/docker-compose.yml"
check packages/fnos/app/docker/docker-compose.yaml \
  TRIM_UID=1000 TRIM_GID=1000 TRIM_SERVICE_PORT=12781 TRIM_PKGVAR=/tmp/xyzos
# fnpack refuses to pack without all of them.
for name in main {install,upgrade,uninstall,config}_{init,callback}; do
  [[ -x "packages/fnos/cmd/$name" ]] || { echo "missing: packages/fnos/cmd/$name" >&2; exit 1; }
  bash -n "packages/fnos/cmd/$name"
done
python3 -c 'import json, sys; [json.load(open(name, encoding="utf-8")) for name in sys.argv[1:]]' \
  packages/fnos/wizard/* packages/fnos/config/* packages/fnos/app/ui/config
installer="$(mktemp -d)"
trap 'rm -rf "$installer"' EXIT
python3 scripts/pack.py --installer "$installer"
for script in linux/install.sh linux/xyzosctl "$installer/install.sh"; do bash -n "$script"; done
