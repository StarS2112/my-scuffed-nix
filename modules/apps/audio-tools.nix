{ config, lib, pkgs, ... }:
{
  options.dots.audioTools.enable = lib.mkEnableOption "audio tools: EasyEffects, qpwgraph";

  config = lib.mkIf config.dots.audioTools.enable {
    environment.systemPackages = with pkgs; [
      easyeffects
      qpwgraph
    ];
  };
}
