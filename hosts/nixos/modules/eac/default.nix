{ config, lib, pkgs, ... }:

# Fortnite (Easy Anti-Cheat Linux v2) on NixOS.
# Based on github:Afterlight0338/fortnite-nixos-claudified, adapted to this machine:
#   * AMD GPU -> no NVIDIA parts at all (amdgpu is in the signed kernel package)
#   * Secure Boot stays OFF for daily use (ASUS factory keys + the CachyOS EAC CA appended to db
#     once in the BIOS). To play: `eac-boot`, enable Secure Boot in the BIOS, play, disable it again.
#   * NixOS's own systemd-boot stays the normal bootloader; the CachyOS-signed systemd-boot is
#     copied next to it (EFI/cachyos-eac/) and reads the same loader/entries.
let
  cfg = config.eac;
  eac = import ./package.nix {
    inherit (pkgs) lib stdenvNoCC fetchurl zstd kmod;
    inherit pkgs;
  };

  esp = "/boot";
  fwLabel = "CachyOS EAC";
  loaderPath = "\\EFI\\cachyos-eac\\systemd-bootx64.efi";

  eac-boot = pkgs.writeShellApplication {
    name = "eac-boot";
    runtimeInputs = with pkgs; [ coreutils gnugrep gnused efibootmgr sbsigntool systemd util-linux ];
    text = ''
      [ "$(id -u)" = 0 ] || exec sudo "$0" "$@"
      ESP=${esp}
      CA=${eac.signingKey}/cachyos-eac-ca.crt
      die() { echo "eac-boot: $*" >&2; exit 1; }

      fw_num() { efibootmgr | sed -nE 's/^Boot([0-9A-F]{4})\*? ${fwLabel}(\s.*)?$/\1/p' | head -n1; }

      check_loader() {
        [ -f "$ESP/EFI/cachyos-eac/systemd-bootx64.efi" ] \
          || die "CachyOS-signed systemd-boot missing on the ESP (run nixos-rebuild boot first)"
        sbverify --cert "$CA" "$ESP/EFI/cachyos-eac/systemd-bootx64.efi" >/dev/null 2>&1 \
          || die "EFI/cachyos-eac/systemd-bootx64.efi is not CachyOS-signed"
      }

      find_entry() {
        local spec
        spec=$(readlink -f /nix/var/nix/profiles/system/specialisation/eac) \
          || die "no eac specialisation in the boot profile (run nixos-rebuild boot)"
        grep -l "^options init=$spec/init " "$ESP"/loader/entries/nixos-*.conf | head -n1 \
          || die "no loader entry for $spec (run nixos-rebuild boot)"
      }

      case "''${1:-boot}" in
        setup)
          # One-time: create the firmware boot entry for the CachyOS-signed systemd-boot and place it
          # in BootOrder (ASUS only lists BootOrder entries in Boot Override / the F8 menu).
          check_loader
          if [ -z "$(fw_num)" ]; then
            part=$(findmnt -no SOURCE "$ESP")
            disk=/dev/$(lsblk -no PKNAME "$part")
            partnum=$(cat "/sys/class/block/$(basename "$part")/partition")
            echo "Creating firmware entry '${fwLabel}' -> $disk partition $partnum ${lib.escapeShellArg loaderPath}"
            efibootmgr --quiet --create-only --disk "$disk" --part "$partnum" \
              --label ${lib.escapeShellArg fwLabel} --loader ${lib.escapeShellArg loaderPath}
          else
            echo "Firmware entry '${fwLabel}' already exists: Boot$(fw_num)"
          fi
          num=$(fw_num)
          [ -n "$num" ] || die "creating the firmware entry failed"
          order=$(efibootmgr | sed -n 's/^BootOrder: *//p')
          rest=$(printf '%s\n' "$order" | tr ',' '\n' | grep -vx "$num" | paste -sd, || true)
          ${if cfg.asDefault then ''
          # EAC is the main boot: CachyOS EAC first, everything else after it.
          new="$num''${rest:+,$rest}"'' else ''
          # EAC is a separate boot: CachyOS EAC last, normal boot stays first.
          new="''${rest:+$rest,}$num"''}
          if [ "$order" = "$new" ]; then
            echo "BootOrder already correct: $order"
          else
            efibootmgr --quiet --bootorder "$new" || die "could not set BootOrder"
            echo "BootOrder: $order -> $(efibootmgr | sed -n 's/^BootOrder: *//p')"
          fi
          ;;
        status)
          echo "Secure Boot:      $(bootctl status 2>/dev/null | sed -n 's/^ *Secure Boot: *//p')"
          echo "Kernel:           $(uname -r)"
          echo "Lockdown:         $(cat /sys/kernel/security/lockdown 2>/dev/null || echo n/a)"
          echo "LSMs:             $(cat /sys/kernel/security/lsm 2>/dev/null || echo n/a)"
          echo "sig_enforce:      $(cat /sys/module/module/parameters/sig_enforce 2>/dev/null || echo n/a)"
          echo "kexec disabled:   $(cat /proc/sys/kernel/kexec_load_disabled)"
          echo "IOMMU groups:     $(find /sys/kernel/iommu_groups -mindepth 1 -maxdepth 1 | wc -l)"
          echo "TPM:              $(find /sys/class/tpm -mindepth 1 -maxdepth 1 -printf "%f " 2>/dev/null)"
          echo "Firmware entry:   $( [ -n "$(fw_num)" ] && echo "Boot$(fw_num)" || echo MISSING)"
          echo "BootOrder:        $(efibootmgr | sed -n 's/^BootOrder: *//p')"
          echo "EAC service:      $(systemctl is-active easyanticheat_eos 2>/dev/null || true)"
          ;;
        boot)
          if ${lib.boolToString cfg.asDefault}; then
            echo "EAC is the main boot (eac.asDefault = true): just reboot, Secure Boot stays on."
            exit 0
          fi
          check_loader
          entry=$(find_entry)
          kernel=$(sed -n 's/^linux *//p' "$entry")
          sbverify --cert "$CA" "$ESP$kernel" >/dev/null 2>&1 || die "$kernel is not CachyOS-signed"
          num=$(fw_num)
          [ -n "$num" ] || die "firmware entry '${fwLabel}' missing (run: eac-boot setup)"

          undo() { efibootmgr --quiet --delete-bootnext >/dev/null 2>&1 || true; bootctl set-oneshot "" >/dev/null 2>&1 || true; }
          bootctl set-oneshot "$(basename "$entry")" || { undo; die "could not set the one-shot entry"; }
          efibootmgr --quiet --bootnext "$num" || { undo; die "could not set BootNext"; }
          efibootmgr | grep -qx "BootNext: $num" || { undo; die "BootNext did not stick"; }
          cat <<EOF
      Next boot: '${fwLabel}' (Boot$num) -> $(basename "$entry")

      Rebooting into the BIOS now. In there:
        1. Boot > Secure Boot > OS Type: "Windows UEFI mode"   (turns Secure Boot ON)
        2. Do NOT press F10 (ASUS drops BootNext when saving, so the unsigned normal
           loader would start and give a "Secure Boot Violation").
           Instead: Save & Exit tab > Boot Override > '${fwLabel}'  (NOT "UEFI OS":
           that is the normal, unsigned NixOS loader).
           Not listed? Run 'eac-boot setup' once (puts it at the end of BootOrder).

      After playing: reboot, BIOS, OS Type back to "Other OS" (Secure Boot OFF).
      (With Secure Boot on, the normal NixOS bootloader is refused, so a
       "Secure Boot Violation" message on that reboot is expected.)
      EOF
          trap 'undo; echo; echo "Cancelled, nothing changed."; exit 130' INT
          read -rp "Press Enter to reboot into the BIOS, Ctrl-C to cancel... " _
          systemctl reboot --firmware-setup || { undo; die "reboot did not start"; }
          ;;
        cancel)
          efibootmgr --quiet --delete-bootnext >/dev/null 2>&1 || true
          bootctl set-oneshot "" >/dev/null 2>&1 || true
          echo "BootNext and the one-shot entry cleared."
          ;;
        *)
          echo "usage: eac-boot [boot|setup|status|cancel]" >&2; exit 2 ;;
      esac
    '';
  };

  # Epic Games Launcher (official Linux AppImage) via steam-run with the host /tmp.
  # Private /tmp makes EAC's installer fail with "service installation failed with 203".
  steamRunHostTmp = (pkgs.steam.override { privateTmp = false; }).run;
  extraLibs = lib.makeLibraryPath (with pkgs; [ libgpg-error libgcrypt e2fsprogs gmp ]);

  epic-games = pkgs.writeShellApplication {
    name = "epic-games";
    runtimeInputs = with pkgs; [ coreutils appimage-run libnotify ];
    text = ''
      # Uses the newest ~/Downloads/EpicGamesLauncher-*.AppImage, extracted once per version.
      img=$(find "$HOME/Downloads" -maxdepth 1 -name 'EpicGamesLauncher*.AppImage' -printf '%T@ %p\n' 2>/dev/null \
        | sort -rn | head -n1 | cut -d' ' -f2-)
      if [ -z "$img" ]; then
        notify-send "Epic Games" "No EpicGamesLauncher*.AppImage in ~/Downloads" || true
        echo "No EpicGamesLauncher*.AppImage in ~/Downloads" >&2
        exit 1
      fi
      r="$HOME/.cache/appimage-run/$(sha256sum "$img" | cut -d' ' -f1)"
      [ -x "$r/AppRun" ] || appimage-run -x "$r" "$img" >/dev/null
      LD_LIBRARY_PATH="${extraLibs}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
        exec ${steamRunHostTmp}/bin/steam-run "$r/AppRun" "$@"
    '';
  };

  epic-desktop = pkgs.makeDesktopItem {
    name = "epic-games-launcher";
    desktopName = "Epic Games Launcher";
    comment = "Epic Games Launcher (AppImage via steam-run)";
    exec = "epic-games %u";
    icon = "epic-games-launcher";
    categories = [ "Game" ];
    startupWMClass = "EpicGamesLauncher";
    mimeTypes = [ "x-scheme-handler/com.epicgames.launcher" ];
  };
  # The EAC boot settings: CachyOS's signed kernel + what EAC checks on the kernel cmdline.
  eacSettings = {
    boot.kernelPackages = lib.mkForce eac.linuxPackages;
    boot.kernelPatches = lib.mkForce [ ];
    # Only CachyOS-signed modules load (module.sig_enforce=1); no out-of-tree modules.
    boot.extraModulePackages = lib.mkForce [ ];

    # AMD IOMMU is on by default, but EAC checks the cmdline text for "iommu.passthrough=0" AND
    # "intel_iommu=on" even on AMD CPUs ("This game requires iommu.passthrough=0 and
    # intel_iommu=on at boot"); intel_iommu is ignored on AMD.
    security.lsm = lib.mkForce [ "landlock" "lockdown" "yama" "integrity" "bpf" ];
    boot.kernelParams = [
      "lockdown=integrity"
      "iommu.passthrough=0"
      "intel_iommu=on"
      "module.sig_enforce=1"
      "sysctl.kernel.kexec_load_disabled=1"
    ];
    boot.kernel.sysctl."kernel.kexec_load_disabled" = 1;

    # Epic's EAC installer puts easyanticheat_eos in /usr/local/bin and its units in
    # /usr/lib/systemd/system. The binary runs through nix-ld (already enabled in program.nix).
    systemd.tmpfiles.rules = [
      "d /usr/local/bin 0755 root root -"
      "d /usr/lib/systemd/system/sockets.target.d 0755 root root -"
    ];
  };
