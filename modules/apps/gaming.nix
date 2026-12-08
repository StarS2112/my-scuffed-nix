{ config, lib, pkgs, inputs, ... }:
let
  cfg = config.dots.gaming;
  sls = inputs.sls-steam.packages.${pkgs.stdenv.hostPlatform.system}.sls-steam;
in
{
  options.dots.gaming = {
    enable = lib.mkEnableOption "gaming: Steam, steam-run, Lutris, ProtonPlus, MangoHud, lsfg-vk";
    # A Steam client modification (github:AceSLS/SLSsteam), injected with LD_AUDIT. Off = plain Steam.
    slsSteam = lib.mkEnableOption "SLSsteam inside Steam";
  };

  config = lib.mkIf cfg.enable {
    programs.steam = {
      enable = true;
      package = lib.mkIf cfg.slsSteam (
        pkgs.steam.override {
          extraEnv = {
            LD_AUDIT = "${sls}/library-inject.so:${sls}/SLSsteam.so";
          };
        }
      );
    };

    environment.systemPackages = with pkgs; [
      steam-run
      lutris
      protonplus
      mangohud
      lsfg-vk
      lsfg-vk-ui
      vulkan-tools
    ];

  systemd.user.tmpfiles.rules = lib.mkIf cfg.slsSteam [
      "d %h/.local/share/SLSsteam 0755 - - -"
      "L+ %h/.local/share/SLSsteam/SLSsteam.so - - - - ${sls}/SLSsteam.so"
      "L+ %h/.local/share/SLSsteam/library-inject.so - - - - ${sls}/library-inject.so"
    ];
  };
}
