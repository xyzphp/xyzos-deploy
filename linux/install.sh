#!/usr/bin/env bash
# Installs XYZOS on a Linux server, with Docker or without it.
#
#   curl -fsSL https://github.com/xyzphp/xyzos-deploy/releases/latest/download/install.sh -o install.sh
#   sudo bash install.sh
#
# Without a terminal, or with --yes, it asks nothing and never installs Docker
# unless --install-docker is given. `bash install.sh --help` lists the options.
set -euo pipefail

VERSION=1.0.0-rc.3
IMAGE=ghcr.io/xyzphp/xyzos-deploy
RELEASES=https://github.com/xyzphp/xyzos-deploy/releases/download

# Files of this repository. The released script carries them itself, see
# scripts/release.py.
template() { cat "$(dirname "${BASH_SOURCE[0]}")/$1"; }
# @templates

DIR=/opt/xyzos
MODE=""
ACCESS=""
PORT=""
PACKAGE=""
INSTALL_DOCKER=ask
DOCKER_MIRROR=""
ASSUME_YES=false
UPDATE=false

usage() {
  cat <<'TEXT'
用法：sudo bash install.sh [选项]

  --mode docker|native    用 Docker 运行，或直接安装（不需要 Docker）
  --access lan|proxy      lan：局域网可以直接打开；proxy：只允许本机反向代理访问
  --port 端口             默认 12781
  --dir 目录              默认 /opt/xyzos
  --package 文件          直接安装时使用已下载的程序包，不联网下载
  --install-docker        没有 Docker 时直接安装，不再询问
  --docker-mirror 名称    安装 Docker 时使用的镜像源，例如 Aliyun
  --yes                   全部使用默认值，不询问
  --update                升级已有安装，设置和数据保持不变
TEXT
}
say() { printf '%s\n' "$*"; }
fail() { printf '错误：%s\n' "$*" >&2; exit 1; }
need() { [[ $# -ge 2 && -n "$2" ]] || fail "$1 缺少参数"; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --mode) need "$@"; MODE="$2"; shift ;;
    --access) need "$@"; ACCESS="$2"; shift ;;
    --port) need "$@"; PORT="$2"; shift ;;
    --dir) need "$@"; DIR="${2%/}"; shift ;;
    --package) need "$@"; PACKAGE="$2"; shift ;;
    --docker-mirror) need "$@"; DOCKER_MIRROR="$2"; shift ;;
    --install-docker) INSTALL_DOCKER=yes ;;
    --yes|-y) ASSUME_YES=true ;;
    --update) UPDATE=true ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
  shift
done

# Questions go to the terminal, so `curl ... | bash` works as well.
if [[ "$ASSUME_YES" == false ]] && ! { : </dev/tty; } 2>/dev/null; then ASSUME_YES=true; fi
ask() { # question, default
  local answer=""
  if [[ "$ASSUME_YES" == false ]]; then
    printf '%s [%s]: ' "$1" "$2" >/dev/tty
    read -r answer </dev/tty || true
  fi
  REPLY="${answer:-$2}"
}
confirm() { ask "$1（y/n）" "$2"; [[ "$REPLY" == [yY]* ]]; }

[[ "$(uname -s)" == Linux ]] || fail '这个脚本只支持 Linux，Windows 请使用 install.ps1'
[[ "$(id -u)" == 0 ]] || fail '请用 root 运行：sudo bash install.sh'
command -v curl >/dev/null || fail '请先安装 curl'
case "$(uname -m)" in
  x86_64|amd64) ARCH=amd64 ;;
  aarch64|arm64) ARCH=arm64 ;;
  *) fail "不支持的处理器架构：$(uname -m)，目前支持 x86_64 和 arm64" ;;
esac
# The path ends up in a unit file and in shell files.
[[ "$DIR" =~ ^/[A-Za-z0-9._/-]+$ && "$DIR" != *..* ]] || fail '安装目录必须是绝对路径，只能包含字母、数字和 . _ - /'

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

