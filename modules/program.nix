{pkgs, inputs,  ... }:

{
  #fish
  programs.fish.enable = true;

  #appimage-run
 programs.appimage = {
  enable = true;
  binfmt = true;
  package = pkgs.appimage-run.override {
    extraPkgs = pkgs: with pkgs; [
      icu
      stdenv.cc.cc.lib   # ← this provides libstdc++.so.6 (fixes your error)
      # add more later if needed, e.g.:
      zstd
      libGL
      xorg.libxcb
    ];
  };
};

  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [ icu openssl zlib ];
}
