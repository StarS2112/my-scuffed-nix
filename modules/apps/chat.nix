{ config, lib, pkgs, ... }:
{
  options.dots.chat.enable = lib.mkEnableOption "chat: Discord, Vesktop, Telegram";

  config = lib.mkIf config.dots.chat.enable {
    environment.systemPackages = with pkgs; [
      discord
      vesktop
      telegram-desktop
    ];
  };
}
