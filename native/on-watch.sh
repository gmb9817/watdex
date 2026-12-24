#!/system/bin/sh
set -eu
umask 077
base=/data/local/tmp/jimbot-codex-0180
cd "$base/project"
export HOME="$base/home" CODEX_HOME="$base/home" TMPDIR="$base/tmp"
export PATH="$base:/system/bin:/system/xbin"
export HTTPS_PROXY=http://127.0.0.1:38491 NO_PROXY=localhost,127.0.0.1
export SHELL=/system/bin/sh LANG=C.UTF-8 TERM=dumb
unset OPENAI_API_KEY CODEX_API_KEY
running(){
    [ -r "$base/server.pid" ] || return 1
    pid=$(cat "$base/server.pid")
    case "$pid" in ''|*[!0-9]*)return 1;; esac
    [ "$(readlink "/proc/$pid/exe" 2>/dev/null)" = "$base/codex" ] || return 1
    tr '\000' '\n' <"/proc/$pid/cmdline" | grep -qx 'ws://127.0.0.1:38490'
}
if [ "$1" = "stop" ]; then
    if running; then kill -TERM "$pid"; echo 'Watch Codex stopped'; else echo 'Not running'; fi
    exit
fi
if [ "$1" != "start" ]; then exit 1; fi
if ! running; then
    certs=/apex/com.android.conscrypt/cacerts
    [ -d "$certs" ] || certs=/system/etc/security/cacerts
    cat "$certs"/* | sed -n '/^-----BEGIN CERTIFICATE-----/,/^-----END CERTIFICATE-----/p' >"$base/tmp/android-ca.pem"
    [ -s "$base/tmp/android-ca.pem" ] || exit 1
    export SSL_CERT_FILE="$base/tmp/android-ca.pem" CODEX_CA_CERTIFICATE="$base/tmp/android-ca.pem"
    dd if=/dev/urandom bs=32 count=1 2>/dev/null | od -An -tx1 | tr -d ' \n' >"$base/session"
    [ "$(wc -c <"$base/session")" -eq 64 ] || exit 1
    chmod 600 "$base/session"
    setsid "$base/codex" app-server --forced-login-method chatgpt --listen ws://127.0.0.1:38490 --ws-auth capability-token --ws-token-file "$base/session" </dev/null >/dev/null 2>&1 &
    echo "$!" >"$base/server.pid"
    sleep 2
    if ! running; then echo 'Codex did not start';exit 2;fi
fi
am start -S -W -n dev.jimbot.watch/.WatchPair --es session "$(cat "$base/session")" >/dev/null
echo 'Watch Codex ready'
