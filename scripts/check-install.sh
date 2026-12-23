#!/usr/bin/env bash
# Installs the version in .env.example with compose.yml, the way the README says.
#
#   scripts/check-install.sh [port]
#
# Uses its own directory and Compose project and removes them.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
port="${1:-12781}"
dir="$(mktemp -d)"
project="xyzos-check-$$"
password="Check-$(od -An -N12 -tx1 /dev/urandom | tr -d ' \n')"
base="http://127.0.0.1:$port"

compose() { docker compose --project-name "$project" --project-directory "$dir" "$@"; }
cleanup() {
  compose down >/dev/null 2>&1 || true
  # The container ran as root and owns the data directory on Linux.
  rm -rf "$dir" 2>/dev/null || sudo -n rm -rf "$dir"
}
trap cleanup EXIT
fail() {
  echo "check failed: $1" >&2
  compose logs --tail 20 >&2 || true
  exit 1
}

cp "$root/compose.yml" "$dir/"
sed -e "s/^XYZOS_PORT=.*/XYZOS_PORT=$port/" "$root/.env.example" > "$dir/.env"
compose up --detach --quiet-pull

health() { compose exec -T xyzos /xyzos-migrate health-check "$@" 2>/dev/null | tr -d '\r'; }
wait_for() {
  for _ in $(seq 1 60); do
    [[ "$(health "${@:2}" || true)" == "$1" ]] && return 0
    sleep 0.5
  done
  fail "the health check never answered \"$1\""
}
expect() {
  local status
  status="$(curl --silent --show-error --noproxy '*' --max-time 20 --output "$dir/answer" --write-out '%{http_code}' "${@:3}")"
  [[ "$status" == "$1" ]] || fail "$2 answered $status instead of $1"
}

wait_for 'waiting for setup'
expect 200 'the setup page' -X POST -H 'X-XYZOS-Setup: prefill' -H "Origin: $base" "$base/setup"
expect 200 'the installation' -X POST -H 'X-XYZOS-Setup: submit' -H "Origin: $base" \
  --data-urlencode admin_username=admin --data-urlencode "admin_password=$password" \
  --data-urlencode "admin_password_confirm=$password" --data entry_mode=random --data db_driver=sqlite "$base/setup"
wait_for ok -ready
entry="$(compose exec -T xyzos /xyzos-migrate login-entry | tr -d '\r')"
expect 200 'the login page' -H 'Accept: text/html' "$base$entry"
echo "installed $(grep '^XYZOS_VERSION=' "$dir/.env")"
