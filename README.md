# Greenleaf

A dwm-flavored Arch Linux spin: suckless tools, a clickable status bar, and a Calamares
installer. Accent colour `#405c28`.

## Features

- **dwm** 6.8 with gaps, fibonacci/spiral layouts, a system tray, clickable status text, and
  in-place restart (Alt+Ctrl+Shift+Q keeps every window open)
- **Status bar**: CPU, GPU (NVIDIA), memory, network, volume, and a centred clock. Click a
  block for details; scroll on the volume to change it
- **dmenu**: centred launcher with fuzzy and tag search ("notes" finds Mousepad)
- **st** with transparency and scrollback
- **Ctrl+Alt+Delete** restarts a frozen dwm without closing windows
- Dark theme throughout (GTK 3/4, Qt, websites), Breeze cursors
- PulseAudio, NetworkManager, zram swap, picom, xscreensaver

## Install

Download the ISO from [Releases](../../releases). It comes in two parts because of GitHub's
file size limit:

```bash
cat greenleaf-*-x86_64.iso.part* > greenleaf.iso
sha256sum greenleaf.iso   # compare with SHA256SUMS
```

Boot it (choose the "NVIDIA drivers" entry for an NVIDIA card). The installer opens on its
own, or press `Alt+Shift+I`. Choose:

- **Offline** to copy the live system (no internet needed), or **Online** to download the
  newest packages
- the **graphics driver**, if you have an NVIDIA GPU: `nvidia-open` (GTX 16xx / RTX and
  newer) or nouveau

Calamares then handles partitioning (erase, alongside another OS, or manual; optional LUKS
encryption) and your user account. The root password is set to your password.

There's no login screen: log in on the console and run `startx`.

## Package repo

Greenleaf's packages also work on an existing Arch install:

```ini
# /etc/pacman.conf
[greenleaf]
SigLevel = Optional TrustAll
Server = https://github.com/DocRountree/Greenleaf/releases/download/<release>
```

## Build

```bash
sudo pacman -S --needed archiso base-devel git qemu-desktop
tools/build-repo.sh        # builds the [greenleaf] repo into build/repo/
sudo tools/build-iso.sh    # builds the ISO into build/out/
run_archiso -u -i build/out/greenleaf-*.iso
tools/make-release.sh      # release files into build/release/ (--publish to publish them)
```

GitHub Actions does all of this on its own and publishes the result as the latest release
(`.github/workflows/build.yml`): whenever `packages/`, `profile/`, `calamares/`,
`wallpapers/` or the build scripts change on `main`, on the 1st of each month so the ISO has
current Arch packages, and on demand from the Actions tab.

AUR packages are built at the commit recorded in `packages/aur.list`, so nothing unreviewed
gets in. A weekly check (`.github/workflows/aur-check.yml`) keeps an "AUR updates to review"
issue open while newer commits exist. `tools/build-repo.sh --review` shows the PKGBUILD
changes and records the ones you accept; pushing `aur.list` then rebuilds and publishes.

| Path | Contents |
| --- | --- |
| `calamares/` | Installer configuration and branding |
| `packages/` | PKGBUILDs for Greenleaf's packages; `aur.list` names the AUR packages built into the repo and their reviewed commits |
| `profile/` | archiso profile (package list, boot menus, live-session files) |
| `wallpapers/` | Wallpapers shipped with the distro |
| `tools/` | Build, release and AUR-check scripts |
| `.github/workflows/` | Automatic builds and releases, weekly AUR check |
| `docs/decisions.md` | Design decisions and their reasons |

## License

Greenleaf's own files are public domain ([CC0](LICENSE)). The suckless programs and patches
keep their upstream MIT/X licenses.

Google Earth Pro isn't included because its terms forbid redistribution; install it with
`yay -S google-earth-pro`.
