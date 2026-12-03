#!/usr/bin/env bash
set -euo pipefail

if (( BASH_VERSINFO[0] < 3 || (BASH_VERSINFO[0] == 3 && BASH_VERSINFO[1] < 2) )); then
  printf '错误：本脚本需要 Bash 3.2 或更高版本\n' >&2
  exit 2
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
FRONTEND_STACK="react"
BACKEND_STACK="gin"

random_hex() {
  od -An -N "$1" -tx1 /dev/urandom | tr -d ' \n'
}

create_env() {
  local temporary app_secret jwt_secret
  [[ ! -L "$ROOT_DIR/.env" ]] || {
    printf '错误：.env 不能是符号链接\n' >&2
    exit 2
  }
  if [[ -e "$ROOT_DIR/.env" ]]; then
    [[ -f "$ROOT_DIR/.env" ]] || {
      printf '错误：.env 必须是普通文件\n' >&2
      exit 2
    }
    return 0
  fi
  [[ -f "$ROOT_DIR/.env.example" ]] || {
    printf '错误：缺少 .env.example\n' >&2
    exit 2
  }
  app_secret="$(random_hex 32)"
  jwt_secret="$(random_hex 48)"
  temporary="$ROOT_DIR/.env.setup.$$"
  umask 077
  trap 'rm -f "$temporary"' EXIT HUP INT TERM
  awk -v app_secret="$app_secret" -v jwt_secret="$jwt_secret" '
    /^APP_SECRET=/ { print "APP_SECRET=" app_secret; next }
    /^JWT_SECRET=/ { print "JWT_SECRET=" jwt_secret; next }
    { print }
  ' "$ROOT_DIR/.env.example" >"$temporary"
  chmod 600 "$temporary"
  mv -f "$temporary" "$ROOT_DIR/.env"
  trap - EXIT HUP INT TERM
  printf '已生成本机 .env 与随机密钥。\n'
}

if [[ -d "$ROOT_DIR/.toolchain" ]]; then
  [[ -x "$ROOT_DIR/scripts/runtime_bundle.sh" ]] || {
    printf '错误：离线环境校验脚本缺失或不可执行\n' >&2
    exit 2
  }
  "$ROOT_DIR/scripts/runtime_bundle.sh" verify-bundle \
    --root "$ROOT_DIR" \
    --frontend "$FRONTEND_STACK" \
    --backend "$BACKEND_STACK"
fi

create_env
exec "$ROOT_DIR/manage.sh" bootstrap
