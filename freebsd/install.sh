#!/bin/sh
set -eu

script_dir=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
ubuntu_root=/compat/qidi-studio
data_dir="$HOME/.local/share/qidi-studio-freebsd"
launcher="$HOME/.local/bin/qidi-studio-freebsd"
desktop_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
desktop_file="$desktop_dir/qidi-studio-freebsd.desktop"
latest_api=https://api.github.com/repos/QIDITECH/QIDIStudio/releases/latest
fallback_url=https://github.com/QIDITECH/QIDIStudio/releases/download/v2.05.02.50/QIDIStudio_v02.05.02.50_Ubuntu24.AppImage
url=${QIDI_URL:-}
log_file=
check=false
dry_run=false
uninstall=false
non_interactive=false

usage() {
    cat <<EOF
Usage: $0 [--check] [--dry-run] [--uninstall] [--url URL]
         [--non-interactive|--yes|-y] [--log-file PATH] [--gpu 4]

Installs QiDi Studio using the FreeBSD Linuxulator and an Ubuntu 24.04 chroot.
EOF
}

die() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}

report() {
    printf '%s\n' "$*"
    if [ -n "$log_file" ] && [ "$dry_run" = false ]; then
        printf '%s\n' "$*" >> "$log_file"
    fi
}

parse_options() {
    while [ "$#" -gt 0 ]; do
        case "$1" in
            --check) check=true ;;
            --dry-run) dry_run=true ;;
            --uninstall) uninstall=true ;;
            --non-interactive|--yes|-y) non_interactive=true ;;
            --url|--log-file|--gpu)
                [ "$#" -ge 2 ] && [ -n "$2" ] || die "$1 requires a value."
                case "$1" in
                    --url) url=$2 ;;
                    --log-file) log_file=$2 ;;
                    --gpu) [ "$2" = 4 ] || die 'FreeBSD uses GPU option 4 (software rendering).' ;;
                esac
                shift
                ;;
            --container-name|--image-source) die "$1 applies to the Linux Distrobox installer." ;;
            --help|-h) usage; exit 0 ;;
            *) die "Unknown option: $1" ;;
        esac
        shift
    done
}
parse_options "$@"

[ "$(uname -s)" = FreeBSD ] && [ "$(uname -m)" = amd64 ] ||
    die 'This installer requires FreeBSD amd64.'
[ "$(id -u)" -ne 0 ] || die 'Run the installer as your desktop user.'
[ "$uninstall" = true ] || [ -z "$url" ] || case "$url" in
    http://*|https://*) ;;
    *) die 'The AppImage URL must use HTTPS or HTTP.' ;;
esac

check_runtime() {
    if [ -z "$url" ]; then
        command -v jq >/dev/null || die 'Install jq or specify an AppImage with --url.'
    fi
    [ "$(sysctl -n security.bsd.unprivileged_chroot 2>/dev/null || true)" = 1 ] ||
        die 'Enable unprivileged chroot as described in the FreeBSD setup instructions.'
    [ -f "$ubuntu_root/.qidi-studio-ready" ] ||
        die 'Run freebsd/setup.sh as root to prepare the Ubuntu 24.04 chroot.'
    chroot -n "$ubuntu_root" /usr/bin/test -w "$HOME" ||
        die 'The Ubuntu chroot needs a writable nullfs mount of your home directory.'
    chroot -n "$ubuntu_root" /usr/bin/test -w /dev/shm ||
        die 'Mount the FreeBSD runtime filesystems as described in the setup instructions.'
    chroot -n "$ubuntu_root" /usr/bin/test -r /proc/self/status ||
        die 'Mount linprocfs as described in the FreeBSD setup instructions.'
    if [ -z "${DISPLAY:-}" ]; then
        report 'Set DISPLAY by launching QiDi Studio from an X11 or Xwayland session.'
    fi
}

if [ "$check" = true ]; then
    [ "$uninstall" = false ] || die 'Choose either --check or --uninstall.'
    check_runtime
    report 'FreeBSD runtime checks passed.'
    exit 0
fi

refresh_desktop() {
    if command -v update-desktop-database >/dev/null && [ -d "$desktop_dir" ]; then
        update-desktop-database "$desktop_dir" || report 'Could not refresh the desktop MIME database.'
    fi
}

