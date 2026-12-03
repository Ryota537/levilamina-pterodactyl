#!/bin/sh
set -efu
umask 022

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

[ "${STARTUP:-/usr/local/bin/entrypoint.sh}" = /usr/local/bin/entrypoint.sh ] ||
    fail "Startup egg harus /usr/local/bin/entrypoint.sh."
[ "${EULA:-}" = TRUE ] || fail "Set EULA=TRUE setelah menyetujui Minecraft EULA."

port=${SERVER_PORT:-19132}
case "$port" in
    ''|*[!0-9]*|0*|??????*) fail "SERVER_PORT harus berupa angka 1–65535." ;;
esac
[ "$port" -le 65535 ] || fail "SERVER_PORT di luar rentang 1–65535."
ipv6_port=19133
[ "$port" != "$ipv6_port" ] || ipv6_port=19132

cd "$HOME"
[ -w . ] || fail "Volume $HOME harus dapat ditulis oleh UID $(id -u)."

# Wings bisa memakai UID yang tidak terdaftar di /etc/passwd image.
uid=$(id -u)
gid=$(id -g)
if ! getent passwd "$uid" >/dev/null; then
    nss_dir=$(mktemp -d)
    cat /etc/passwd > "$nss_dir/passwd"
    printf 'wings-runtime:x:%s:%s::%s:/bin/sh\n' "$uid" "$gid" "$HOME" >> "$nss_dir/passwd"
    cat /etc/group > "$nss_dir/group"
    if ! getent group "$gid" >/dev/null; then
        printf 'wings-runtime:x:%s:\n' "$gid" >> "$nss_dir/group"
    fi
    export NSS_WRAPPER_PASSWD="$nss_dir/passwd"
    export NSS_WRAPPER_GROUP="$nss_dir/group"
    export LD_PRELOAD="/usr/lib/x86_64-linux-gnu/libnss_wrapper.so${LD_PRELOAD:+:$LD_PRELOAD}"
fi

if [ -n "${GITHUB_MIRROR_URL:-}" ]; then
    lip config set github_proxy "$GITHUB_MIRROR_URL"
fi

# Migrasikan volume upstream lama sebelum memanggil lip run.
if [ -f tooth_lock.json ] && [ ! -f .lip/state.json ]; then
    installed=$(lip list)
    game=$(printf '%s\n' "$installed" | sed -n 's|.*github\.com/LiteLDev/bds@\([^ ]*\).*|\1|p' | head -n 1)
    loader_version=$(printf '%s\n' "$installed" | sed -n 's|.*github\.com/LiteLDev/LeviLamina@\([^ ]*\).*|\1|p' | head -n 1)
    [ -n "$game" ] && [ -n "$loader_version" ] ||
        fail "Versi BDS dan LeviLamina tidak ditemukan di volume lama."
    lip setup --accept-eula --game "$game" --loader "levilamina@$loader_version"
fi

if [ ! -f bedrock_server_mod.exe ] || [ ! -f .lip/state.json ]; then
    loader=github.com/LiteLDev/LeviLamina
    version=${VERSION:-LATEST}
    if [ "$version" != LATEST ]; then
        loader="$loader@$version"
    fi
    # Pisahkan daftar berdasarkan spasi. Globbing dimatikan oleh set -f.
    set --
    for package in ${PACKAGES:-}; do
        case "$package" in
            -*) fail "PACKAGES hanya menerima nama paket lip." ;;
        esac
        set -- "$@" "$package"
    done
    lip install --accept-eula "$loader" "$@"
fi

# lip dapat membuat server.properties saat instalasi pertama.
properties=server.properties
[ -f "$properties" ] || touch "$properties"
updated=$(mktemp .server.properties.XXXXXX)
trap 'rm -f "$updated"' EXIT
awk -v port="$port" -v ipv6_port="$ipv6_port" '
    !/^[[:space:]]*(server-port|server-portv6|enable-lan-visibility)[[:space:]]*=/ { print }
    END {
        print "server-port=" port
        print "server-portv6=" ipv6_port
        print "enable-lan-visibility=false"
    }
' "$properties" > "$updated"
chmod --reference="$properties" "$updated"
mv -fT "$updated" "$properties"
trap - EXIT

exec lip run
