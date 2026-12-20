# Installing these dotfiles

This is my personal config, written for my machine. It works on other machines: you set your
username, pick the app groups you want, and use your own hardware config. This guide installs it
on top of a fresh NixOS install.

**Read this first**

* It replaces your system configuration with this one: packages, services, users, desktop.
  Do it on a fresh install, or keep your old `/etc/nixos` around to go back to.
* **Use your own `hardware-configuration.nix`.** The one in this repo describes *my* disks. Built
  with mine, your system won't find its disks and stops at boot. Step 4 shows how to swap it.
* **Most of it is optional.** The base is the desktop, terminal and file manager. Gaming, streaming,
  chat apps, the Fortnite/EAC kernel and so on are switches you turn on (step 4).
* NixOS keeps your previous system as a boot menu entry, so a broken build can be undone by
  picking the previous generation at boot.

## 1. Install NixOS

Install NixOS with the graphical ISO from [nixos.org](https://nixos.org/download/):

* **UEFI** boot, **systemd-boot** (the installer's default on UEFI).
* Create your user. Remember the name, it goes into `flake.nix` in step 4.
* Any desktop is fine. It gets replaced by Umbriel + Noctalia.

Boot into it and log in.

## 2. Turn on flakes

This config is a flake. Edit `/etc/nixos/configuration.nix` and add:

```nix
nix.settings.experimental-features = [ "nix-command" "flakes" ];
```

Then apply it:

```sh
sudo nixos-rebuild switch
```

## 3. Clone the repo to `~/nixos-config`

It must be exactly `~/nixos-config`: the dotfiles are symlinked from there (see `home/home.nix`).

```sh
nix-shell -p git --run "git clone https://github.com/StarS2112/my-scuffed-nix ~/nixos-config"
cd ~/nixos-config
```

## 4. Make it yours

### Required

| What | Where | Change |
| :--- | :--- | :--- |
| **Hardware** | `hosts/nixos/hardware-configuration.nix` | **Replace with yours:** `cp /etc/nixos/hardware-configuration.nix hosts/nixos/` |
| **Username** | `flake.nix` | `username = "stars";` → your login name. The only place it is set |
| Git identity | `home/home.nix` (`programs.git`) | Your name and email |
| Time zone, locale, keyboard | `modules/locale.nix` | `Asia/Kuching`, `en_US.UTF-8`, `us` |
| State version | `hosts/nixos/configuration.nix` and `home/home.nix` | `system.stateVersion` / `home.stateVersion`: use the value from your own `/etc/nixos/configuration.nix` |

### Pick your apps

`hosts/nixos/configuration.nix` has a `dots = { ... };` block. In this repo everything is switched
on, because that's my setup. Set each group to `true` or `false` (or delete its line: every group is
off unless switched on):

| Switch | Installs |
| :--- | :--- |
| `dots.gaming.enable` | Steam, steam-run, Lutris, ProtonPlus, MangoHud, lsfg-vk |
| `dots.gaming.slsSteam` | [SLSsteam](https://github.com/AceSLS/SLSsteam), a Steam client modification, injected into Steam. `false` = plain Steam |
| `dots.streaming.enable` | OBS Studio + plugins (incl. AMD hardware encoding), v4l-utils |
| `dots.chat.enable` | Discord, Vesktop, Telegram |
| `dots.browser.enable` | Brave |
| `dots.media.enable` | ffmpeg (full), spicetify, cava |
| `dots.audioTools.enable` | EasyEffects, qpwgraph |
| `dots.phone.enable` | android-tools (adb), scrcpy |
| `dots.disks.enable` | KDE Partition Manager, Filelight, GSmartControl, smartd |
| `dots.dev.enable` | Claude Code, Python |
| `dots.downloads.enable` | qBittorrent |
| `dots.art.enable` | Krita |
| `dots.music.enable` | LMMS |
| `dots.windows.enable` | Dual boot: a "Reboot to Windows" menu entry and `reboot-windows` command (starts Windows once from its own drive; the next restart returns to NixOS). See [`modules/windows/`](modules/windows/) |
| `eac.enable` | Fortnite / Easy Anti-Cheat: CachyOS's signed EAC kernel, `eac-boot`, the Epic Games Launcher wrapper and a Fortnite menu entry. See below |

The groups live in `modules/apps/`, one small file each, so they are easy to read or change.

### My machine's tweaks

`hosts/nixos/local/` holds things only my machine needs: OpenTabletDriver for my drawing tablet, a
udev rule for my mouse, and a workaround for Chromium-based apps crashing on older AMD GPUs (Brave,
Discord, Vesktop on Mesa 26.3). Remove the `./local` import in `hosts/nixos/configuration.nix`, or
delete the files you don't need.

### The EAC kernel (`eac.enable`, `eac.asDefault`)

With `eac.enable = true;` the system can boot CachyOS's prebuilt, signed EAC kernel, which
Fortnite's anti-cheat requires. `eac.asDefault = true;` makes it the main kernel; `false` keeps the
regular CachyOS kernel and adds the EAC kernel as an extra boot entry. The EAC kernel only loads
kernel modules CachyOS signed and locks a few low-level things down, so leave it off (or set
`asDefault = false`) if:

* you have an **NVIDIA GPU**: its driver isn't CachyOS-signed and won't load, and this config has
  no NVIDIA setup,
* you need out-of-tree kernel modules (VirtualBox, v4l2loopback for an OBS virtual camera, ZFS),
* or you want hibernation.

Without it you get the regular CachyOS kernel from
[nix-cachyos-kernel](https://github.com/xddxdd/nix-cachyos-kernel).

### Other things to know

* `modules/package.nix`: the base packages that are always installed.
* App configs in `home/config/` that point at my own files, for example the Umbriel keybind
  `Mod+Shift+P` (an image in `~/Pictures`) and the OBS scenes. They don't break anything, they
  just won't find those files.

Flakes only see files git knows about, so stage your changes before building:

```sh
git add -A
```

## 5. Build and switch

```sh
sudo nixos-rebuild switch --flake ~/nixos-config#nixos
```

The first build takes a while: the binary caches in `modules/setting.nix` (Noctalia, nix-gaming)
only become active after this first switch, so some things may build from source this time.

If the build fails, nothing has changed yet. Read the error, fix the file it names, and run the
command again.

## 6. Reboot

```sh
reboot
```

You get the Noctalia greeter. Log in to the **Umbriel** session.

With `eac.enable` and `eac.asDefault`, `uname -r` should end in `-cachyos-eac`; otherwise in
`-cachyos`.

**To play Fortnite**, follow the one-time Secure Boot setup in
[`modules/eac/README.md`](modules/eac/README.md): add the CachyOS EAC certificate to the firmware's
db, run `eac-boot setup`, and turn Secure Boot on. After that, `eac-boot status` shows whether
everything EAC checks is in place. With Secure Boot on, boot entries that use an unsigned kernel
(for example the generations from before this config) are refused; switch Secure Boot off in the
BIOS to boot those.

## Everyday use

These aliases are defined in `modules/environment.nix` (open a new terminal after the first
switch):

| Alias | Does |
| :--- | :--- |
| `rebuild` | `git add .` + rebuild and switch |
| `rebuild-force` | Rebuild and switch without the `git add` |
| `update` | Update all flake inputs (`flake.lock`), except the pinned EAC kernel. Run `rebuild` afterwards |
| `edit-conf` / `edit-flake` / `edit-home` | Open those files in Kate |
| `pull-conf` / `push-conf` | `git pull` / commit + `git push` to `origin master` |
| `cmds` | List every alias and command this config adds |

Commands from the optional parts: `eac-boot`, `eac-update` and `epic-games` (with `eac.enable`),
`reboot-windows` (with `dots.windows.enable`).

Files in `home/config/` are symlinked straight into `~/.config` (out-of-store symlinks), so edits
there take effect right away, no rebuild needed. Apps also write back into them, which shows up
in `git status`.

`push-conf` pushes to whatever `origin` is. If you cloned this repo, point `origin` at your own
fork first (`git remote set-url origin <your repo>`), or it will just fail.

## Removing it

Pick an older generation in the boot menu to go back. To go back permanently to your own config,
rebuild from `/etc/nixos`: `sudo nixos-rebuild switch` (without `--flake`).
