{ lib, pkgs, ... }:

# Windows 11 (on the AGI SSD) in the systemd-boot menu.
#
# systemd-boot only lists Windows automatically when Windows' boot manager is on its own boot
# partition, and Windows sits on another disk with its own. So windows-boot-sync copies
# EFI/Microsoft from Windows' boot partition (found by its partition ID, so drive letters don't
# matter) to /boot. systemd-boot then shows "Windows Boot Manager" below the NixOS entries. It is
# Microsoft-signed, so it also starts with Secure Boot on through the CachyOS-signed systemd-boot.
# Runs on every rebuild (never fails it) so the copy follows Windows updates.
let
  windowsEsp = "/dev/disk/by-partuuid/d55acf02-4321-4d50-aa72-daed2448e0ad";

  windows-boot-sync = pkgs.writeShellApplication {
    name = "windows-boot-sync";
    runtimeInputs = with pkgs; [ coreutils util-linux rsync ];
    text = ''
      [ "$(id -u)" = 0 ] || exec sudo "$0" "$@"
      quiet=0; [ "''${1:-}" = "--quiet" ] && quiet=1
      say() { [ "$quiet" = 1 ] || echo "windows-boot-sync: $*"; }

      if [ ! -e ${windowsEsp} ]; then
        say "Windows boot partition not found (drive unplugged?), nothing to do"
        exit 0
      fi
      mnt=$(mktemp -d)
      trap 'umount "$mnt" 2>/dev/null || true; rmdir "$mnt"' EXIT
      mount -t vfat -o ro ${windowsEsp} "$mnt"
      if [ ! -f "$mnt/EFI/Microsoft/Boot/bootmgfw.efi" ]; then
        say "no Windows boot manager on ${windowsEsp}, nothing copied"
        exit 0
      fi
      mkdir -p /boot/EFI/Microsoft
      rsync -rt --delete "$mnt/EFI/Microsoft/" /boot/EFI/Microsoft/
      say "copied Windows Boot Manager to /boot/EFI/Microsoft ($(du -sh /boot/EFI/Microsoft | cut -f1))"
    '';
  };
in
{
  environment.systemPackages = [ windows-boot-sync ];
  dots.commands = [ "windows-boot-sync" ];

  boot.loader.systemd-boot.extraInstallCommands = lib.mkAfter ''
    ${windows-boot-sync}/bin/windows-boot-sync --quiet || true
  '';
}
