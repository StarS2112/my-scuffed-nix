{ pkgs, username, ... }:

{
  users.users.${username} = {
    isNormalUser = true;
    description = "${username}-nix";
    extraGroups = [ "networkmanager" "wheel" "audio" ];
    packages = with pkgs; [];
    shell = pkgs.fish;
  };
}
