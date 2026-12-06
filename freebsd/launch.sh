#!/bin/sh
set -eu

ubuntu_root=/compat/qidi-studio
app="$HOME/.local/share/qidi-studio-freebsd/current/AppRun"

if [ -z "${DISPLAY:-}" ] && [ "$#" -eq 0 ]; then
    printf '%s\n' 'QiDi Studio requires an X11 or Xwayland session with DISPLAY set.' >&2
    exit 1
fi
if [ ! -x "$app" ]; then
    printf '%s\n' 'QiDi Studio is missing. Run the installer again.' >&2
    exit 1
fi

# Xwayland can put its cookie in a runtime directory outside the chroot.
xauth=${XAUTHORITY:-$HOME/.Xauthority}
if [ -n "${DISPLAY:-}" ] && [ -r "$xauth" ]; then
    case "$xauth" in
        "$HOME"/*|/tmp/*) ;;
        *)
            copy=$(mktemp "$HOME/.local/share/qidi-studio-freebsd/xauth.XXXXXXXX")
            trap 'rm -f "$copy"' EXIT
            trap 'exit 1' HUP INT TERM
            cat "$xauth" > "$copy"
            xauth=$copy
            ;;
    esac
fi

chroot -n "$ubuntu_root" /usr/bin/env -i \
    HOME="$HOME" USER="$(id -un)" PATH=/usr/bin:/bin LANG=en_GB.UTF-8 \
    DISPLAY="${DISPLAY:-}" XAUTHORITY="$xauth" GDK_BACKEND=x11 \
    SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt \
    LIBGL_ALWAYS_SOFTWARE=1 \
    /bin/sh -ec 'cd "$1" 2>/dev/null || cd "$HOME"; shift; exec "$@"' sh "$PWD" "$app" "$@"
