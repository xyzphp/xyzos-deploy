#!/usr/bin/env bash
# Installs without Docker on this machine, the way the README says, uses the
# result and removes it. Needs root and systemd; made for a throwaway server.
#
#   sudo scripts/check-linux.sh <directory written by pack.py>
set -euo pipefail

packages="$(cd "${1:?usage: check-linux.sh <packages>}" && pwd)"
dir=/opt/xyzos-check
port=12793
base="http://127.0.0.1:$port"
password="Check-$(od -An -N12 -tx1 /dev/urandom | tr -d ' \n')"
answer="$(mktemp)"
trap 'rm -f "$answer"' EXIT

fail() {
  echo "check failed: $1" >&2
  journalctl --unit xyzos --lines 30 --no-pager >&2 || true
  exit 1
}
expect() {
  local status
  status="$(curl --silent --show-error --noproxy '*' --max-time 20 --output "$answer" --write-out '%{http_code}' "${@:3}")"
  [[ "$status" == "$1" ]] || fail "$2 answered $status instead of $1"
}
wait_for() {
  for _ in $(seq 1 60); do
    [[ "$(xyzosctl status 2>/dev/null | tail -n 1)" == "$1" ]] && return 0
    sleep 0.5
  done
  fail "the status never became \"$1\""
}

case "$(uname -m)" in x86_64) architecture=amd64 ;; aarch64) architecture=arm64 ;; esac
package="$(echo "$packages"/xyzos-*-linux-"$architecture".tar.gz)"
bash "$packages/install.sh" --mode native --access lan --port "$port" --dir "$dir" --package "$package" --yes
wait_for '运行中，等待首次设置'
expect 200 'the setup page' -X POST -H 'X-XYZOS-Setup: prefill' -H "Origin: $base" "$base/setup"
expect 200 'the installation' -X POST -H 'X-XYZOS-Setup: submit' -H "Origin: $base" \
  --data-urlencode admin_username=admin --data-urlencode "admin_password=$password" \
  --data-urlencode "admin_password_confirm=$password" --data entry_mode=random --data db_driver=sqlite "$base/setup"
wait_for '运行中'
expect 200 'the login page' -H 'Accept: text/html' "$base$(xyzosctl login-entry)"
xyzosctl reset-password >/dev/null || fail 'the password could not be reset'
xyzosctl restart
wait_for '运行中'

# The same version again takes the way of an update.
bash "$packages/install.sh" --update --dir "$dir" --package "$package"
[[ -f "$dir/xyzos.previous" ]] || fail 'the previous program was not kept'
expect 200 'the login page after an update' -H 'Accept: text/html' "$base$(xyzosctl login-entry)"
[[ -z "$(find "$dir/data" ! -user xyzos)" ]] || fail 'the service does not own its data'

xyzosctl uninstall --yes
[[ ! -e "$dir/xyzos" && ! -e /etc/systemd/system/xyzos.service && -f "$dir/data/accounts.sqlite" ]] || fail 'the removal is incomplete, or it removed data'
rm -rf "$dir"
echo "installed, updated and removed $(basename "$package")"
