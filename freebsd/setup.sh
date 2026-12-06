#!/bin/sh
set -eu

ubuntu_root=/compat/qidi-studio

die() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}

[ "$(uname -s)" = FreeBSD ] && [ "$(uname -m)" = amd64 ] ||
    die 'This setup requires FreeBSD amd64.'
[ "$(id -u)" -eq 0 ] || die 'Run this setup as root.'
sysctl -n security.bsd.unprivileged_chroot >/dev/null 2>&1 ||
    die 'Use a FreeBSD release with chroot -n support, such as FreeBSD 15.1.'
command -v debootstrap >/dev/null || die 'Install the debootstrap package first.'

sysrc linux_enable=YES
service linux start
sysctl security.bsd.unprivileged_chroot=1

if [ ! -f "$ubuntu_root/.qidi-studio-bootstrap" ]; then
    [ ! -e "$ubuntu_root" ] && [ ! -L "$ubuntu_root" ] ||
        die "A directory already exists at $ubuntu_root. Move it aside before bootstrapping."
    debootstrap --arch=amd64 --variant=minbase --components=main,universe --include=ca-certificates \
        noble "$ubuntu_root" https://archive.ubuntu.com/ubuntu
    touch "$ubuntu_root/.qidi-studio-bootstrap"
fi

mount_runtime() {
    fs=$1 source=$2 target="$ubuntu_root/$3" options=$4
    mkdir -p "$target"
    if ! mount -p | awk -v dst="$target" -v fs="$fs" \
        '$2 == dst && $3 == fs { found = 1 } END { exit !found }'; then
        mount -t "$fs" -o "$options" "$source" "$target"
    fi
}

mount_runtime devfs devfs dev nocover
mount_runtime tmpfs tmpfs dev/shm nocover,size=1g,mode=1777
mount_runtime fdescfs fdescfs dev/fd nocover,linrdlnk
mount_runtime linprocfs linprocfs proc nocover
mount_runtime linsysfs linsysfs sys nocover
mount_runtime nullfs /tmp tmp nocover
if [ -d /home ]; then
    mount_runtime nullfs /home home nocover
    if [ /home -ef /usr/home ] && [ ! -e "$ubuntu_root/usr/home" ]; then
        ln -s /home "$ubuntu_root/usr/home"
    fi
fi

cat > "$ubuntu_root/etc/apt/sources.list.d/qidi-studio.list" <<EOF
deb https://archive.ubuntu.com/ubuntu noble-updates main universe
deb https://security.ubuntu.com/ubuntu noble-security main universe
EOF
chroot "$ubuntu_root" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin \
    DEBIAN_FRONTEND=noninteractive /bin/sh -ec '
    apt-get update
    apt-get install -y --no-install-recommends \
        dbus-x11 fonts-dejavu-core libgtk-3-0t64 libgl1 libglx-mesa0 libegl1 \
        libgl1-mesa-dri libglu1-mesa libgstreamer1.0-0 libgstreamer-plugins-base1.0-0 \
        libwebkit2gtk-4.1-0 libwayland-server0 locales xdg-utils
    localedef -i en_GB -f UTF-8 en_GB.UTF-8
    localedef -i en_US -f UTF-8 en_US.UTF-8
'
touch "$ubuntu_root/.qidi-studio-ready"
printf '%s\n' 'Ubuntu runtime ready. Run ./install.sh from your desktop account.'
