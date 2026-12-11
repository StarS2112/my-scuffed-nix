{ config, lib, pkgs, ... }:
{
  options.dots.chat.enable = lib.mkEnableOption "chat: Discord, Vesktop, Telegram";

  config = lib.mkIf config.dots.chat.enable {
    # Discord 1.0.171 dropped its old module loader; without its own updater (unused on NixOS) it
    # only finds discord_desktop_core etc. through build_info.json's localModulesRoot, which the
    # nixpkgs package doesn't set yet ("Cannot find module 'discord_desktop_core'"). Point it at
    # the package's own modules. mkBefore: runs before overlays that wrap discord (AMD GPU fix).
    # Remove once nixpkgs sets localModulesRoot itself.
    nixpkgs.overlays = lib.mkBefore [
      (final: prev: {
        discord = prev.discord.override {
          unwrappedDiscord = prev.discord.unwrappedDiscord.overrideAttrs (old: {
            postInstall = (old.postInstall or "") + ''
              bi=$out/opt/Discord/resources/build_info.json
              ${final.jq}/bin/jq --arg root "$out/opt/Discord/modules" '. + {localModulesRoot: $root}' \
                "$bi" > "$bi.tmp"
              mv "$bi.tmp" "$bi"
            '';
          });
        };
      })
    ];

    environment.systemPackages = with pkgs; [
      discord
      vesktop
      telegram-desktop
    ];

    # Vesktop's game detection can't see Wine/Proton games (it matches the executable, which is
    # always Wine). wine-rpc finds them by their .exe name and reports them to Vesktop's arRPC,
    # so they show as "Playing ...". `python3 wine-rpc.py --scan` lists what it would report.
    systemd.user.services.wine-rpc = {
      description = "Show Wine/Proton games as Playing in Vesktop";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        ExecStart = "${pkgs.python3}/bin/python3 -I ${./wine-rpc.py}";
        Restart = "on-failure";
        RestartSec = 10;
      };
    };
  };
}
