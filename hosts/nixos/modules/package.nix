{ inputs, pkgs, ... }:

{

  # Allow unfree packages
   nixpkgs.config.allowUnfree = true;

# List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
   environment.systemPackages = with pkgs; [
    (python3.withPackages (ps: [ ps.pillow ]))
    btop
    unrar
    easyeffects
    reaper
    gsmartcontrol
    gnome-disk-utility
    cava
    fuse
    vim
    claude-code
    fastfetch
    wget
    ntfs3g
    exfatprogs
    file
#     steam
    mangohud
    discord
    lsfg-vk
    lsfg-vk-ui
    vulkan-tools
    steam-run
    qbittorrent
    lutris
    protonplus
    inputs.fetch.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default
#     inputs.assella.packages.${pkgs.system}.default
    kitty
    brave
    vesktop
    telegram-desktop
    spicetify-cli
    kdePackages.partitionmanager
    kdePackages.dolphin
    kdePackages.filelight
    kdePackages.kate
    kdePackages.ktexteditor
    kdePackages.kio
    kdePackages.kio-extras
    kdePackages.kio-fuse
    kdePackages.kio-admin
    kdePackages.ark
    kdePackages.ffmpegthumbs
    kdePackages.qt6ct
    kdePackages.plasma-integration
    dconf
    bibata-cursors-translucent
    bibata-cursors
    android-tools
    scrcpy
    gvfs
    usbutils
    pciutils
    ffmpeg-full
    v4l-utils
    starship
    eza
    mpv
    imv
    qpwgraph
    xdg-desktop-portal-gtk
    xdg-desktop-portal
    wl-clipboard
    grim
    swappy
    slurp
    fuzzel
     _7zz
     peazip
    unzip
    xwayland-satellite
   ];
}
