{ config, pkgs, ... }:
let
  # Where this repo is cloned (must be ~/nixos-config); the dotfiles below are linked from it.
  repo = "${config.home.homeDirectory}/nixos-config";
in
{
  home.stateVersion = "26.05";
  home.packages = [
    pkgs.htop
  ];

  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "StarS2112";
        email = "nxagamersb@gmail.com";
      };
      init.defaultBranch = "main";
      pull.rebase = true;
      core.editor = "kate";
    };
  };

  programs.starship = {
    enable = true;
    enableFishIntegration = false;
  };

  # Direct out-of-store symlinks for instant dotfile editing without rebuilding
  xdg.dataFile."noctalia".source = config.lib.file.mkOutOfStoreSymlink "${repo}/home/local/share/noctalia";
  xdg.stateFile."noctalia".source = config.lib.file.mkOutOfStoreSymlink "${repo}/home/local/state/noctalia";
  xdg.configFile."fish".source = config.lib.file.mkOutOfStoreSymlink "${repo}/home/config/fish";
  xdg.configFile."fastfetch".source = config.lib.file.mkOutOfStoreSymlink "${repo}/home/config/fastfetch";
  xdg.configFile."kitty".source = config.lib.file.mkOutOfStoreSymlink "${repo}/home/config/kitty";
  xdg.configFile."noctalia".source = config.lib.file.mkOutOfStoreSymlink "${repo}/home/config/noctalia";
  xdg.configFile."obs-studio".source = config.lib.file.mkOutOfStoreSymlink "${repo}/home/config/obs-studio";
  xdg.configFile."umbriel".source = config.lib.file.mkOutOfStoreSymlink "${repo}/home/config/umbriel";
  xdg.configFile."starship.toml".source = config.lib.file.mkOutOfStoreSymlink "${repo}/home/config/starship/starship.toml";
}
