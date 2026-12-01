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
cat greenleaf-*-x86_64.iso.part0 greenleaf-*-x86_64.iso.part1 > greenleaf.iso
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
```

| Path | Contents |
| --- | --- |
| `calamares/` | Installer configuration and branding |
| `packages/` | PKGBUILDs for Greenleaf's packages; `aur.list` names the AUR packages built into the repo |
| `profile/` | archiso profile (package list, boot menus, live-session files) |
| `wallpapers/` | Wallpapers shipped with the distro |
| `tools/` | Build scripts |
| `docs/decisions.md` | Design decisions and their reasons |

## License

Greenleaf's own files are public domain ([CC0](LICENSE)). The suckless programs and patches
keep their upstream MIT/X licenses.

Google Earth Pro isn't included because its terms forbid redistribution; install it with
`yay -S google-earth-pro`.
