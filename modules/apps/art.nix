{ config, lib, pkgs, ... }:
{
  options.dots.art.enable = lib.mkEnableOption "art: Krita";

  config = lib.mkIf config.dots.art.enable {
    environment.systemPackages = with pkgs; [
      krita
    ];
  };
}
