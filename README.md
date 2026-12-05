# my-scuffed-nix

My NixOS config and dotfiles: a flake with Home Manager, the Umbriel compositor and the Noctalia shell.

<img width="1920" height="1080" alt="Desktop screenshot" src="https://github.com/user-attachments/assets/59bdbc53-b948-4a95-a79d-2df01b6da1af" />

## What's in it

| | |
| :--- | :--- |
| **OS** | NixOS (unstable), flake-based, with [Home Manager](https://github.com/nix-community/home-manager) |
| **Compositor** | [Umbriel](https://github.com/noctalia-dev/umbriel) (Wayland, wlroots) |
| **Shell / bar / greeter** | [Noctalia](https://github.com/noctalia-dev/noctalia) |
| **Terminal** | kitty + fish + starship |
| **Kernel** | CachyOS's signed EAC kernel (default, see below), or regular CachyOS via [nix-cachyos-kernel](https://github.com/xddxdd/nix-cachyos-kernel) |
| **Audio** | PipeWire + EasyEffects |
| **Gaming** | Steam, Lutris, ProtonPlus, MangoHud, lsfg-vk, Epic Games Launcher |
| **Other** | OBS (with plugins), Brave, Vesktop, Dolphin/Kate (KDE apps), gpu-screen-recorder |

### Fortnite / Easy Anti-Cheat

Fortnite's anti-cheat needs a kernel signed by a key Epic trusts. This config can boot **CachyOS's
signed EAC kernel, unmodified**, as the main kernel (Secure Boot stays on). Setup, BIOS steps and
kernel updates are in [`hosts/nixos/modules/eac/README.md`](hosts/nixos/modules/eac/README.md).

## Layout

```
flake.nix                      inputs + the "nixos" system (Home Manager, CachyOS kernel)
hosts/nixos/
  configuration.nix            entry point, stateVersion, eac.asDefault
  hardware-configuration.nix   this machine's disks and modules
  modules/
    audio.nix                  PipeWire, rtkit
    bootloader.nix             systemd-boot
    eac/                       Fortnite / Easy Anti-Cheat (own README)
    environment.nix            shell aliases, Wayland env vars
    font.nix                   fonts
    hardware.nix               graphics, uinput, OpenTabletDriver
    locale.nix                 time zone, locale, keyboard
    noctalia.nix               Umbriel, Noctalia, greeter, portals
    package.nix                system packages
    program.nix                fish, OBS, AppImage, Steam, nix-ld
    service.nix                udisks, gvfs, flatpak, smartd, udev rules
    setting.nix                nix settings + caches, GC, hostname, default apps
    user.nix                   the user account
home/
  home.nix                     Home Manager: git, starship, dotfile symlinks
  config/                      ~/.config files (fish, kitty, noctalia, umbriel, obs-studio, ...)
  local/                       ~/.local/share and ~/.local/state files (noctalia)
```

The dotfiles in `home/` are linked with out-of-store symlinks, so editing them applies right away,
without a rebuild.

## Install

See **[INSTALL.md](INSTALL.md)**. In short: install NixOS, enable flakes, clone this repo to
`~/nixos-config`, change the username, paths and git identity, then
`sudo nixos-rebuild switch --flake ~/nixos-config#nixos`.

* **Use your own `hardware-configuration.nix`** (`cp /etc/nixos/hardware-configuration.nix hosts/nixos/`).
  The one here is for my disks, and your system won't boot with it.
* **The default kernel is the signed EAC kernel.** On an NVIDIA GPU, set `eac.asDefault = false;`
  in `hosts/nixos/configuration.nix` (details in INSTALL.md).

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
