{ config, pkgs, ... }:

{
  boot.loader.systemd-boot.enable = true;
  # Show only the newest 10 NixOS generations in the boot menu.
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.supportedFilesystems = [ "ntfs" "exfat"];
}
