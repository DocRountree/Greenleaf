# Greenleaf design decisions

The source of truth for what Greenleaf is. Update this file when a decision changes.

## Identity

| Item | Value |
| --- | --- |
| Name | Greenleaf |
| os-release ID | `greenleaf` (`ID_LIKE=arch`) |
| Tagline | A dwm-flavored Arch spin |
| Accent color | `#405c28` |
| Versioning | Date-based rolling, `YYYY.MM.DD` |
| ISO label | `GREENLEAF_YYYYMM` |
| Installer slideshow | Simple text slides about the distro |

## Architecture rule

Anything that must exist on an **installed** system ships inside a Greenleaf package
(`greenleaf-base`, `dwm-greenleaf`, `st-greenleaf`, `dmenu-greenleaf`,
`dwmblocks-greenleaf`). The archiso
`airootfs/` holds **live-only** files (live user, SDDM autologin, installer launcher).

The reason: there are two install modes (copy the live image, or download fresh packages).
Only packages reach a fresh install, so only packages may carry the real configuration.

## Live session

| Item | Decision |
| --- | --- |
| Login | SDDM, autologin as user `live` into the dwm session |
| Installer launch | Autostart on login, dmenu entry, `Alt+Shift+I`, hint in the status bar |
| Screensaver | Not started in the live session |

## Installed system

| Item | Decision |
| --- | --- |
| Login | TTY login, then `startx` (no display manager); SDDM removed after install |
| Session | `~/.xinitrc` runs `greenleaf-session`, which sets up the desktop and execs dwm |
| dwm modifier | Alt (unchanged) |
| Kept personal touches | st transparency 0.8, picom, xscreensaver |
| Status bar | `dwmblocks-greenleaf`: CPU, GPU (NVIDIA only), memory, network down/up speed, volume, and the date and time centred in the bar. Every block is clickable (usage views, mute/scroll volume, addresses, calendar); numbers are fixed-width so the bar never shifts |
| Terminal | st with scrollback (2000 lines; mouse wheel or Shift+PageUp/PageDown, the wheel still reaches less/vim) |
| Frozen-session rescue | `dwm-rescue` service (in `greenleaf-base`, enabled by preset): Ctrl+Alt+Delete restarts dwm in place, windows stay open; a snapshot goes to `/var/log/dwm-rescue/` |
| Kernel/driver updates | Held back from `pacman -Syu`/`yay` (`/etc/pacman.d/held-updates.conf`, included from `pacman.conf`) and installed by `held-updates.service` while shutting down or rebooting, so a running system never has a new kernel or NVIDIA driver on disk that doesn't match the one loaded. After an upgrade pacman says what is waiting; `held-updates --list` shows it too |
| System tray | dwm systray patch, right side of the bar, follows the selected monitor |
| Dropped | Wallpaper slideshow over `~/Pictures`; sxhkd autostart (package stays installed) |
| Display | Auto-detect (`xrandr --auto`) plus `arandr` for manual layouts |
| Wallpapers | A curated folder supplied by the user → `greenleaf/wallpapers/`; falls back to solid accent color |
| Audio | PulseAudio (`pulseaudio`, `pulseaudio-alsa`, `pulseaudio-bluetooth`), same as the reference desktop; the bar and media keys use `pactl` |
| Network | NetworkManager with `nm-applet` |

## Installer (Calamares)

Before Calamares: install method (offline / online), then the graphics driver if there is an
NVIDIA GPU. Calamares screens: Welcome → Location → Keyboard → Partitions → Users → Summary →
Install → Finish

| Item | Decision |
| --- | --- |
| Install method | User chooses offline (copy live image) or online (fresh packages) |
| Filesystem | ext4 |
| Swap | zram (`zram-generator`) |
| Bootloader | GRUB |
| GPU drivers | Auto-detect the GPU; if NVIDIA, the user chooses open (nouveau/Mesa) or NVIDIA (`nvidia-open`) |
| Microcode | Auto-pick `intel-ucode` / `amd-ucode` |
| Partitioning | Erase disk, install alongside, replace a partition, manual — all offered |
| Encryption | LUKS offered (LUKS1, so GRUB can unlock an encrypted `/boot`); a keyfile in the initramfs means the passphrase is asked once, at GRUB |
| Dual boot | os-prober enabled |
| User groups | `wheel,audio,video,input,storage` |
| Autologin checkbox | Hidden |
| Root password | Same as user password (the "use the same password" box starts ticked) |
| Mirrors | Ranked with `reflector` before online installs |

### How the install-method choice works

Calamares can't change its install steps partway through a run. So `greenleaf-installer`
shows a small dialog first ("Offline" / "Online") and then starts Calamares with the
matching config directory (`/etc/calamares/offline` or `/etc/calamares/online`). Both use the
same screens and branding. Only the install job sequence differs.

- **Offline:** `unpackfs` copies the mounted live image (`/run/archiso/airootfs`, which is
  still there when archiso copied the image to RAM and unmounted the USB stick). Then
  `greenleaf-install-job offline` copies the kernel from `/usr/lib/modules`, deletes the
  live-only files, removes the live-only packages (Calamares, SDDM, archiso boot tooling),
  the unused GPU driver and the other CPU's microcode, makes a fresh pacman keyring, and
  writes a mirror list. `removeuser` deletes the `live` user.
