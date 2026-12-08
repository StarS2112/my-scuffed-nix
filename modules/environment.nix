{ config, lib, pkgs, ... }:

let
  # Short descriptions for `cmds`. Aliases without one show their command instead.
  aliasHelp = {
    rebuild = "stage all changes in ~/nixos-config, rebuild and switch";
    rebuild-force = "rebuild and switch without staging changes";
    update = "update flake inputs (everything except the EAC kernel); run rebuild after";
    edit-conf = "open the host config (app switches, EAC) in Kate";
    edit-flake = "open flake.nix (username, inputs) in Kate";
    edit-home = "open home/home.nix (git identity, dotfile links) in Kate";
    push-conf = "commit everything in ~/nixos-config and push";
    pull-conf = "pull ~/nixos-config from GitHub";
    f = "fastfetch";
    ff = "fetch (spinning 3D logo)";
  };

  pad = n: s: s + lib.strings.replicate (lib.max 1 (n - lib.stringLength s)) " ";
  aliasLines = lib.mapAttrsToList (
    name: cmd: "  ${pad 16 name}${aliasHelp.${name} or cmd}"
  ) config.environment.shellAliases;
  commandLines = lib.mapAttrsToList (name: desc: "  ${pad 16 name}${desc}") config.dots.commands;

  # `cmds`: list the aliases and commands this config provides
  cmds = pkgs.writeShellApplication {
    name = "cmds";
    runtimeInputs = with pkgs; [ gnused coreutils ];
    text = ''
      cat <<'EOF'
      Aliases (modules/environment.nix)
      ${lib.concatStringsSep "\n" aliasLines}

      Commands
      ${lib.concatStringsSep "\n" commandLines}
      EOF
      fishcfg="''${XDG_CONFIG_HOME:-$HOME/.config}/fish/config.fish"
      if [ -r "$fishcfg" ]; then
        echo
        echo "Fish aliases (home/config/fish/config.fish)"
        sed -nE "s/^[[:space:]]*alias[[:space:]]+([^[:space:]]+)[[:space:]]+(.*)$/\1\t\2/p" "$fishcfg" \
          | while IFS="$(printf '\t')" read -r name cmd; do
              cmd=''${cmd#[\"\']}; cmd=''${cmd%[\"\']}   # drop the surrounding quotes
              printf '  %-16s%s\n' "$name" "$cmd"
            done
      fi
    '';
  };
in
{
  options.dots.commands = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = { };
    description = "Commands listed by `cmds` (name = short description). Modules add their own.";
  };

  config = {
  environment.systemPackages = [ cmds ];
  dots.commands.cmds = "list these aliases and commands";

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
