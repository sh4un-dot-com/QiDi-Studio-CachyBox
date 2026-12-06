# QiDi‑Studio‑CachyBox
### QiDi Studio: CachyOS Container Edition

This repository contains installer scripts and container configuration that make it simple to run **QiDi Studio** inside a lightweight Ubuntu 24.04 LTS container using **Distrobox** and **Podman**. The container approach protects you from library incompatibilities on rolling‑release distros such as CachyOS while still providing native GPU acceleration.

On [FreeBSD](#freebsd), the installer runs the same Ubuntu 24.04 AppImage through Linuxulator with software rendering.

---

## Features

* **Latest Release Resolution:** Resolves the latest QiDi Studio Ubuntu 24 AppImage from the official GitHub releases by default, with overrides available via `--url` or `QIDI_URL`.
* **Hardware-Aware Detection:** Automatically identifies Nvidia, AMD, or Intel GPUs and sets up the correct driver stack.
* **Manual Hardware Override:** Allows users to force a specific driver stack (Nvidia, AMD, Intel, or Generic) during setup.
* **Image Source Selection:** Choose between pulling a standard image from DockerHub or building a locally optimized image via specific `Containerfiles`.
* **Automatic Resource Management (Auto‑Stop):** The container shuts down (`distrobox stop`) as soon as the QiDi Studio window is closed.
* **Desktop Integration:** Clean integration into your application menu with corrected icon paths and categories.
* **Robust Network Handling:** Retries the installation with a DNS workaround if network resolution fails.

---

## Prerequisites

For the Linux installer, ensure your host system has the following installed:

* **Podman** (Container Engine)
* **Distrobox** (Container Integration Tool)
* **curl** (for downloading releases)
* **nvidia-container-toolkit** and a generated CDI spec such as `/etc/cdi/nvidia.yaml` (Only if you are using the Nvidia container path)

---

## Installation

These steps cover Linux. See [FreeBSD](#freebsd) for host setup on that platform.

1. **Clone the repository:**

   ```bash
   git clone https://github.com/AkitaEngineering/QiDi-Studio-CachyBox.git
   cd QiDi-Studio-CachyBox
   ```

2. **Run the default Bash installer:**

   Bash is the default and recommended install path:
   ```bash
   chmod +x install.sh
   ./install.sh
   ```

   If you specifically want the Fish variant instead:
   ```bash
   chmod +x install.fish
   ./install.fish
   ```

3. **Answer the interactive prompts.**

   The installer will:
   * detect your GPU and let you override the driver stack (Nvidia/AMD/Intel/Generic),
   * optionally build a custom container image or pull a prebuilt one,
   * resolve the latest QiDi Studio Ubuntu 24 AppImage unless you override it,
   * download that AppImage and register it with Distrobox.

   Once complete the application will appear in your desktop menu; closing the window automatically stops the container.

---

## FreeBSD

Experimental support targets FreeBSD 15.1 or later on amd64. Linuxulator runs the extracted Ubuntu 24.04 AppImage in a dedicated Ubuntu chroot at `/compat/qidi-studio`. The desktop app uses X11 or Xwayland with Mesa software rendering. Allow several GiB for the Ubuntu packages and app.

### Set up the host

Run these commands as root from the repository. The setup enables the Linux ABI, allows unprivileged `chroot -n`, and installs the Ubuntu runtime packages.

```sh
pkg install debootstrap jq
sh freebsd/setup.sh
```

The setup mounts the host's `/home` and `/tmp` inside Ubuntu so QiDi Studio can see your models, profiles, and X11 socket. If your home directory is elsewhere, mount it at the same absolute path inside the chroot before running the user installer and adjust the `/home` entry below.

To keep this working after reboot, add `security.bsd.unprivileged_chroot=1` to `/etc/sysctl.conf` and add these mounts to `/etc/fstab` once.

```fstab
devfs      /compat/qidi-studio/dev      devfs      rw,late                       0 0
tmpfs      /compat/qidi-studio/dev/shm  tmpfs      rw,late,size=1g,mode=1777      0 0
fdescfs    /compat/qidi-studio/dev/fd   fdescfs    rw,late,linrdlnk               0 0
linprocfs  /compat/qidi-studio/proc     linprocfs  rw,late                       0 0
linsysfs   /compat/qidi-studio/sys      linsysfs   rw,late                       0 0
/tmp       /compat/qidi-studio/tmp      nullfs     rw,late                       0 0
/home      /compat/qidi-studio/home     nullfs     rw,late                       0 0
```

See the [FreeBSD Handbook's Linux binary compatibility chapter](https://docs.freebsd.org/en/books/handbook/linuxemu/) for more on these mounts.

### Install, upgrade, and remove QiDi Studio

Run these commands as your desktop user. After installation, open **QIDI Studio** from the application menu or run `~/.local/bin/qidi-studio-freebsd`.

```sh
./install.sh --check
./install.sh
```

The Bash and Fish entry points both support `--check`, `--dry-run`, `--url URL`, `QIDI_URL`, `--log-file PATH`, `--non-interactive`, and `--uninstall` on FreeBSD. Use an amd64 Ubuntu 24.04 AppImage when supplying a URL.

The Home tab and printer setup wizard rendered blank in testing on FreeBSD 15.1. You can open **Prepare** to enter the slicer workspace. To slice an existing 3MF project that already contains printer and filament settings, run this from the project directory under your home directory.

```sh
~/.local/bin/qidi-studio-freebsd --slice 1 --export-3mf sliced.3mf project.3mf
```

Close QiDi Studio before upgrading or removing it. Rerun `./install.sh` to upgrade, or use `./uninstall.sh` to remove the app and its desktop entry. The Ubuntu chroot stays available for reinstalling, and profiles in `~/.config/QIDIStudio` are kept by default.

---

## Command-Line Options

Use these flags on Linux when you want to validate a host, automate installs, or preselect the installer prompts.

| Flag | Scope | Description |
| :--- | :--- | :--- |
| `--check` | Bash / Fish | Run prerequisite and environment checks, then exit without installing. |
| `--dry-run` | Bash / Fish | Print the actions the installer would take without changing the system. |
| `--non-interactive`, `--yes`, `-y` | Bash / Fish | Accept defaults and skip interactive prompts. |
| `--uninstall` | Bash / Fish | Hand off to the matching uninstaller while preserving the selected container name and dry-run/non-interactive mode. |
| `--url URL` | Bash / Fish | Use a specific AppImage instead of resolving the latest Ubuntu 24 release. |
| `--container-name NAME` | Bash / Fish | Override the default container name, `qidi-studio`. |
| `--gpu 1-4` | Bash / Fish | Preselect the driver stack: `1` Nvidia, `2` AMD, `3` Intel, `4` Generic/software rendering. |
| `--image-source 1-2` | Bash / Fish | Choose the image source up front: `1` pull the standard Ubuntu 24 image, `2` build the matching local `containerfile.*`. |
| `--log-file PATH` | Bash / Fish | Write installer logs to a custom path instead of the default log location. |

### Example Automation Flows

```bash
./install.sh --check
./install.sh --non-interactive --gpu 2 --image-source 2
./install.sh --dry-run --container-name qidi-studio-test
```

```fish
./install.fish --non-interactive --url https://github.com/QIDITECH/QIDIStudio/releases/download/.../QIDIStudio.AppImage
```

### Common Non-Interactive Installs

Bash examples:

```bash
# AMD host: build the AMD-tuned local image
./install.sh --non-interactive --gpu 2 --image-source 2

# Intel host: build the Intel-tuned local image
./install.sh --non-interactive --gpu 3 --image-source 2

# Nvidia host: requires Podman CDI support
./install.sh --non-interactive --gpu 1 --image-source 2

# Preflight only: verify prerequisites and exit
./install.sh --check

# Dry run: preview the AMD install path without making changes
./install.sh --dry-run --non-interactive --gpu 2 --image-source 2
```

Fish equivalents:

```fish
# AMD host: build the AMD-tuned local image
./install.fish --non-interactive --gpu 2 --image-source 2

# Intel host: build the Intel-tuned local image
./install.fish --non-interactive --gpu 3 --image-source 2

# Nvidia host: requires Podman CDI support
./install.fish --non-interactive --gpu 1 --image-source 2

# Preflight only: verify prerequisites and exit
./install.fish --check

# Dry run: preview the AMD install path without making changes
./install.fish --dry-run --non-interactive --gpu 2 --image-source 2
```

The Nvidia example assumes `nvidia-container-toolkit` and a CDI spec such as `/etc/cdi/nvidia.yaml`; otherwise the installer falls back to Generic rendering in non-interactive mode.

---

## File Structure

| File | Purpose |
| :--- | :--- |
| `install.sh` | Default installer for Linux and FreeBSD. |
| `install.fish` | Optional Fish-shell installer variant. |
| `uninstall.sh` / `uninstall.fish` | Remove the installed app and its desktop integration. |
| `freebsd/` | Ubuntu chroot setup, per-user installation, and the FreeBSD desktop launcher. |
| `containerfile.amd`, `containerfile.intel`, `containerfile.nvidia` | Blueprints to build a local container image for AMD, Intel, or Nvidia hosts. |
| `docker-compose.yml` | Configuration for running QiDi Studio via `podman compose` or `docker compose`. |

---

## Functionality Summary

1. **GPU override:** Detects your GPU (e.g. AMD 7900XTX) but lets you pick a different stack if needed.
2. **Image source options:** Use a prebuilt image or build one locally for maximum compatibility.
3. **Auto‑stop launcher:** Exported desktop entry wraps the command so the container exits when the app closes.
4. **Icon fixup:** Removes `/run/host` prefixes from exported `.desktop` files to avoid broken icons.

---

## Advanced Usage: Podman‑Compose

You can bypass the installer and run the container manually.

1. Export the desired image and Containerfile variables:
   * Fish: `set -x QIDI_IMAGE qidi-custom-amd; set -x QIDI_CONTAINERFILE containerfile.amd`
   * Bash: `export QIDI_IMAGE=qidi-custom-amd; export QIDI_CONTAINERFILE=containerfile.amd`

2. Optional: override the AppImage URL if you need a specific release instead of the latest detected Ubuntu 24 build:
   * Fish: `set -x QIDI_URL https://github.com/QIDITECH/QIDIStudio/releases/download/.../QIDIStudio.AppImage`
   * Bash: `export QIDI_URL=https://github.com/QIDITECH/QIDIStudio/releases/download/.../QIDIStudio.AppImage`

3. Launch:
   ```bash
   podman compose up
   ```

On first launch, the compose setup builds the selected image if needed, resolves the latest Ubuntu 24 AppImage, and caches the extracted runtime under `~/.local/share/qidi-studio/`. On later runs it only refreshes that cache when the resolved release URL changes.

---

## Troubleshooting

* **DNS errors:** Installer retries with `--dns 1.1.1.1` if it cannot resolve hosts.
* **Nvidia install hangs at container creation:** Install `nvidia-container-toolkit`, generate a CDI spec such as `sudo nvidia-ctk cdi generate --output=/etc/cdi/nvidia.yaml`, then rerun the installer. Without CDI support, the installer falls back to Generic rendering.
* **FUSE errors:** The container installs `libfuse2*`; make sure you have FUSE permissions.
* **Broken icons:** Run `update-desktop-database ~/.local/share/applications` after install.

---

## FAQ

### Why use Distrobox?

QiDi Studio depends on specific library versions that can conflict on rolling‑release distros. Distrobox provides a stable Ubuntu environment while still presenting the app as native.

### Does the Linux container use GPU acceleration?

The Linux container passes the GPU through via Mesa/DRI or the Nvidia stack when configured for hardware rendering.

### Where are my settings stored?

Configurations persist in `~/.config/QIDIStudio/` on the host. They remain intact if you reinstall or recreate the container.

---

## Upgrading

To upgrade QiDi Studio or pick up changes from this repository, update this repo and rerun the installer with the same options you used originally.

```bash
git pull
./install.sh
```

The installer removes any existing container with the selected name, recreates it, and resolves the latest Ubuntu 24 QiDi Studio AppImage by default. Your profiles and settings are normally preserved because they live in `~/.config/QIDIStudio/` on the host.

If you installed with specific flags before, reuse them during the upgrade. Examples:

```bash
# Generic / software rendering
./install.sh --non-interactive --gpu 4 --image-source 1

# Rebuild a custom local image during upgrade
./install.sh --non-interactive --gpu 2 --image-source 2

# Pin a specific upstream AppImage instead of the latest release
./install.sh --url https://github.com/QIDITECH/QIDIStudio/releases/download/.../QIDIStudio.AppImage
```

Fish users can follow the same process with `./install.fish` and the same flags.

You only need to run the uninstaller first if you want a full clean reset. A normal upgrade does not remove your saved settings unless you explicitly choose that during uninstall.

---

## Uninstallation

Run `./uninstall.sh` to remove the container, images, and desktop entries.

If you specifically want the Fish variant, run `./uninstall.fish`.

You can also delegate to the matching uninstaller via `./install.sh --uninstall` or `./install.fish --uninstall`.

---

## License

The code and configuration in this repository remain available under the MIT License.

This fork preserves attribution to the original MIT-licensed work by Sascha Schüller and includes Akita Engineering's QiDi Studio adaptations, fixes, and release work under the same repository license.

QIDI Studio itself is proprietary software owned by QIDITECH and is not redistributed under the MIT License in this repository.

See [LICENSE.md](LICENSE.md) for the full attribution wording and the proprietary-software disclaimer.

---

## Credits

Original MIT-licensed work by Sascha Schüller. Adapted, fixed, and released for QiDi Studio by Akita Engineering.
