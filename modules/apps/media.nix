{ config, lib, pkgs, ... }:
{
  options.dots.media.enable = lib.mkEnableOption "media extras: ffmpeg (full), spicetify, cava";

  config = lib.mkIf config.dots.media.enable {
    environment.systemPackages = with pkgs; [
      ffmpeg-full
      spicetify-cli
      cava
    ];
  };
}
