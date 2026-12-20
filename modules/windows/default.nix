{ config, lib, pkgs, ... }:

# dots.windows.enable: "Reboot to Windows" for a dual boot with Windows on another drive.
#
# reboot-windows sets the firmware's one-time BootNext to Windows' own "Windows Boot Manager"
# entry and restarts. Windows starts from its own SSD (Microsoft-signed, fine with Secure Boot),
# and the firmware forgets BootNext right away, so the next restart or power-on from Windows
# goes back to NixOS (CachyOS EAC stays first in BootOrder; see eac-boot-order in modules/eac).
#
# Windows' boot files are deliberately NOT copied to /boot: Windows started from such a copy
# treats NixOS's boot partition as its own and services its boot files there.
#
# Windows side: windows-keep-nixos-first.ps1 (run once in an admin PowerShell) re-puts
# "CachyOS EAC" first at every Windows start, in case Windows moves itself to the front.
# Requires a firmware entry named "Windows Boot Manager" (Windows creates it when installed in UEFI mode).
let
  reboot-windows = pkgs.writeShellApplication {
    name = "reboot-windows";
    runtimeInputs = with pkgs; [ efibootmgr gnused coreutils systemd ];
    text = ''
      # Allowed without a password (security.sudo.extraRules below).
      [ "$(id -u)" = 0 ] || exec sudo "$(readlink -f "$0")" "$@"
      num=$(efibootmgr | sed -nE 's/^Boot([0-9A-F]{4})\*? Windows Boot Manager(\s.*)?$/\1/p' | head -n1)
      if [ -z "$num" ]; then
        echo "reboot-windows: no 'Windows Boot Manager' firmware entry (Windows SSD unplugged?)" >&2
        exit 1
      fi
      efibootmgr --quiet --bootnext "$num"
      if ! efibootmgr | grep -qx "BootNext: $num"; then
        echo "reboot-windows: BootNext did not stick, not restarting" >&2
        exit 1
      fi
      echo "Restarting into Windows (Boot$num)..."
      systemctl reboot
    '';
  };

  # The menu entry asks first: the launcher's Recent tab puts the last-used app on top,
  # pre-selected, so one stray Enter/click would restart the PC. Cancel is the default button.
  confirm = pkgs.writeShellApplication {
    name = "reboot-windows-confirm";
    runtimeInputs = [ pkgs.zenity ];
    text = ''
      zenity --question --default-cancel --icon=reboot-windows \
        --title="Reboot to Windows" --ok-label="Restart into Windows" --cancel-label="Cancel" \
        --text="Restart into Windows now?\nUnsaved work in open apps will be lost." \
        || exit 0
      exec ${reboot-windows}/bin/reboot-windows
    '';
  };

  # Restart arrow around a four-pane window (reboot-windows.svg, made for this config).
  icon = pkgs.runCommand "reboot-windows-icon" { } ''
    install -Dm644 ${./reboot-windows.svg} $out/share/icons/hicolor/scalable/apps/reboot-windows.svg
  '';

  desktopItem = pkgs.makeDesktopItem {
    name = "reboot-windows";
    desktopName = "Reboot to Windows";
    comment = "Restart once into Windows; the next restart returns to NixOS";
    exec = "reboot-windows-confirm";
    icon = "reboot-windows";
    categories = [ "System" ];
  };
in
{
  options.dots.windows.enable = lib.mkEnableOption "\"Reboot to Windows\" (Windows on another drive)";

  config = lib.mkIf config.dots.windows.enable {
    environment.systemPackages = [ reboot-windows confirm desktopItem icon ];
    dots.commands = [ "reboot-windows" ];

    security.sudo.extraRules = [{
      groups = [ "wheel" ];
      commands = [{ command = "${reboot-windows}/bin/reboot-windows"; options = [ "NOPASSWD" ]; }];
    }];
  };
}
