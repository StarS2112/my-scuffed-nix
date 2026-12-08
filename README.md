# my-scuffed-nix
# heavily assisted ( 30% ) by [Claude Code](https://claude.com/claude-code)
My NixOS config and dotfiles: a flake with Home Manager, the Umbriel compositor and the Noctalia shell.

<img width="1913" height="1079" alt="image" src="https://github.com/user-attachments/assets/a9e068e8-b168-4b1f-9b59-e96a2e3368bf" />


## What's in it

| | |
| :--- | :--- |
| **OS** | NixOS (unstable), flake-based, with [Home Manager](https://github.com/nix-community/home-manager) |
| **Compositor** | [Umbriel](https://github.com/noctalia-dev/umbriel) (Wayland, wlroots) |
| **Shell / bar / greeter** | [Noctalia](https://github.com/noctalia-dev/noctalia) |
| **Terminal** | kitty + fish + starship |
| **Kernel** | CachyOS via [nix-cachyos-kernel](https://github.com/xddxdd/nix-cachyos-kernel), or CachyOS's signed EAC kernel (see below) |
| **Audio** | PipeWire + EasyEffects |
| **Gaming** | Steam, Lutris, ProtonPlus, MangoHud, lsfg-vk, Epic Games Launcher |
| **Other** | OBS (with plugins), Brave, Vesktop, Dolphin/Kate (KDE apps), gpu-screen-recorder |

### Fortnite / Easy Anti-Cheat

Fortnite's anti-cheat needs a kernel signed by a key Epic trusts. This config can boot **CachyOS's
signed EAC kernel, unmodified**, as the main kernel (Secure Boot stays on). Setup, BIOS steps and
kernel updates are in [`modules/eac/README.md`](modules/eac/README.md).

## Layout

```
flake.nix                      inputs, your username, and the "nixos" system (Home Manager, CachyOS kernel)
modules/                       the shared config
  apps/                        optional app groups, each a switch: dots.<group>.enable (off by default)
    gaming.nix  streaming.nix  chat.nix  browser.nix  media.nix  audio-tools.nix
    phone.nix  disks.nix  dev.nix  downloads.nix
  eac/                         Fortnite / Easy Anti-Cheat: eac.enable (own README)
  audio.nix                    PipeWire (+ JACK), rtkit, realtime limits for the audio group
  bootloader.nix               systemd-boot
  environment.nix              shell aliases, Wayland env vars
  font.nix                     fonts
  hardware.nix                 graphics, uinput
  locale.nix                   time zone, locale, keyboard
  noctalia.nix                 Umbriel, Noctalia, greeter, portals, gpu-screen-recorder
  package.nix                  base packages (always installed)
  program.nix                  fish, AppImage support, nix-ld
  service.nix                  udisks, gvfs, flatpak
  setting.nix                  nix settings + caches, GC, hostname, default apps
  user.nix                     the user account
hosts/nixos/                   my machine
  configuration.nix            which app groups are on, EAC switches, stateVersion
  hardware-configuration.nix   my disks and kernel modules
  local/                       tweaks for my hardware only: tablet, mouse, AMD GPU workaround
home/
  home.nix                     Home Manager: git, starship, dotfile symlinks
  config/                      ~/.config files (fish, kitty, noctalia, umbriel, obs-studio, ...)
  local/                       ~/.local/share and ~/.local/state files (noctalia)
```

The dotfiles in `home/` are linked with out-of-store symlinks, so editing them applies right away,
without a rebuild.

## Install

See **[INSTALL.md](INSTALL.md)**. In short: install NixOS, enable flakes, clone this repo to
`~/nixos-config`, set your username in `flake.nix` and your git identity in `home/home.nix`, pick
your app groups, then `sudo nixos-rebuild switch --flake ~/nixos-config#nixos`.

* **Use your own `hardware-configuration.nix`** (`cp /etc/nixos/hardware-configuration.nix hosts/nixos/`).
  The one here is for my disks, and your system won't boot with it.
* **Most of it is optional.** The base is the desktop, terminal and file manager. Everything else
  (gaming, streaming, chat, browser, the EAC kernel, ...) is a switch in
  `hosts/nixos/configuration.nix`, off unless you turn it on.

This is my personal setup, made for my machine (Ryzen 5 5600, RX 550). Use it as a starting point
or to borrow bits from, rather than as-is.

## Everyday commands

| Alias | Does |
| :--- | :--- |
| `rebuild` | `git add .` + rebuild and switch |
| `update` | Update the flake inputs, then `rebuild` |
| `push-conf` / `pull-conf` | Commit + push / pull this repo |
| `edit-conf` / `edit-flake` / `edit-home` | Open the main files in Kate |

## Credits

* [Noctalia](https://github.com/noctalia-dev/noctalia) and [Umbriel](https://github.com/noctalia-dev/umbriel)
* [nix-cachyos-kernel](https://github.com/xddxdd/nix-cachyos-kernel) and [CachyOS](https://cachyos.org)
* The EAC setup is adapted from
  [Afterlight0338/fortnite-nixos-claudified](https://github.com/Afterlight0338/fortnite-nixos-claudified).
  Licenses are in that folder.
* Claude (Anthropic), through [Claude Code](https://claude.com/claude-code): adapted the EAC setup
  to this machine, the Epic launcher wrapper, this README and INSTALL.md.
