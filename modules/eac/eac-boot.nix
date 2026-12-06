# `eac-boot`: firmware boot entry + checks for the CachyOS-signed EAC boot.
#   setup   create the "CachyOS EAC" firmware entry and place it in BootOrder
#           (first when EAC is the main system, last otherwise)
#   status  show what EAC checks (Secure Boot, lockdown, signed modules, ...)
#   boot    specialisation mode only: one-shot reboot into the "eac" entry via the BIOS
#   cancel  undo a pending `eac-boot boot`
{
  lib,
  pkgs,
  eac,
  asDefault,
}:
let
  esp = "/boot";
  fwLabel = "CachyOS EAC";
  loaderPath = "\\EFI\\cachyos-eac\\systemd-bootx64.efi";
in
pkgs.writeShellApplication {
  name = "eac-boot";
  runtimeInputs = with pkgs; [
    coreutils
    gnugrep
    gnused
    efibootmgr
    sbsigntool
    systemd
    util-linux
  ];
  text = ''
    [ "$(id -u)" = 0 ] || exec sudo "$0" "$@"
    ESP=${esp}
    CA=${eac.signingKey}/cachyos-eac-ca.crt
    die() { echo "eac-boot: $*" >&2; exit 1; }

    fw_num() { efibootmgr | sed -nE 's/^Boot([0-9A-F]{4})\*? ${fwLabel}(\s.*)?$/\1/p' | head -n1; }
    boot_order() { efibootmgr | sed -n 's/^BootOrder: *//p'; }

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

    case "''${1:-${if asDefault then "status" else "boot"}}" in
      setup)
        # ASUS only lists BootOrder entries in Boot Override / the F8 menu, so the entry has to be
        # in BootOrder. --create-only: efibootmgr itself never reorders anything.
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
        order=$(boot_order)
        rest=$(printf '%s\n' "$order" | tr ',' '\n' | grep -vx "$num" | paste -sd, || true)
        ${
          if asDefault then
            ''
              # EAC is the main system: CachyOS EAC first.
              new="$num''${rest:+,$rest}"''
          else
            ''
              # EAC is a separate boot: CachyOS EAC last, the normal boot stays first.
              new="''${rest:+$rest,}$num"''
        }
        if [ "$order" = "$new" ]; then
          echo "BootOrder already correct: $order"
        else
          efibootmgr --quiet --bootorder "$new" || die "could not set BootOrder"
          echo "BootOrder: $order -> $(boot_order)"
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
        echo "BootOrder:        $(boot_order)"
        echo "EAC service:      $(systemctl is-active easyanticheat_eos 2>/dev/null || true)"
        ;;

      boot)
        if ${lib.boolToString asDefault}; then
          echo "EAC is the main system (eac.asDefault = true): just reboot, Secure Boot stays on."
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
         Not listed? Run 'eac-boot setup' once.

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
        echo "usage: eac-boot [setup|status|boot|cancel]" >&2
        exit 2
        ;;
    esac
  '';
}
