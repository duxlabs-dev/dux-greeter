# Dux Greeter (dms-greeter)

![The greetd login screen with a Dux wallpaper and clock](docs/screenshots/greeter.png)

[![Documentation](https://img.shields.io/badge/docs-duxlabs.dev-9ccbfb?style=for-the-badge&labelColor=101418)](https://duxlabs.dev/docs/dms-greeter)
[![GitHub stars](https://img.shields.io/github/stars/duxlabs-dev/dux-greeter?style=for-the-badge&labelColor=101418&color=ffd700)](https://github.com/duxlabs-dev/dux-greeter/stargazers)
[![GitHub License](https://img.shields.io/github/license/duxlabs-dev/dux-greeter?style=for-the-badge&labelColor=101418&color=b9c8da)](https://github.com/duxlabs-dev/dux-greeter/blob/master/LICENSE)
[![AUR version (git)](<https://img.shields.io/aur/version/dux-greeter-git?style=for-the-badge&labelColor=101418&color=9ccbfb&label=AUR%20(git)>)](https://aur.archlinux.org/packages/dux-greeter-git)
[![Discord](https://img.shields.io/badge/discord-join?style=for-the-badge&logo=discord&logoColor=ffffff&label=discord&labelColor=101418&color=5865f2)](https://discord.gg/ppWTpKmPgT)
[![Ko-Fi donate](https://img.shields.io/badge/donate-kofi?style=for-the-badge&logo=ko-fi&logoColor=ffffff&label=ko-fi&labelColor=101418&color=f16061&link=https%3A%2F%2Fko-fi.com%2Fduxlabs)](https://ko-fi.com/duxlabs)

greetd greeter from Dux Labs

`dms-greeter` runs before you log in. You can set it up from the Greeter tab in DMS and use the same wallpaper, colors and keyboard layout you have on your desktop.

On a shared computer, each user can have their own theme.

## Install

Install `dux-greeter` using the [instructions for your distro](https://duxlabs.dev/docs/dms-greeter/installation).

**The next step replaces your current display manager.** When you're ready to switch, run this as your regular user.

```sh
dms-greeter install
```

If you already selected the greeter in the Dux installer, check `dms-greeter status` first. On NixOS, use the [NixOS module](https://duxlabs.dev/docs/dms-greeter/nixos).

### Dependencies

The greeter runs on greetd, [dux-qt-runtime](https://github.com/duxlabs-dev/dux-qt-runtime) and a supported Wayland compositor.

## Usage

### CLI

```sh
dms-greeter status
dms-greeter --help
```

Once it's set up, run `dms-greeter sync` as your regular user to sync your theme. On a shared machine, have one admin do the initial sync. Other users in the greeter group can run `dms-greeter sync --profile` to update just their profile.

[Configuration](https://duxlabs.dev/docs/dms-greeter/configuration) covers monitors, session selection and per-user settings. NixOS has its [own setup](https://duxlabs.dev/docs/dms-greeter/nixos).

## Contributing

For setup questions, [open an issue](https://github.com/duxlabs-dev/dux-greeter/issues) with your distro and display manager. PRs are welcome. Tell us which compositor the greeter runs under. It can be different from the one you log into.

## License

[MIT](LICENSE) · Copyright © 2026–2027 Dux Labs
