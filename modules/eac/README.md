# Fortnite / Easy Anti-Cheat on NixOS

Easy Anti-Cheat (EAC) Linux v2 only allows a match when the whole boot chain is signed by a key Epic
trusts. NixOS has no such key, so this module boots **CachyOS's prebuilt, CachyOS-signed EAC kernel,
unmodified**, through **CachyOS's signed systemd-boot**.

Adapted from [Afterlight0338/fortnite-nixos-claudified](https://github.com/Afterlight0338/fortnite-nixos-claudified)
for this machine: ASUS PRIME B550M-A WIFI II, Ryzen 5 5600, AMD RX 550. That repo targets NVIDIA, so
all of its NVIDIA parts were dropped. `amdgpu` is in the signed kernel package.

## Files

| File | What |
| :--- | :--- |
| `default.nix` | The module: the `eac.asDefault` option, kernel + EAC kernel settings, files on the ESP |
| `package.nix` | Fetches the signed kernel, the signed systemd-boot and the CachyOS EAC CA (pinned versions + hashes) |
| `kernel.nix` | Presents the prebuilt kernel to NixOS without rebuilding or re-signing it |
| `kernel-config` | The kernel's own config, extracted from the signed image |
| `eac-boot.nix` | The `eac-boot` command (`setup`, `status`, and `boot`/`cancel` for the specialisation mode) |
| `epic-games.nix` | The `epic-games` launcher wrapper, the "Epic Games Launcher" and "Fortnite" menu entries, and their icons |

## Modes (`eac.enable` / `eac.asDefault` in `hosts/nixos/configuration.nix`)

Nothing here is active unless `eac.enable = true;`. Then:

* **`eac.asDefault = true;` (current):** the EAC kernel is the main system. Secure Boot stays **on**, and "CachyOS EAC"
  is first in the firmware BootOrder. Rebuild normally. Rebuilds never touch firmware boot entries
  (`canTouchEfiVariables = false`).
* **`eac.asDefault = false;`:** the normal kernel is the main system and EAC is an extra `eac` boot entry. To play:
  run `eac-boot`, set Secure Boot on in the BIOS, and pick "CachyOS EAC" in Boot Override. Set
  Secure Boot off again afterwards. Then run `eac-boot setup` once to move the firmware entry to
  the end of BootOrder.

## One-time setup (already done on this machine, 2026-12-03)

1. Rebuild, so `EFI/cachyos-eac/` (signed systemd-boot + `cachyos-eac-ca.der`) is on the ESP.
2. BIOS (F7 Advanced) > Boot > CSM > Launch CSM: **Disabled**.
3. Boot > Secure Boot > OS Type: **Windows UEFI mode** > Secure Boot Mode: **Custom** >
   Key Management > **DB Management > Append** > the ESP > `EFI/cachyos-eac/cachyos-eac-ca.der`,
   as a public key certificate. Never use "Update" (it replaces all of db, Microsoft keys included).
   Leave Secure Boot Mode on Custom: switching back to Standard may reload the factory keys.
4. `eac-boot setup`: creates the "CachyOS EAC" firmware entry and puts it in BootOrder.
5. Reboot. `eac-boot status` should show Secure Boot enabled, kernel `*-cachyos-eac`,
   lockdown `[integrity]`, sig_enforce `Y`.

The original Secure Boot variables (PK, KEK, db, dbx) were backed up to
`~/secureboot-backup-2026-12-03/` beforehand. That backup is not in this repo.

## Epic Games Launcher

Put the Linux AppImage in `~/Downloads` (name starting with `EpicGamesLauncher`), then start
"Epic Games Launcher" from the menu or `epic-games` from a terminal. On the first Fortnite launch EAC
installs its service and asks for the password. See `epic-games.nix` for why it runs the way it does.

## Updating the kernel

CachyOS removes old versions from its mirror, so a rebuild that needs to re-download the kernel
fails once a new one is out. The kernel, the systemd-boot and the CA are all pinned in `package.nix`:

1. Find the current versions: `curl -s https://mirror.cachyos.org/repo/x86_64/cachyos/ | grep -oE 'linux-cachyos-eac-[0-9][^"]*x86_64\.pkg\.tar\.zst' | sort -u`
2. Set `pkgver` / `pkgrel`, and replace each changed `hash` with the one from
   `nix store prefetch-file <url>`.
3. Re-extract `kernel-config` from the new `vmlinuz` (the kernel's `scripts/extract-ikconfig`).
4. Rebuild, reboot, `eac-boot status`.

Only use CachyOS's files as they are. Anything that re-signs or rebuilds the kernel or the bootloader
(sbctl hooks, lanzaboote, `boot.kernelPatches`, extra kernel modules) breaks EAC.

## What EAC checks, and where it is set

| Requirement | Here |
| :--- | :--- |
| Secure Boot on, kernel signed by a key Epic trusts | CachyOS EAC CA appended to db, signed kernel + systemd-boot used unmodified |
| Kernel lockdown, LSMs incl. lockdown + BPF | `lockdown=integrity`, `security.lsm` |
| Only signed modules | `module.sig_enforce=1` |
| IOMMU | `iommu.passthrough=0 intel_iommu=on` (EAC wants both strings, even on AMD) |
| No kexec | `kexec_load_disabled=1` |
| TPM 2.0 | Firmware TPM (present) |

## Licenses

`kernel.nix` and `kernel-config` are GPL-2.0 (`LICENSE-GPL-2.0`), from
[nonetrix/nix-cachyos-kernel-eac](https://github.com/nonetrix/nix-cachyos-kernel-eac) via the repo
above. The rest is adapted from that repo, MIT (`LICENSE-MIT`). Fortnite, Epic Games and Easy
Anti-Cheat are trademarks of Epic Games. Not affiliated with Epic or CachyOS.
