#!/usr/bin/env bash
# Проверка работающего приложения: tests/smoke.sh URL VERSION
# Используется в CI дважды: против локального контейнера и после деплоя по публичному адресу.
set -uo pipefail

url="${1:?использование: smoke.sh URL VERSION}"
version="${2:?использование: smoke.sh URL VERSION}"
url="${url%/}"
fail=0

ok()  { printf 'OK    %s\n' "$*"; }
bad() { printf 'FAIL  %s\n' "$*"; fail=1; }

code() { curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$url$1"; }
body() { curl -s --max-time 10 "$url$1"; }

# Ждём, пока приложение начнёт отвечать (старт контейнера, обновление Deployment).
curl -s -o /dev/null --max-time 10 --retry 30 --retry-delay 2 --retry-all-errors --fail "$url/healthz" ||
  { bad "$url/healthz не отвечает"; exit 1; }

# Сразу после деплоя старые поды ещё несколько секунд отвечают (preStop), поэтому
# ждём, пока новая версия не придёт шесть раз подряд. Если не придёт — упадёт проверка ниже.
streak=0
for _ in $(seq 60); do
  if [ "$(body /version | tr -d '\r\n')" = "$version" ]; then streak=$((streak + 1)); else streak=0; fi
  [ "$streak" -ge 6 ] && break
  sleep 1
done

c=$(code /healthz); [ "$c" = 200 ] && ok "/healthz: 200" || bad "/healthz: $c"

v=$(body /version | tr -d '\r\n')
[ "$v" = "$version" ] && ok "/version: $v" || bad "/version: '$v' (ожидалось '$version')"

c=$(code /); [ "$c" = 200 ] && ok "/: 200" || bad "/: $c"
page=$(body /)
grep -qF "$version" <<<"$page" && ok "на странице есть версия $version" || bad "на странице нет версии $version"

c=$(code /no-such-page); [ "$c" = 404 ] && ok "несуществующая страница: 404" || bad "несуществующая страница: $c"

server=$(curl -sI --max-time 10 "$url/" | tr -d '\r' | sed -n 's/^[Ss]erver: //p')
[[ "$server" != */* ]] && ok "версия nginx не раскрывается (Server: $server)" || bad "Server: $server"

exit $fail
