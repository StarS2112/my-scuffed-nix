{ config, lib, pkgs, ... }:
{
  options.dots.disks.enable = lib.mkEnableOption "disk tools: KDE Partition Manager, Filelight, GSmartControl, smartd";

  config = lib.mkIf config.dots.disks.enable {
    environment.systemPackages = with pkgs; [
      kdePackages.partitionmanager
      kdePackages.filelight
      gsmartcontrol
    ];
    # Disk health monitoring
    services.smartd = {
      enable = true;
      autodetect = true;
    };
  };
}
