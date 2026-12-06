{ config, lib, pkgs, ... }:
{
  options.dots.phone.enable = lib.mkEnableOption "phone: android-tools (adb), scrcpy";

  config = lib.mkIf config.dots.phone.enable {
    environment.systemPackages = with pkgs; [
      android-tools
      scrcpy
    ];
  };
}
