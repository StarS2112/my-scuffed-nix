{ config, lib, pkgs, ... }:
{
  options.dots.browser.enable = lib.mkEnableOption "browser: Brave";

  config = lib.mkIf config.dots.browser.enable {
    environment.systemPackages = with pkgs; [
      brave
    ];
  };
}
