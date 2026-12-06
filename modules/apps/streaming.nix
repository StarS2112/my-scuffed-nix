{ config, lib, pkgs, ... }:
{
  options.dots.streaming.enable = lib.mkEnableOption "streaming/recording: OBS Studio with plugins, v4l-utils";

  config = lib.mkIf config.dots.streaming.enable {
    programs.obs-studio = {
      enable = true;
      plugins = with pkgs.obs-studio-plugins; [
        wlrobs
        obs-backgroundremoval
        obs-pipewire-audio-capture
        obs-vaapi # AMD hardware encoding
        obs-gstreamer
        obs-vkcapture
        obs-aitum-multistream
      ];
    };
    environment.systemPackages = [ pkgs.v4l-utils ];
  };
}
