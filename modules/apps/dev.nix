{ config, lib, pkgs, ... }:
{
  options.dots.dev.enable = lib.mkEnableOption "dev: Claude Code, Python with Pillow";

  config = lib.mkIf config.dots.dev.enable {
    environment.systemPackages = with pkgs; [
      claude-code
      (python3.withPackages (ps: [ ps.pillow ]))
    ];
  };
}
