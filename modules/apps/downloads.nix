{ config, lib, pkgs, ... }:
{
  options.dots.downloads.enable = lib.mkEnableOption "downloads: qBittorrent";

  config = lib.mkIf config.dots.downloads.enable {
    environment.systemPackages = with pkgs; [
      qbittorrent
    ];
  };
}
