# Tweaks for this machine only (my tablet, my mouse, my GPU). Not needed on other machines:
# drop the ./local import in ../configuration.nix, or remove the files you don't need.
{
  imports = [
    ./tablet.nix
    ./mouse.nix
    ./chromium-amd-fix.nix
    ./windows.nix
  ];
}