if [ "$dry_run" = true ]; then
    if [ "$uninstall" = true ]; then
        report "Would remove $launcher, $desktop_file, and $data_dir."
        report "Would keep profiles in $HOME/.config/QIDIStudio unless you choose to delete them during uninstall."
    else
        report "Would download and extract ${url:-the latest QiDi Studio Ubuntu 24.04 AppImage} into $data_dir."
        report "Would install $launcher and $desktop_file."
    fi
    exit 0
fi

umask 077
if [ "${QIDI_FREEBSD_INSTALL_LOCKED:-}" != 1 ]; then
    lock_dir="$HOME/.cache/qidi-installer"
    mkdir -p "$lock_dir"
    export QIDI_FREEBSD_INSTALL_LOCKED=1
    exec lockf -k "$lock_dir/freebsd.lock" /bin/sh "$script_dir/install.sh" "$@"
fi

if [ "$uninstall" = true ]; then
    rm -f "$launcher" "$desktop_file"
    rm -rf "$data_dir"
    refresh_desktop
    remove_profiles=n
    if [ "$non_interactive" = false ] && [ -t 0 ]; then
        printf 'Delete your QiDi Studio profiles and settings? [y/N] '
        read -r remove_profiles || remove_profiles=n
    fi
    case "$remove_profiles" in
        y|Y) rm -rf "$HOME/.config/QIDIStudio" "$HOME/.config/qidi-studio" ;;
        *) report 'QiDi Studio profiles and settings kept.' ;;
    esac
    report 'QiDi Studio removed.'
    exit 0
fi

check_runtime
if [ -z "$url" ]; then
    url=$(fetch -q -T 30 -o - "$latest_api" |
        jq -r 'first(.assets[]?.browser_download_url | select(endswith("_Ubuntu24.AppImage"))) // empty') || url=
    if [ -z "$url" ]; then
        url=$fallback_url
        report 'Could not resolve the latest Ubuntu 24.04 AppImage. Using the fallback release.'
    fi
fi

mkdir -p "$data_dir" "$(dirname "$launcher")" "$desktop_dir"
stage=$(mktemp -d "$data_dir/install.XXXXXXXX")
desktop_tmp=
launcher_tmp=
trap 'rm -rf "$stage"; rm -f "${desktop_tmp:-}" "${launcher_tmp:-}"' EXIT
trap 'exit 1' HUP INT TERM

report "Downloading $url"
fetch -T 60 -o "$stage/QIDIStudio.AppImage" "$url"
chmod 0700 "$stage/QIDIStudio.AppImage"
report 'Extracting the AppImage in the Ubuntu chroot.'
chroot -n "$ubuntu_root" /usr/bin/env -i PATH=/usr/bin:/bin HOME="$HOME" \
    /bin/sh -ec 'cd "$1"; exec ./QIDIStudio.AppImage --appimage-extract' sh "$stage" >/dev/null
[ -x "$stage/squashfs-root/AppRun" ] || die 'AppRun is missing from the extracted AppImage.'
rm "$stage/QIDIStudio.AppImage"
previous_release=$(readlink "$data_dir/current" || true)

launcher_tmp=$(mktemp "$launcher.XXXXXXXX")
install -m 0755 "$script_dir/launch.sh" "$launcher_tmp"
desktop_tmp=$(mktemp "$desktop_file.XXXXXXXX")
icon=applications-graphics
if [ -f "$stage/squashfs-root/QIDIStudio.png" ]; then
    icon="$data_dir/current/QIDIStudio.png"
fi
# The desktop entry and its Exec field each apply a layer of escaping.
desktop_exec=$(printf '%s\n' "$launcher" | sed -e 's/[\\"$`]/\\&/g' -e 's/\\/\\\\/g' -e 's/%/%%/g')
desktop_icon=$(printf '%s\n' "$icon" | sed 's/\\/\\\\/g')
cat > "$desktop_tmp" <<EOF
[Desktop Entry]
Type=Application
Name=QIDI Studio
Exec="$desktop_exec" %F
Icon=$desktop_icon
Categories=Graphics;
MimeType=model/stl;application/vnd.ms-3mfdocument;application/prs.wavefront-obj;application/x-amf;
EOF
mv -f "$launcher_tmp" "$launcher"
mv -f "$desktop_tmp" "$desktop_file"

release="release.${stage##*.}"
mv "$stage/squashfs-root" "$data_dir/$release"
ln -s "$release" "$stage/current"
mv -fh "$stage/current" "$data_dir/current"
case "$previous_release" in
    release.*) rm -rf "$data_dir/${previous_release##*/}" ;;
esac

refresh_desktop
report "Installed QiDi Studio. Launch from your app menu or run $launcher."
