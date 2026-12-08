{ config, lib, pkgs, ... }:

let
  names = lib.concatStringsSep " ";
  cmds = pkgs.writeShellApplication {
    name = "cmds";
    runtimeInputs = with pkgs; [ gnused coreutils ];
    text = ''
      fish=$(sed -nE "s/^[[:space:]]*alias[[:space:]]+([^[:space:]]+).*/\1/p" \
        "''${XDG_CONFIG_HOME:-$HOME/.config}/fish/config.fish" 2>/dev/null | tr '\n' ' ')
      echo "aliases:  ${names (builtins.attrNames config.environment.shellAliases)}"
      echo "fish:     $fish"
      echo "commands: ${names (lib.sort lib.lessThan config.dots.commands)}"
    '';
  };
in
{
  options.dots.commands = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "Commands listed by `cmds`. Modules add their own.";
  };

  config = {
  environment.systemPackages = [ cmds ];
  dots.commands = [ "cmds" ];

  environment.etc."xdg/menus/applications.menu".source =
    "${pkgs.kdePackages.plasma-workspace}/etc/xdg/menus/plasma-applications.menu";

  #use Wayland for electron/chromium stuff
  environment.sessionVariables.NIXOS_OZONE_WL = "1";
  environment.sessionVariables. QT_QPA_PLATFORMTHEME = "kde";

  environment.shellAliases = {
    f = "fastfetch";
    ff = "fetch";
    rebuild-force =  "sudo nixos-rebuild switch --flake ~/nixos-config/#nixos";
    rebuild = "git -C ~/nixos-config add . && sudo nixos-rebuild switch --flake ~/nixos-config/#nixos";
    update = "nix flake update --flake ~/nixos-config";
    edit-conf = "kate ~/nixos-config/hosts/nixos/configuration.nix";
    edit-flake = "kate ~/nixos-config/flake.nix";
    edit-home = "kate ~/nixos-config/home/home.nix";
    push-conf = "git -C ~/nixos-config add . && echo 'Enter commit message:' && read msg && git -C ~/nixos-config commit -m \"$msg\" && git -C ~/nixos-config push origin master";
    pull-conf = "git -C ~/nixos-config pull origin master";
  };
  };
}
