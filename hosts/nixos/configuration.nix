# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, pkgs, inputs, ... }:
 {
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
      # The shared config: desktop, terminal, core apps, and the optional groups below.
      ../../modules
      # Tweaks for this machine only (tablet, mouse, AMD GPU fix).
      ./local
     ];

  # Optional app groups, all off unless switched on here (see modules/apps/).
  dots = {
    gaming = {
      enable = true;    # Steam, steam-run, Lutris, ProtonPlus, MangoHud, lsfg-vk
      slsSteam = true;  # SLSsteam injected into Steam (false = plain Steam)
    };
    streaming.enable = true;   # OBS Studio + plugins, v4l-utils
    chat.enable = true;        # Discord, Vesktop, Telegram
    browser.enable = true;     # Brave
    media.enable = true;       # ffmpeg (full), spicetify, cava
    audioTools.enable = true;  # EasyEffects, qpwgraph
    phone.enable = true;       # android-tools, scrcpy
    disks.enable = true;       # Partition Manager, Filelight, GSmartControl, smartd
    dev.enable = true;         # Claude Code, Python
    downloads.enable = true;   # qBittorrent
    art.enable = true;         # Krita
    music.enable = true;       # LMMS
    windows.enable = true;     # "Reboot to Windows" (Windows 11 on the AGI SSD)
  };

  # Fortnite / Easy Anti-Cheat (modules/eac/README.md).
  eac = {
    enable = true;
    # CachyOS's signed EAC kernel is the main kernel (Secure Boot on).
    # false = normal kernel, EAC as a separate "eac" boot entry.
    asDefault = true;
  };

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "26.05"; # Did you read the comment?

}