- **Online:** `greenleaf-install-job online` ranks mirrors with `reflector`, refreshes the
  live keyring, and `pacstrap`s the package list. Arch packages come from the mirrors;
  Greenleaf's own and the AUR-built ones from the `[greenleaf]` repo copied onto the ISO
  (`/opt/greenleaf/repo`).
- Both then run the usual Calamares jobs (locale, keyboard, fstab, mkinitcpio, users,
  services, GRUB).

### Where the installer lives

| Path | What it is |
| --- | --- |
| `calamares/common/` | Branding (logo, slideshow) and module configs both modes share |
| `calamares/offline/`, `calamares/online/` | Each mode's `settings.conf` (job sequence) and its own module configs |
| `profile/airootfs/usr/local/bin/greenleaf-installer` | The launcher: method and driver dialogs, then Calamares |
| `profile/airootfs/usr/local/bin/greenleaf-install-job` | The install steps Calamares can't do itself |

`calamares -c DIR` reads everything (settings, module configs, branding, QML) from DIR only,
so `tools/build-iso.sh` assembles each `/etc/calamares/<mode>/` completely: Calamares' stock
module configs, then `calamares/common/`, then `calamares/<mode>/`, plus a `qml` link. It also
writes the package lists to `/usr/share/greenleaf/installer/`: live-only packages are listed
in `build-iso.sh`, and the online list is `profile/packages.x86_64` minus those, minus the
GPU driver and microcode (added per machine).

### How the GPU choice works

- ISO boot menu: "Greenleaf (open drivers)" and "Greenleaf (NVIDIA drivers)", so the live
  session itself works on either.
- Installer: `greenleaf-installer` checks `lspci` for an NVIDIA display device. Only then
  does it ask "NVIDIA's driver (nvidia-open)" or "open-source (nouveau)", preselecting
  whichever the live session booted with. `nvidia-open` + `nvidia-utils` are installed only
  when the user picked them (the offline install removes them otherwise).
- The question is asked before Calamares rather than on a Calamares "Software" screen: the
  AUR `calamares` package is built without the `packagechooser` module.

## Look: dark everywhere

- **Dark preference:** `color-scheme='prefer-dark'` (gsettings override in greenleaf-base).
  `xdg-desktop-portal-gtk` passes it on, so Firefox, Chromium, libadwaita apps and websites
  (`prefers-color-scheme`) all go dark.
- **GTK 3 theme `Greenleaf-Dark`:** GTK's own Adwaita-dark, recoloured by
  `tools/make-gtk-theme.py` so window backgrounds match dwm's bar (`#1B2419`) and the
  selection is Greenleaf green. It is generated, not hand-made, so it stays complete
  across GTK updates (rerun the script and commit the output).
- **GTK 4 / libadwaita** ignores GTK 3 themes, so `/etc/skel/.config/gtk-4.0/gtk.css` sets
  libadwaita's colour variables to the same palette.
- **Qt** apps use `QT_QPA_PLATFORMTHEME=gtk3` (set in `greenleaf-session`) to borrow the
  GTK colours, with no extra packages.
- **Cursors:** Breeze (`breeze-cursors`, no KDE dependencies), through gsettings,
  GTK `settings.ini` and `XCURSOR_THEME`.

## Software

The package list is `profile/packages.x86_64`, generated from the package picker (74 of 161
explicit packages, plus distro plumbing). Changes from the picker:

- `pulseaudio` kept; `pulseaudio-alsa` and `pulseaudio-bluetooth` added
- added: `networkmanager`, `network-manager-applet`, `arandr`, `amd-ucode`, `reflector`,
  installer and live-boot tooling
- `nvidia-open`/`nvidia-utils` stay on the ISO but install only by choice (see above)

AUR packages, built into the local `[greenleaf]` repo: see `packages/aur.list`.

## Builds and releases

- **Automatic:** GitHub Actions rebuilds the `[greenleaf]` repo and the ISO in a privileged
  `archlinux:base-devel` container and publishes them as the latest release, the same files
  as a hand-made release (ISO in equal parts under 2 GiB, packages, `greenleaf.db`,
  SHA256SUMS, notes). Triggers: a push to `main` touching what goes into the build, the 1st
  of each month (Arch's own ISO cadence, so offline installs aren't months behind), and by
  hand. Release tags are the ISO date; a second build the same day gets `-2`, and so on.
- **AUR packages are pinned** to their reviewed commit in `packages/aur.list`. CI can't
  review a PKGBUILD, so it only builds pinned commits. A weekly job opens an issue when the
  AUR has moved on; `tools/build-repo.sh --review` is how a new commit gets accepted.
- Old releases are kept: the README's repo instructions point at a specific release.

## Notes and open items

- **st:** `st-greenleaf` and `~/st` both build upstream st (688f70a) with the official alpha
  and scrollback patches (`st/` in this repo has the patches, `config.h` and the resulting `st.c`).
- **System tray:** dwm-greenleaf includes the official systray patch (`dwm-systray-6.8.diff`,
  three hunks adapted by hand to sit on top of the fibonacci and gaps patches), so `nm-applet`
  shows in the bar. Settings are the `systray*` lines in `packages/dwm-greenleaf/config.h`.
- **google-earth-pro:** not shipped. Google's terms don't allow redistributing it, and the
  ISO and package repo are public, so users install it from the AUR (`yay -S google-earth-pro`).
