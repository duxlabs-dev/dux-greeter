# DMS Greeter

<div align="center">
  <a href="https://duxlabs.dev">
    <img src="assets/danklogo.svg" alt="DMS Greeter" width="200">
  </a>

### A greetd login screen with the Dux Shell aesthetic

Built with [Quickshell](https://quickshell.org/) and [Go](https://go.dev/)

[![Documentation](https://img.shields.io/badge/docs-duxlabs.dev-9ccbfb?style=for-the-badge&labelColor=101418)](https://duxlabs.dev/docs/dms-greeter)
[![GitHub stars](https://img.shields.io/github/stars/duxlabs-dev/dux-greeter?style=for-the-badge&labelColor=101418&color=ffd700)](https://github.com/duxlabs-dev/dux-greeter/stargazers)
[![GitHub License](https://img.shields.io/github/license/duxlabs-dev/dux-greeter?style=for-the-badge&labelColor=101418&color=b9c8da)](https://github.com/duxlabs-dev/dux-greeter/blob/master/LICENSE)
[![AUR version (git)](<https://img.shields.io/aur/version/dux-greeter-git?style=for-the-badge&labelColor=101418&color=9ccbfb&label=AUR%20(git)>)](https://aur.archlinux.org/packages/dux-greeter-git)
[![Discord](https://img.shields.io/badge/discord-join?style=for-the-badge&logo=discord&logoColor=ffffff&label=discord&labelColor=101418&color=5865f2)](https://discord.gg/ppWTpKmPgT)
[![Ko-Fi donate](https://img.shields.io/badge/donate-kofi?style=for-the-badge&logo=ko-fi&logoColor=ffffff&label=ko-fi&labelColor=101418&color=f16061&link=https%3A%2F%2Fko-fi.com%2Fduxlabs)](https://ko-fi.com/duxlabs)

</div>

DMS Greeter is a login screen for [greetd](https://github.com/kennylevinsen/greetd) that looks and behaves like the [Dux Shell](https://github.com/duxlabs-dev/dux-shell) lock screen. It ships as a single `dms-greeter` binary with the Quickshell UI embedded, runs under niri, Hyprland, Sway, Scroll, Miracle WM, labwc, MangoWC, or Aqueous, and syncs your DMS theme, wallpaper, and settings so the login screen matches your desktop. The lock screen widgets you arrange in DMS (clock, date, password field, status row, power button, with their styles and positions) render the same way here; desktop plugins and notifications stay on the lock screen.

## Repository Structure

This is a monorepo containing both the greeter interface and the core backend:

```
dank-greeter/
├── quickshell/         # QML-based greeter interface
│   ├── Modules/Greetd/ # Login screen, user picker, session selection
│   ├── Services/       # Read-only status (network, battery, audio, weather)
│   ├── Widgets/        # Dank UI controls
│   ├── Common/         # Shared resources, themes, and i18n
│   ├── DCommon/     # → symlink into the dux-qml-common submodule
│   └── translations/   # POEditor-managed string catalogs
├── dux-qml-common/    # Shared DMS widget library (git submodule)
├── core/               # Go backend and CLI
│   ├── cmd/dms-greeter/# CLI entrypoint and greeter launcher
│   └── internal/       # Compositor launcher, greetd config, sync, PAM
├── distro/             # Distribution packaging + NixOS module
├── assets/             # sysusers/tmpfiles, AppArmor profile, sample configs
└── Makefile            # Build, install, and dev targets
```

## Installation

### Arch Linux (AUR)

```bash
yay -S dux-greeter-git
```

### Debian / openSUSE

Official packages are available from the [Dux Labs OBS repository](https://software.opensuse.org/download/package?package=dux-greeter&project=home%3AAvengeMedia%3Adanklinux). Add the repo for your distribution, then install **`dux-greeter`** (stable) or **`dux-greeter-git`** (master; Conflicts with stable):

```bash
# Debian 13
sudo apt install dux-greeter
# sudo apt install dux-greeter-git

# openSUSE Tumbleweed
zypper install dux-greeter
# zypper install dux-greeter-git
```

Ubuntu uses the same package names from [`ppa:avengemedia/danklinux`](https://launchpad.net/~avengemedia/+archive/ubuntu/danklinux). See the [Installation guide](https://duxlabs.dev/docs/dms-greeter/installation) for full repository setup.

### Fedora / RHEL / Rocky / Alma

```bash
sudo dnf copr enable avengemedia/danklinux
sudo dnf install dux-greeter
```

For the latest development build from `master` (Conflicts with the stable package):

```bash
sudo dnf copr enable avengemedia/danklinux
sudo dnf install dux-greeter-git
```

### Void Linux

```bash
echo 'repository=https://void.duxlabs.dev/dux-repo/current' | sudo tee /etc/xbps.d/dux.conf
sudo xbps-install -S dux-greeter
# sudo xbps-install -S dux-greeter-git   # master snapshots; Conflicts with stable
```

The packages create the greeter user (via `systemd-sysusers` for atomic/immutable compatibility, with package script fallback), set up directories and permissions, and apply SELinux contexts where relevant.

After installing from any package:

```bash
dms-greeter enable   # point greetd at dms-greeter
dms-greeter sync     # sync your DMS theme to the login screen
```

Or run `dms-greeter install` for interactive setup - it installs greetd where needed and writes `/etc/greetd/config.toml` for you.

### From Source

```bash
git clone --recurse-submodules https://github.com/duxlabs-dev/dux-greeter.git
cd dux-greeter
make
sudo make install
```

`make` uses an installed dux-qt-runtime. When there is none, it builds the runtime
from the `dux-qt-runtime` submodule and embeds it in `dms-greeter`, which needs
CMake, Ninja and its [build dependencies](https://github.com/duxlabs-dev/dux-qt-runtime/blob/master/BUILD.md#dependencies),
and a rebuild after every Qt update.

Already cloned without submodules? Run `git submodule update --init` first -
the shared widget library ([dux-qml-common](https://github.com/duxlabs-dev/dux-qml-common))
is vendored as a submodule and the build fails without it.

Then create the greeter user and cache directory if your setup doesn't have them:

```bash
sudo groupadd -r greeter
sudo useradd -r -g greeter -d /var/lib/greeter -s /bin/bash -c "System Greeter" greeter
sudo mkdir -p /var/lib/greeter /var/cache/dms-greeter
sudo chown greeter:greeter /var/lib/greeter /var/cache/dms-greeter
sudo chmod 2770 /var/cache/dms-greeter
```

And finish with `dms-greeter enable && dms-greeter sync`, or write `/etc/greetd/config.toml` yourself (see Usage).

At launch the embedded UI is unpacked read-only under the greeter cache
directory and verified against the binary on every start, so editing the
unpacked files has no effect. To run a modified copy of the UI, point
dms-greeter at any directory containing a `shell.qml` with `-c <dir>` or the
`DMS_GREETER_SHELL_DIR` environment variable - there is no implicit filesystem
lookup otherwise.

### NixOS

Add the repo to your flake inputs, then:

```nix
imports = [
  inputs.dank-greeter.nixosModules.default
];

programs.dms-greeter = {
  enable = true;
  compositor.name = "niri"; # or hyprland, sway, labwc, mango, scroll, miracle, aqueous
  configHome = "/home/user"; # copies that user's DMS settings (and wallpaper) into the greeter data directory before greetd starts
};
```

For Aqueous supplied by a separate flake or overlay, set
`programs.dms-greeter.compositor.package` to that package. Otherwise the module
uses `programs.aqueous.package` when available, falling back to `pkgs.aqueous`.

### Requirements

- [greetd](https://github.com/kennylevinsen/greetd)
- dux-qt-runtime, the Dux build of [Quickshell](https://quickshell.org) that runs the UI (the `dux-qt-runtime` package, `libdux-qt-runtime0` on Debian and Ubuntu). The greeter refuses to start without it. A source build embeds it when it is not installed, see [From Source](#from-source).
- One of the supported compositors
- Go 1.26+ (build only - the binary is pure Go, no CGO)

## Features

**DMS Sync**
`dms-greeter sync` copies your Dux Shell theme, wallpaper, and settings
into the greeter cache, so the login screen matches your desktop. Greeter
options live in DMS under **Settings → Greeter** - the greeter itself only
reads the synced files. Sync also carries your keyboard layout (`XKB_DEFAULT_*`)
and locale to the login screen, read from your session and, when labwc runs the
greeter, from labwc's `environment` file.

**Multi User**
Log in as any system user, with per-user themes and profile images in the user
picker.

**Multiple Compositors**
One binary launches the greeter under niri, Hyprland, Sway, Scroll,
Miracle WM, labwc, MangoWC, or Aqueous, generating the compositor config on the fly.

**Session Memory**
Remembers the last selected session and user. Disable via the
`greeterRememberLastSession` and `greeterRememberLastUser` settings, or the
`--no-save-session` / `--no-save-username` flags.

**Fingerprint & Security Keys**
Optional fingerprint (`pam_fprintd`) and U2F (`pam_u2f`) login, managed
through `/etc/pam.d/greetd`. When greetd ships only `/usr/lib/pam.d/greetd`,
the greeter reads that file and copies it to `/etc` only while a factor is on.
Existing custom PAM configuration is respected.

**Localized**
User-facing strings are translatable and managed through POEditor.

## Usage

greetd runs the greeter through `/etc/greetd/config.toml`:

```toml
[terminal]
vt = 1

[default_session]
user = "greeter"
command = "/usr/bin/dms-greeter --command niri"
```

The launcher takes care of the compositor side:

```bash
dms-greeter --command niri
dms-greeter --command hyprland
dms-greeter --command sway
dms-greeter --command mangowc
dms-greeter --command aqueous
dms-greeter --command aqueous -C /etc/greetd/aqueous.toml
dms-greeter --command niri -C /path/to/custom-niri.kdl
dms-greeter --command niri --remember-last-user false --remember-last-session false
```

## Configuration

### Compositor

niri and Hyprland have greeter config managed by `dms-greeter sync`:

- niri: `dms-greeter sync` writes the generated greeter config to `/etc/greetd/niri/config.kdl`. Add local manual tweaks in `/etc/greetd/niri_overrides.kdl`.
- Hyprland: `dms-greeter sync` copies DMS's `~/.config/hypr/dms/outputs.lua` to `/etc/greetd/hypr/outputs.lua`. The greeter loads it before any `-C` config so your custom monitor rules take precedence.
- Aqueous: the launcher starts `aqueous` directly with XWayland disabled and stops it when Quickshell exits. `-C` selects a greeter TOML file used for WM, layout, input, rules, and outputs. Keep desktop autostarts and application shortcuts out of this file; the default disables application, screenshot, lock, and overview shortcuts.
- labwc: the launcher starts `labwc` with its own config directory, so `~/.config/labwc` and `/etc/xdg/labwc` (including `autostart`) are not read, and labwc's built-in key and mouse bindings are off. To customize the greeter, create `/etc/greetd/labwc` with your own `rc.xml`, `environment`, or `autostart`. `-C` selects only the `rc.xml`.
- Other compositors use a launcher-generated config by default. For a custom compositor config, add `-C /path/to/config` to the `dms-greeter` command in `/etc/greetd/config.toml`.
- Hyprland: requires Hyprland 0.55 or newer. A `-C` config must be Lua (see `assets/examples/dms-hypr.lua`); the launcher appends the greeter launch to it. A hyprlang config is ignored with a warning and the built-in config is used.

### Personalization

The greeter is personalized with wallpapers, themes, weather, and clock formats the same way as DMS itself.

**Single user:** run `dms-greeter sync` and you're done.

**Multi-user systems:** one **main admin** runs full sync once to set up greetd and the shared cache (`dms-greeter sync`, or `dms-greeter sync --local` when developing from a checkout). **Every other account** - including other admins - should only run:

```bash
dms-greeter sync --profile
```

Before that, an administrator must add each user to the `greeter` group in DMS **Settings → Users** (greeter toggle) or with `sudo usermod -aG greeter <username>`. Each added user must log out and back in before `--profile` will work.

Per-user settings are stored under `/var/cache/dms-greeter/users/<username>/` for the login picker; the root cache remains the default fallback and is owned by whoever ran full sync.

### Local development

Run `dms-greeter sync --local` from a `dank-greeter` checkout to build its Go launcher with the checkout's QML embedded. The development binary is installed separately at `/usr/local/bin/dms-greeter-local`; the package-owned `/usr/bin/dms-greeter` is not replaced. Re-run the command after Go, QML, or `dux-qml-common` changes. Run `dms-greeter sync` without `--local` to point greetd back at the packaged binary.

The `dux-qml-common` submodule must be initialized (`git submodule update --init dux-qml-common`). `dankgo` is consumed at the version pinned in `core/go.mod`; use a Go workspace or `replace` directive explicitly when testing a local `dankgo` checkout.

**Manual method:** if you want greeter settings to always mirror your shell:

```bash
# Add yourself to the greeter group
sudo usermod -aG greeter $USER

# Set ACLs to allow greeter user to traverse your home directory
setfacl -m u:greeter:x ~ ~/.config ~/.local ~/.cache ~/.local/state

# Set group permissions on DMS directories
sudo chgrp -R greeter ~/.config/dms ~/.local/state/dms ~/.cache/quickshell
sudo chmod -R g+rX ~/.config/dms ~/.local/state/dms ~/.cache/quickshell

# Create symlinks for theme files
sudo ln -sf ~/.config/dms/settings.json /var/cache/dms-greeter/settings.json
sudo ln -sf ~/.local/state/dms/session.json /var/cache/dms-greeter/session.json
sudo ln -sf ~/.cache/dms/dms-colors.json /var/cache/dms-greeter/colors.json

# Logout and login for group membership to take effect
```

The cache directory location can be overridden with `--cache-dir` (default `/var/cache/dms-greeter`). It should be owned by `<greeter-user>:<greeter-group>` with `2770` permissions; if the greeter user doesn't exist yet, sync falls back to `root:<greeter-group>`.

### Fingerprint authentication

Install your distribution's fingerprint service and PAM integration before enabling it. On Fedora the native stack is:

```bash
sudo dnf install fprintd fprintd-pam
fprintd-enroll
```

After enrollment, enable fingerprint login in DMS **Settings → Greeter**. The toggle applies the PAM configuration on the next `dms-greeter sync`; use `dms-greeter sync --auth` to apply authentication configuration alone.

greetd tries fingerprint and password sequentially. Managed PAM allows two scans for up to ten seconds before password fallback. Existing distro PAM policy takes precedence, so fallback timing can differ.

Verify enrollment with `fprintd-list "$USER"`; pass a token such as `fprintd-enroll -f right-thumb` to enroll a specific finger. Security keys similarly require `pam_u2f` setup and key registration before enabling the login toggle.

If `fprintd-enroll` reports **No devices available**, check the [libfprint supported devices list](https://fprint.freedesktop.org/supported-devices.html). Some Validity/Synaptics readers are not supported by the native stack regardless of distribution; the [open-fprintd](https://github.com/uunicorn/open-fprintd) service with the [python-validity](https://github.com/uunicorn/python-validity) driver may work instead. Don't run the stock `fprintd` daemon alongside its replacement.

## Development

```bash
make dev     # fast build without the embedded UI
make run     # preview the greeter UI in your current session
make build   # release build with the UI embedded
make test    # run the Go test suite
```
