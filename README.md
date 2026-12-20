# my-scuffed-nix
# Assisted ( ~40% ) by [Claude Code](https://claude.com/claude-code)

My NixOS config and dotfiles: a flake with Home Manager, the [Umbriel](https://github.com/noctalia-dev/umbriel)
compositor and the [Noctalia](https://github.com/noctalia-dev/noctalia) shell. Fortnite works, Windows is
one click away, and everything beyond the desktop is optional.

<img width="1913" height="1079" alt="image" src="https://github.com/user-attachments/assets/a9e068e8-b168-4b1f-9b59-e96a2e3368bf" />

## Highlights

* **Fortnite / Easy Anti-Cheat on NixOS.** Boots CachyOS's signed EAC kernel, unmodified, as the
  main kernel with Secure Boot on. `eac-update` bumps the kernel on its own (signature-checked,
  test-built), and the rest of the system updates without touching it.
  [→ modules/eac](modules/eac/README.md)
* **Reboot to Windows.** One click in the app menu starts Windows from its own drive, once; the next
  restart is NixOS again. Windows never touches NixOS's boot partition, and NixOS stays first in the
  boot order even if Windows tries to move itself ahead. [→ modules/windows](modules/windows/)
* **Not a bloatware config.** The base is the desktop, terminal and file manager. Gaming, streaming,
  chat, art, music and the rest are switches, **off by default**.
* **Wine/Proton games in Vesktop.** A small service shows "Playing …" for Windows games run through
  Proton or Wine, which Vesktop can't detect on its own.
* **Fixes for real problems on this machine:** the Chromium/Electron GPU crash on older AMD cards
  (Brave, Discord, Vesktop), Discord 1.0.171 not starting on NixOS, and the Epic Games Launcher's
  self-updater.
* **`cmds`** lists every alias and command this config adds.

## What's in it

| | |
| :--- | :--- |
| **OS** | NixOS (unstable), flake-based, with [Home Manager](https://github.com/nix-community/home-manager) |
| **Desktop** | Umbriel (Wayland, wlroots) + Noctalia (bar, launcher, notifications, greeter) |
| **Terminal** | kitty + fish + starship |
| **Kernel** | CachyOS's signed EAC kernel, or CachyOS via [nix-cachyos-kernel](https://github.com/xddxdd/nix-cachyos-kernel) |
| **Audio** | PipeWire (with JACK and realtime limits) + EasyEffects |
| **Gaming** | Steam, Lutris, ProtonPlus, MangoHud, lsfg-vk, Epic Games Launcher + Fortnite |
| **Apps** | OBS (with plugins), Brave, Vesktop, Discord, Telegram, Krita, LMMS, qBittorrent, KDE apps |

## Optional switches

Set in `hosts/nixos/configuration.nix`. The full list, with what each one installs, is in
[INSTALL.md](INSTALL.md#pick-your-apps).

| Switch | Gives you |
| :--- | :--- |
| `dots.gaming` | Steam, Lutris, ProtonPlus, MangoHud, lsfg-vk |
| `dots.streaming` | OBS + plugins |
| `dots.chat` | Discord, Vesktop, Telegram, Wine/Proton game status |
| `dots.browser` / `dots.media` / `dots.downloads` | Brave / ffmpeg, cava, spicetify / qBittorrent |
| `dots.audioTools` / `dots.music` / `dots.art` | EasyEffects, qpwgraph / LMMS / Krita |
| `dots.phone` / `dots.disks` / `dots.dev` | adb, scrcpy / disk tools, smartd / Claude Code, Python |
| `dots.windows` | "Reboot to Windows" for a dual boot |
| `eac.enable` | Fortnite: the EAC kernel, `eac-boot`, `eac-update`, the Epic launcher |

## Layout

```
flake.nix                      inputs, your username, and the "nixos" system
modules/                       the shared config
  apps/                        optional app groups (dots.<group>.enable), incl. wine-rpc.py
  eac/                         Fortnite / Easy Anti-Cheat (own README)
  windows/                     "Reboot to Windows" + the Windows-side script
  audio.nix  bootloader.nix  environment.nix  font.nix  hardware.nix  locale.nix
  noctalia.nix  package.nix  program.nix  service.nix  setting.nix  user.nix
hosts/nixos/                   my machine
  configuration.nix            which switches are on
  hardware-configuration.nix   my disks (use your own!)
  local/                       my hardware only: tablet, mouse, AMD GPU workaround
home/
  home.nix                     Home Manager: git, starship, dotfile symlinks
  config/                      ~/.config files (fish, kitty, noctalia, umbriel, obs-studio, ...)
  local/                       ~/.local files (noctalia state)
```

The dotfiles in `home/` are linked with out-of-store symlinks, so edits apply right away, without a
rebuild.

## Install

See **[INSTALL.md](INSTALL.md)**. In short: install NixOS, enable flakes, clone this repo to
`~/nixos-config`, set your username in `flake.nix` and your git identity in `home/home.nix`, pick
your switches, then `sudo nixos-rebuild switch --flake ~/nixos-config#nixos`.

* **Use your own `hardware-configuration.nix`** (`cp /etc/nixos/hardware-configuration.nix hosts/nixos/`).
  The one here is for my disks, and your system won't boot with it.
* **Leave out `hosts/nixos/local/`** unless you have the same tablet, mouse or GPU.

This is my personal setup, made for my machine (Ryzen 5 5600, RX 550). Use it as a starting point
or to borrow bits from, rather than as-is.

## Everyday commands

| Command | Does |
| :--- | :--- |
| `rebuild` | `git add .` + rebuild and switch |
| `update` | Update the flake inputs (everything except the EAC kernel), then `rebuild` |
| `eac-update` | Update the EAC kernel (`--check` only shows versions), then `rebuild` |
| `reboot-windows` | Restart once into Windows |
| `push-conf` / `pull-conf` | Commit + push / pull this repo |
| `edit-conf` / `edit-flake` / `edit-home` | Open the main files in Kate |
| `cmds` | List all of the above |

**If `/boot` ever breaks** (e.g. another OS wrote to it): `sudo nixos-rebuild boot --install-bootloader`
rewrites it from the config, then `eac-boot setup` restores the firmware entry.

## Credits

* [Noctalia](https://github.com/noctalia-dev/noctalia) and [Umbriel](https://github.com/noctalia-dev/umbriel)
* [nix-cachyos-kernel](https://github.com/xddxdd/nix-cachyos-kernel) and [CachyOS](https://cachyos.org)
* The EAC setup is adapted from
  [Afterlight0338/fortnite-nixos-claudified](https://github.com/Afterlight0338/fortnite-nixos-claudified).
  Licenses are in that folder.
* Claude (Anthropic), through [Claude Code](https://claude.com/claude-code), about 40% of the lines
  (git blame says 46%, but that includes lines it only moved around and code adapted from others):
  adapting the EAC setup to this machine, `eac-update`, `eac-boot`, Reboot to Windows, the
  Epic launcher wrapper, wine-rpc, `cmds`, the app-group switches, the app fixes, this README and
  INSTALL.md. The desktop, theme and dotfiles are mine.
