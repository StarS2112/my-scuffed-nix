# Installing these dotfiles

This is a personal config, written for one machine and one user (`stars`). It works on other
machines, but a few things have to be changed first. This guide installs it on top of a fresh
NixOS install.

**Read this first**

* It replaces your system configuration with this one: packages, services, users, desktop.
  Do it on a fresh install, or keep your old `/etc/nixos` around to go back to.
* **Use your own `hardware-configuration.nix`.** The one in this repo describes *my* disks. Built
  with mine, your system won't find its disks and stops at boot. Step 4 shows how to swap it.
* **The default kernel is CachyOS's signed EAC kernel** (`eac.asDefault = true`), so Fortnite's
  anti-cheat can work. It boots fine with Secure Boot off, but **turn it off if you have an NVIDIA
  GPU** (see step 4). For Fortnite itself, Secure Boot needs a one-time setup:
  [`hosts/nixos/modules/eac/README.md`](hosts/nixos/modules/eac/README.md).
* NixOS keeps your previous system as a boot menu entry, so a broken build can be undone by
  picking the previous generation at boot.

## 1. Install NixOS

Install NixOS with the graphical ISO from [nixos.org](https://nixos.org/download/):

* **UEFI** boot, **systemd-boot** (the installer's default on UEFI).
* Create your user. Any name works, it gets changed in step 4.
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

Everything below is a plain text edit. `grep -rn --include='*.nix' stars ~/nixos-config` lists the
spots with the username.

| What | Where | Change |
| :--- | :--- | :--- |
| **Hardware (required)** | `hosts/nixos/hardware-configuration.nix` | **Replace with yours:** `cp /etc/nixos/hardware-configuration.nix hosts/nixos/` |
| Username | `flake.nix` (`home-manager.users.stars`), `hosts/nixos/modules/user.nix` | `stars` → your username |
| Username | `hosts/nixos/modules/setting.nix` | `trusted-users`, and the `stars users` / `/home/stars` in `systemd.tmpfiles.rules` |
| Home path | `home/home.nix` | Every `/home/stars/nixos-config` → `/home/<you>/nixos-config` |
| Git identity | `home/home.nix` (`programs.git`) | Your name and email |
| Time zone, locale, keyboard | `hosts/nixos/modules/locale.nix` | `Asia/Kuching`, `en_US.UTF-8`, `us` |
| State version | `hosts/nixos/configuration.nix` and `home/home.nix` | `system.stateVersion` / `home.stateVersion`: use the value from your own `/etc/nixos/configuration.nix` |
| EAC kernel | `hosts/nixos/configuration.nix` | Keep `eac.asDefault = true;` (default), or set `false`, see below |

**The EAC kernel (`eac.asDefault`).** By default the system runs CachyOS's prebuilt, signed EAC
kernel, which Fortnite's anti-cheat requires. It only loads kernel modules CachyOS signed, and it
locks a few low-level things down. Set `eac.asDefault = false;` if:

* you have an **NVIDIA GPU**: its driver isn't CachyOS-signed and won't load, and this config has
  no NVIDIA setup,
* you need out-of-tree kernel modules (VirtualBox, v4l2loopback for an OBS virtual camera, ZFS),
* or you want hibernation.

With `false` you get the regular CachyOS kernel from
[nix-cachyos-kernel](https://github.com/xddxdd/nix-cachyos-kernel), and the EAC kernel becomes an
extra boot entry.

Optional, depending on your hardware and taste:

* `hosts/nixos/modules/default.nix`: if you don't play Fortnite, set `eac.asDefault = false` and
  remove the `./eac` line to skip the EAC kernel entirely.
* `hosts/nixos/modules/hardware.nix`: OpenTabletDriver (drawing tablets). Remove it if you have none.
* `hosts/nixos/modules/service.nix`: a udev rule for one specific mouse (vendor `373b`). Harmless
  without that mouse.
* `hosts/nixos/modules/program.nix`: Steam is wrapped with
  [SLSsteam](https://github.com/AceSLS/SLSsteam). For plain Steam, replace the `programs.steam`
  block with `programs.steam.enable = true;` and drop the `sls-steam` input from `flake.nix`.
* `hosts/nixos/modules/program.nix`: `obs-vaapi` is the AMD hardware encoder plugin for OBS.
* `hosts/nixos/modules/package.nix`: the package list. Add or remove whatever you like.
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

The first build takes a while: the binary caches in `setting.nix` (Noctalia, nix-gaming) only
become active after this first switch, so some things may build from source this time.

If the build fails, nothing has changed yet. Read the error, fix the file it names, and run the
command again.

## 6. Reboot

```sh
reboot
```

You get the Noctalia greeter. Log in to the **Umbriel** session.

`uname -r` should end in `-cachyos-eac` (or plain `-cachyos` with `eac.asDefault = false`).

**To play Fortnite**, follow the one-time Secure Boot setup in
[`hosts/nixos/modules/eac/README.md`](hosts/nixos/modules/eac/README.md): add the CachyOS EAC
certificate to the firmware's db, run `eac-boot setup`, and turn Secure Boot on. After that,
`eac-boot status` shows whether everything EAC checks is in place. With Secure Boot on, boot
entries that use an unsigned kernel (for example the generations from before this config) are
refused; switch Secure Boot off in the BIOS to boot those.

## Everyday use

These aliases are defined in `hosts/nixos/modules/environment.nix` (open a new terminal after the
first switch):

| Alias | Does |
| :--- | :--- |
| `rebuild` | `git add .` + rebuild and switch |
| `rebuild-force` | Rebuild and switch without the `git add` |
| `update` | Update all flake inputs (`flake.lock`). Run `rebuild` afterwards |
| `edit-conf` / `edit-flake` / `edit-home` | Open those files in Kate |
| `pull-conf` / `push-conf` | `git pull` / commit + `git push` to `origin master` |

Files in `home/config/` are symlinked straight into `~/.config` (out-of-store symlinks), so edits
there take effect right away, no rebuild needed. Apps also write back into them, which shows up
in `git status`.

`push-conf` pushes to whatever `origin` is. If you cloned this repo, point `origin` at your own
fork first (`git remote set-url origin <your repo>`), or it will just fail.

## Removing it

Pick an older generation in the boot menu to go back. To go back permanently to your own config,
rebuild from `/etc/nixos`: `sudo nixos-rebuild switch` (without `--flake`).
