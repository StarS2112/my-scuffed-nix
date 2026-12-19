# Optional app groups. Each one is off by default: switch it on with `dots.<group>.enable = true;`
# in the host's configuration.nix (see hosts/nixos/configuration.nix for the full list).
{
  imports = [
    ./gaming.nix
    ./streaming.nix
    ./chat.nix
    ./browser.nix
    ./media.nix
    ./audio-tools.nix
    ./phone.nix
    ./disks.nix
    ./dev.nix
    ./downloads.nix
    ./art.nix
    ./music.nix
  ];
}
