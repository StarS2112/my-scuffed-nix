# my-scuffed-nix
# Assisted ( ~40% ) by [Claude Code](https://claude.com/claude-code)

NixOS flake + Home Manager, with the [Umbriel](https://github.com/noctalia-dev/umbriel) compositor and the
[Noctalia](https://github.com/noctalia-dev/noctalia) shell. Fortnite works, Windows is one click away,
and everything beyond the desktop is optional.

<img width="1913" height="1079" alt="image" src="https://github.com/user-attachments/assets/a9e068e8-b168-4b1f-9b59-e96a2e3368bf" />

## Highlights

* **Fortnite (Easy Anti-Cheat):** CachyOS's signed EAC kernel, unmodified, as the main kernel with
  Secure Boot on. `eac-update` bumps it separately (signature-checked, test-built).
  [→ modules/eac](modules/eac/README.md)
* **Reboot to Windows:** one click starts Windows once from its own drive; the next restart is NixOS.
  Windows never touches NixOS's boot partition and can't stay first in the boot order. [→ modules/windows](modules/windows/)
* **Optional everything:** the base is desktop, terminal and file manager; the rest are switches, off by default.
* **Wine/Proton games in Vesktop:** shows "Playing …" for games Vesktop can't detect itself.
* **Fixes:** Chromium/Electron GPU crash on older AMD cards (Brave, Discord, Vesktop), Discord 1.0.171
  not starting on NixOS, the Epic Games Launcher's self-updater.

## Switches

In `hosts/nixos/configuration.nix`, all off by default ([full list](INSTALL.md#pick-your-apps)):

| Switch | Gives you |
| :--- | :--- |
| `dots.gaming` | Steam, Lutris, ProtonPlus, MangoHud, lsfg-vk |
| `dots.streaming` | OBS + plugins |
| `dots.chat` | Discord, Vesktop, Telegram, Wine/Proton game status |
| `dots.browser` / `media` / `downloads` | Brave / ffmpeg, cava, spicetify / qBittorrent |
| `dots.audioTools` / `music` / `art` | EasyEffects, qpwgraph / LMMS / Krita |
| `dots.phone` / `disks` / `dev` | adb, scrcpy / disk tools, smartd / Claude Code, Python |
| `dots.windows` | Reboot to Windows |
| `eac.enable` | Fortnite: EAC kernel, `eac-boot`, `eac-update`, Epic launcher |

Always included: kitty + fish + starship, PipeWire (with JACK and realtime limits), Dolphin/Kate, fonts.

## Layout

```
flake.nix          inputs, your username, the "nixos" system
modules/           shared config: base modules, apps/ (switches, wine-rpc), eac/, windows/
hosts/nixos/       my machine: switches, hardware-configuration.nix, local/ (tablet, mouse, AMD fix)
home/              Home Manager + dotfiles for ~/.config and ~/.local (live symlinks, no rebuild needed)
```

## Install

See **[INSTALL.md](INSTALL.md)**: install NixOS, enable flakes, clone to `~/nixos-config`, set your
username (`flake.nix`) and git identity (`home/home.nix`), pick switches, then
`sudo nixos-rebuild switch --flake ~/nixos-config#nixos`.

* **Use your own `hardware-configuration.nix`**; mine won't boot your disks.
* **Skip `hosts/nixos/local/`** unless you have my tablet, mouse or GPU.

Made for my machine (Ryzen 5 5600, RX 550): a starting point, not a drop-in.

## Commands

| Command | Does |
| :--- | :--- |
| `rebuild` / `update` | Rebuild and switch / update everything except the EAC kernel |
| `eac-update` | Update the EAC kernel (`--check` to only look) |
| `reboot-windows` | Restart once into Windows |
| `push-conf` / `pull-conf` | Push / pull this repo |
| `edit-conf` / `edit-flake` / `edit-home` | Open the main files in Kate |
| `cmds` | List them all |

If `/boot` breaks: `sudo nixos-rebuild boot --install-bootloader`, then `eac-boot setup`.

## Credits

* [Noctalia](https://github.com/noctalia-dev/noctalia), [Umbriel](https://github.com/noctalia-dev/umbriel),
  [nix-cachyos-kernel](https://github.com/xddxdd/nix-cachyos-kernel), [CachyOS](https://cachyos.org)
* EAC setup adapted from [Afterlight0338/fortnite-nixos-claudified](https://github.com/Afterlight0338/fortnite-nixos-claudified)
  (licenses in that folder).
* Claude via [Claude Code](https://claude.com/claude-code), ~40% of the lines (git blame: 46%, incl.
  moved and adapted code): the EAC adaptation, `eac-update`, `eac-boot`, Reboot to Windows, the Epic
  launcher wrapper, wine-rpc, `cmds`, the switches, the app fixes and the docs. Desktop, theme and
  dotfiles are mine.
