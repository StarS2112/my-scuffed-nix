{ inputs, pkgs, ... }:

{

  # Allow unfree packages
   nixpkgs.config.allowUnfree = true;

# Core packages: always installed. Optional app groups are in ./apps (dots.<group>.enable).
  # You can use https://search.nixos.org/ to find more packages (and options).
   environment.systemPackages = with pkgs; [
    btop
    unrar
    fuse
    vim
    fastfetch
    wget
    ntfs3g
    exfatprogs
    file
    inputs.fetch.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default
#     inputs.assella.packages.${pkgs.system}.default
    kitty
    kdePackages.dolphin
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
    gvfs
    usbutils
    pciutils
    starship
    eza
    mpv
    imv
    xdg-desktop-portal-gtk
    xdg-desktop-portal
    wl-clipboard
    grim
    swappy
    slurp
    fuzzel
     _7zz
    unzip
    xwayland-satellite
   ];
}
