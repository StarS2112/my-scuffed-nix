{ config, lib, pkgs, ... }:
{
  options.dots.music.enable = lib.mkEnableOption "music production: LMMS";

  config = lib.mkIf config.dots.music.enable {
    environment.systemPackages = with pkgs; [
      lmms
    ];
  };
}