in
{
  options.eac.asDefault = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = ''
      true: the EAC kernel + settings are the main system (Secure Boot stays on, "CachyOS EAC"
      first in the firmware BootOrder, set with `eac-boot setup`).
      false: they live in the "eac" specialisation, booted with `eac-boot` + Secure Boot toggle.
    '';
  };

  config = lib.mkMerge [
    {
      # Always on the ESP: the CachyOS-signed systemd-boot (copied verbatim, never re-signed) and
      # the CA in DER form, so the BIOS "Append db" dialog can find it.
      boot.loader.systemd-boot.extraFiles = {
        "EFI/cachyos-eac/systemd-bootx64.efi" = "${eac.systemdBootSigned}/systemd-bootx64.efi";
        "EFI/cachyos-eac/cachyos-eac-ca.der" = "${eac.signingKey}/cachyos-eac-ca.der";
      };
      environment.systemPackages = [ eac-boot epic-games epic-desktop ];
    }

    (lib.mkIf cfg.asDefault (lib.mkMerge [
      eacSettings
      {
        # Never let a rebuild touch firmware boot entries: "CachyOS EAC" must stay first in
        # BootOrder (NixOS's own systemd-boot is unsigned and refused with Secure Boot on).
        boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
      }
    ]))

    (lib.mkIf (!cfg.asDefault) {
      specialisation.eac.configuration = eacSettings // {
        system.nixos.tags = [ "eac" ];
      };
    })
  ];
}