has_docker() { command -v docker >/dev/null && docker compose version >/dev/null 2>&1; }
has_systemd() { command -v systemctl >/dev/null && [[ -d /run/systemd/system ]]; }

install_docker() {
  say '正在从 get.docker.com 下载 Docker 官方安装脚本……'
  curl --fail --silent --show-error --location --output "$work/get-docker.sh" https://get.docker.com \
    || fail '下载失败。可以改为直接安装：sudo bash install.sh --mode native'
  if [[ -z "$DOCKER_MIRROR" && "$ASSUME_YES" == false ]] && confirm '服务器在中国大陆，使用阿里云镜像源下载 Docker？' n; then
    DOCKER_MIRROR=Aliyun
  fi
  if [[ -n "$DOCKER_MIRROR" ]]; then
    sh "$work/get-docker.sh" --mirror "$DOCKER_MIRROR"
  else
    sh "$work/get-docker.sh"
  fi
  if has_systemd; then systemctl enable --now docker; fi
  has_docker || fail 'Docker 安装后仍不可用，请检查上面的输出'
}

choose_mode() {
  if [[ -z "$MODE" ]]; then
    if has_docker; then
      say ''
      say '选择安装方式：'
      say '  1) 用 Docker 运行'
      say '  2) 直接安装，作为系统服务运行'
      ask '请输入 1 或 2' 1
      case "$REPLY" in 1) MODE=docker ;; 2) MODE=native ;; *) fail '请输入 1 或 2' ;; esac
    elif [[ "$INSTALL_DOCKER" == yes ]]; then
      MODE=docker
    else
      say ''
      say '这台服务器没有可用的 Docker，选择安装方式：'
      say '  1) 直接安装，不需要 Docker。不能在本机运行云端智能体和 Docker 应用'
      say '  2) 先安装 Docker，再用 Docker 运行'
      ask '请输入 1 或 2' 1
      case "$REPLY" in 1) MODE=native ;; 2) MODE=docker ;; *) fail '请输入 1 或 2' ;; esac
    fi
  fi
  case "$MODE" in
    docker)
      if ! has_docker; then
        if [[ "$INSTALL_DOCKER" != yes ]]; then
          [[ "$ASSUME_YES" == false ]] || fail '没有可用的 Docker。加 --install-docker 自动安装，或用 --mode native 直接安装'
          confirm '将运行 Docker 官方安装脚本，会添加软件源并安装系统服务，继续？' y || fail '已取消，没有改动'
        fi
        install_docker
      fi
      docker info >/dev/null 2>&1 || fail 'Docker 没有运行，请先启动：systemctl start docker'
      ;;
    native)
      has_systemd || fail '直接安装需要 systemd，这台服务器请改用 Docker：--mode docker'
      command -v runuser >/dev/null || fail '缺少 runuser，请先安装 util-linux'
      [[ "$DIR" != /home/* && "$DIR" != /root/* ]] || fail '直接安装不能放在 /home 或 /root 下，服务没有权限读取'
      ;;
    *) fail '--mode 只能是 docker 或 native' ;;
  esac
}

port_taken() { (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; }
choose_address() {
  while :; do
    [[ -n "$PORT" ]] || { ask '访问端口' 12781; PORT="$REPLY"; }
    if [[ ! "$PORT" =~ ^[0-9]{1,5}$ ]] || ((10#$PORT < 1 || 10#$PORT > 65535)); then
      problem="端口 $PORT 无效"
    elif [[ "$MODE" == native ]] && ((10#$PORT < 1024)); then
      problem='直接安装时端口不能小于 1024，80 和 443 请交给反向代理'
    elif port_taken "$PORT"; then
      problem="端口 $PORT 已被占用"
    else
      break
    fi
    [[ "$ASSUME_YES" == false ]] || fail "$problem"
    say "$problem"
    PORT=""
  done
  if [[ -z "$ACCESS" ]]; then
    say ''
    say '从哪里访问：'
    say '  1) 局域网，用 http://内网IP 直接打开'
    say '  2) 域名，由本机的反向代理转发（公网服务器选这个）'
    ask '请输入 1 或 2' 1
    case "$REPLY" in 1) ACCESS=lan ;; 2) ACCESS=proxy ;; *) fail '请输入 1 或 2' ;; esac
  fi
  case "$ACCESS" in lan) BIND=0.0.0.0 ;; proxy) BIND=127.0.0.1 ;; *) fail '--access 只能是 lan 或 proxy' ;; esac
}

# Leaves the unpacked program in $work/xyzos.
fetch_program() {
  local name="xyzos-$VERSION-linux-$ARCH.tar.gz" expected
  if [[ -n "$PACKAGE" ]]; then
    [[ -f "$PACKAGE" ]] || fail "找不到 $PACKAGE"
    cp "$PACKAGE" "$work/$name"
  else
    say "正在下载 $name ……"
    curl --fail --location --progress-bar --output "$work/$name" "$RELEASES/v$VERSION/$name" \
      || fail "下载失败。可以在其他电脑下载后上传，再加上 --package 文件路径"
    curl --fail --silent --show-error --location --output "$work/SHA256SUMS" "$RELEASES/v$VERSION/SHA256SUMS" || fail '下载校验文件失败'
    expected="$(awk -v name="$name" '$2 == name { print $1 }' "$work/SHA256SUMS")"
    [[ -n "$expected" && "$(sha256sum "$work/$name" | cut -d' ' -f1)" == "$expected" ]] || fail '程序包校验失败，请重新下载'
  fi
  tar -xzf "$work/$name" -C "$work" --no-same-owner || fail '程序包已损坏'
  "$work/xyzos/xyzos" version >/dev/null 2>&1 || fail '程序包与这台服务器的系统或架构不匹配'
  # A package of another version may be given by hand.
  VERSION="$("$work/xyzos/xyzos" version)"
}

place_program() {
  if [[ -f "$DIR/xyzos" ]]; then cp -p "$DIR/xyzos" "$DIR/xyzos.previous"; fi
  # A running program cannot be written to, but its file can be replaced.
  install -m 0755 "$work/xyzos/xyzos" "$DIR/xyzos.new"
  mv -f "$DIR/xyzos.new" "$DIR/xyzos"
  rm -rf "$DIR/licenses"
  cp -R "$work/xyzos/licenses" "$DIR/licenses"
  template xyzos.service | sed "s#@DIR@#$DIR#g" > /etc/systemd/system/xyzos.service
  systemctl daemon-reload
}

write_native_settings() {
  id -u xyzos >/dev/null 2>&1 || useradd --system --user-group --home-dir "$DIR/data" --no-create-home --shell /usr/sbin/nologin xyzos
  install -d -m 0700 "$DIR/data"
  # The data may come from an earlier installation with Docker.
  chown -R xyzos:xyzos "$DIR/data"
  cat > "$DIR/xyzos.env" <<SETTINGS
# 修改后运行 xyzosctl restart 生效。
LISTEN_ADDR=$BIND:$PORT
DATA_DIR=$DIR/data
SECRET_FILE=$DIR/data/session.secret
LOGIN_PATH_FILE=$DIR/data/login-path
DATABASE_PATH=$DIR/data/accounts.sqlite
AUTH_FILE=$DIR/data/accounts.pass
# 其他电脑可以打开安装页，但拒绝从公网直接连接。
SETUP_REMOTE=true
# 改为 true 后，未登录的用户打开地址会看到登录页。
LOGIN_REDIRECT=false
# 本机的反向代理。
TRUSTED_PROXIES=127.0.0.1,::1
TRUSTED_PROXIES_ALLOW_DIRECT=true
# 用 xyzosctl docker on 开启。
LOCAL_DOCKER=0
SETTINGS
  chown root:xyzos "$DIR/xyzos.env"
  chmod 0640 "$DIR/xyzos.env"
}

write_docker_settings() {
  local owner=0:0
  # Without capabilities even root cannot read files of another user.
  if [[ -d "$DIR/data" ]]; then owner="$(stat -c %u:%g "$DIR/data")"; fi
  template compose.yml > "$DIR/compose.yml"
  cat > "$DIR/.env" <<SETTINGS
XYZOS_VERSION=$VERSION
XYZOS_BIND=$BIND
XYZOS_PORT=$PORT
# 改为 true 后，未登录的用户打开地址会看到登录页。
LOGIN_REDIRECT=false
XYZOS_USER=$owner
TZ=$(timedatectl show --property=Timezone --value 2>/dev/null || echo Asia/Shanghai)
SETTINGS
  chmod 0600 "$DIR/.env"
}

finish() {
  printf 'MODE=%s\nVERSION=%s\n' "$MODE" "$VERSION" > "$DIR/install.conf"
  template xyzosctl | sed "s#@DIR@#$DIR#g" > /usr/local/bin/xyzosctl
  chmod 0755 /usr/local/bin/xyzosctl
}

# Prints "ok", or "waiting for setup" before the first administrator exists.
state() {
  if [[ "$MODE" == docker ]]; then
    docker compose --project-directory "$DIR" --file "$DIR/compose.yml" exec -T xyzos /xyzos-migrate health-check
  else
    runuser -u xyzos -- "$DIR/xyzos" health-check
  fi 2>/dev/null
}
wait_until_running() {
  local answer=""
  for _ in $(seq 1 60); do
    if answer="$(state)"; then STATE="$answer"; return; fi
    sleep 1
  done
  fail '服务没有正常启动，请运行 xyzosctl logs 查看原因'
}

start() {
  if [[ "$MODE" == docker ]]; then
    docker compose --project-directory "$DIR" --file "$DIR/compose.yml" up --detach
  else
    systemctl enable --quiet xyzos
    systemctl restart xyzos
  fi
  wait_until_running
}

if [[ "$UPDATE" == true ]]; then
  [[ -f "$DIR/install.conf" ]] || fail "$DIR 中没有用这个脚本安装的 XYZOS"
  target="$VERSION"
  # shellcheck disable=SC1091
  source "$DIR/install.conf"
  say "从 $VERSION 升级到 $target"
  VERSION="$target"
  if [[ "$MODE" == docker ]]; then
    docker pull "$IMAGE:$VERSION" || fail '拉取镜像失败，没有改动'
    template compose.yml > "$DIR/compose.yml"
    sed -i "s/^XYZOS_VERSION=.*/XYZOS_VERSION=$VERSION/" "$DIR/.env"
  else
    fetch_program
    place_program
  fi
  finish
  start
  say "已升级到 $VERSION"
  exit 0
fi

[[ ! -f "$DIR/install.conf" ]] || fail "$DIR 中已经安装了 XYZOS，升级请运行 xyzosctl update"
if [[ -d "$DIR/data" ]]; then
  confirm "$DIR/data 中有以前的数据，继续使用这些数据？" y || fail '已取消。请用 --dir 指定其他目录'
fi
say "安装 XYZOS $VERSION"
choose_mode
choose_address
if [[ "$MODE" == docker ]]; then
  docker pull "$IMAGE:$VERSION" || fail '拉取镜像失败，没有改动'
  install -d -m 0755 "$DIR"
  write_docker_settings
else
  fetch_program
  install -d -m 0755 "$DIR"
  write_native_settings
  place_program
fi
finish
start

say ''
say 'XYZOS 已启动。'
address="$(hostname -I 2>/dev/null | awk '{ print $1 }')"
if [[ "$ACCESS" == lan ]]; then
  say "打开 http://${address:-服务器内网IP}:$PORT"
else
  say "把域名反向代理到 http://127.0.0.1:$PORT 并开启 HTTPS，然后用域名打开"
  say '反向代理设置见 https://github.com/xyzphp/xyzos-deploy/blob/main/docs/reverse-proxy.md'
fi
if [[ "$STATE" != ok ]]; then
  say '请马上打开并创建管理员账号，最先完成的人会成为管理员。'
fi
say '查看状态、日志或重置密码，运行 xyzosctl'
