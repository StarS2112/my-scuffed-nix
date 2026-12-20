# Fortnite (Easy Anti-Cheat Linux v2) on NixOS: boots CachyOS's prebuilt, CachyOS-signed EAC kernel,
# unmodified, through CachyOS's signed systemd-boot. See README.md in this folder.
# Adapted from github:Afterlight0338/fortnite-nixos-claudified (MIT, see LICENSE-MIT); kernel.nix
# and kernel-config are GPL-2.0 (see LICENSE-GPL-2.0).
{ config, lib, pkgs, ... }:
let
  cfg = config.eac;

  # A plain import, not callPackage: callPackage's override wrapper would shadow kernel.override.
  eac = import ./package.nix {
    inherit (pkgs) lib stdenvNoCC fetchurl zstd kmod;
    inherit pkgs;
  };

  eac-boot = import ./eac-boot.nix {
    inherit lib pkgs eac;
    inherit (cfg) asDefault;
  };

  # `eac-update [--check]`: bump pins.json + kernel-config to CachyOS's current EAC packages
  # (signatures checked, test build, rolled back on failure). Uses the system's nix.
  eac-update = pkgs.writeShellApplication {
    name = "eac-update";
    runtimeInputs = with pkgs; [ python3 curl zstd gnutar sbsigntool coreutils ];
    text = ''exec python3 -I ${./eac-update.py} "$@"'';
  };

  # What EAC checks: CachyOS's signed kernel + these kernel settings.
  eacSettings = {
    boot.kernelPackages = lib.mkForce eac.linuxPackages;
    # A patched kernel would be a rebuilt, unsigned one (kernel.nix refuses kernelPatches).
    boot.kernelPatches = lib.mkForce [ ];
    # Only CachyOS-signed modules load (module.sig_enforce=1), so no out-of-tree modules.
    boot.extraModulePackages = lib.mkForce [ ];

    security.lsm = lib.mkForce [ "landlock" "lockdown" "yama" "integrity" "bpf" ];
    boot.kernelParams = [
      "lockdown=integrity"
      # AMD's IOMMU is on by default, but EAC checks the command line for both of these,
      # even on AMD ("This game requires iommu.passthrough=0 and intel_iommu=on at boot").
      # intel_iommu is ignored on AMD CPUs.
      "iommu.passthrough=0"
      "intel_iommu=on"
      "module.sig_enforce=1"
      "sysctl.kernel.kexec_load_disabled=1"
    ];
    boot.kernel.sysctl."kernel.kexec_load_disabled" = 1;

    # Epic's EAC installer puts easyanticheat_eos in /usr/local/bin and its units in
    # /usr/lib/systemd/system. The binary runs through nix-ld (enabled in program.nix).
    systemd.tmpfiles.rules = [
      "d /usr/local/bin 0755 root root -"
      "d /usr/lib/systemd/system/sockets.target.d 0755 root root -"
    ];
  };
in
{
  options.eac.enable = lib.mkEnableOption ''
    the Fortnite / Easy Anti-Cheat setup: CachyOS's signed EAC kernel (as an extra "eac" boot entry,
    or as the main kernel with eac.asDefault), the eac-boot command, and the Epic Games Launcher
    wrapper with its Fortnite menu entry. Needs a one-time Secure Boot setup, see README.md'';

  options.eac.asDefault = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = ''
      true: the EAC kernel and settings are the main system. Secure Boot stays on, and
      "CachyOS EAC" is first in the firmware BootOrder (`eac-boot setup`).
      false: they live in the "eac" specialisation, started with `eac-boot` and Secure Boot
      switched on in the BIOS for that boot only.
    '';
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      # Always on the ESP: CachyOS's signed systemd-boot (copied byte for byte, never re-signed)
      # and the CachyOS EAC CA in DER form, for the BIOS "DB Management > Append" dialog.
      boot.loader.systemd-boot.extraFiles = {
        "EFI/cachyos-eac/systemd-bootx64.efi" = "${eac.systemdBootSigned}/systemd-bootx64.efi";
        "EFI/cachyos-eac/cachyos-eac-ca.der" = "${eac.signingKey}/cachyos-eac-ca.der";
      };
      environment.systemPackages = [ eac-boot eac-update ] ++ import ./epic-games.nix { inherit lib pkgs; };
      dots.commands = [ "eac-boot" "eac-update" "epic-games" ];
    }

    (lib.mkIf cfg.asDefault (lib.mkMerge [
      eacSettings
      {
        # Rebuilds must never touch firmware boot entries: "CachyOS EAC" has to stay first in
        # BootOrder (NixOS's own systemd-boot is unsigned and refused with Secure Boot on).
        boot.loader.efi.canTouchEfiVariables = lib.mkForce false;

        # Other systems (Windows repairs/updates) can move themselves to the front of BootOrder.
        # At every boot, put "CachyOS EAC" back first. Only reorders; never creates or deletes
        # entries, and does nothing if the entry is missing (then run `eac-boot setup`).
        systemd.services.eac-boot-order = {
          description = "Keep CachyOS EAC first in the firmware boot order";
          wantedBy = [ "multi-user.target" ];
          serviceConfig.Type = "oneshot";
          path = [ pkgs.efibootmgr pkgs.gnused pkgs.gnugrep pkgs.coreutils ];
          script = ''
            num=$(efibootmgr | sed -nE 's/^Boot([0-9A-F]{4})\*? CachyOS EAC(\s.*)?$/\1/p' | head -n1)
            if [ -z "$num" ]; then echo "no 'CachyOS EAC' entry, nothing to do"; exit 0; fi
            order=$(efibootmgr | sed -n 's/^BootOrder: *//p')
            case "$order" in "$num"|"$num",*) echo "BootOrder OK: $order"; exit 0 ;; esac
            rest=$(printf '%s\n' "$order" | tr ',' '\n' | grep -vx "$num" | paste -sd, || true)
            efibootmgr --quiet --bootorder "$num''${rest:+,$rest}"
            echo "BootOrder: $order -> $(efibootmgr | sed -n 's/^BootOrder: *//p')"
          '';
        };
      }
    ]))

    (lib.mkIf (!cfg.asDefault) {
      specialisation.eac.configuration = eacSettings // {
        system.nixos.tags = [ "eac" ];
      };
    })
  ]);
}
