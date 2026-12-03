# CachyOS's prebuilt, CachyOS-signed EAC kernel + the CachyOS-signed systemd-boot + the CachyOS
# EAC CA. Adapted from github:Afterlight0338/fortnite-nixos-claudified (NVIDIA parts removed: this
# machine has an AMD GPU, and amdgpu ships inside the signed kernel package).
#
# To update: bump pkgver/pkgrel, fix the hashes (a wrong hash just fails the build), and
# re-extract kernel-config from the new vmlinuz (scripts/extract-ikconfig).
{
  lib,
  pkgs,
  stdenvNoCC,
  fetchurl,
  zstd,
  kmod,
}:
let
  mirror = "https://mirror.cachyos.org/repo/x86_64/cachyos";
  pkgver = "7.3.7";
  pkgrel = "2";

  kernel = import ./kernel.nix {
    inherit lib stdenvNoCC fetchurl zstd kmod;
    sources.kernel = {
      pkgname = "linux-cachyos-eac";
      inherit pkgver pkgrel;
      modDirVersion = "${pkgver}-${pkgrel}-cachyos-eac";
      url = "${mirror}/linux-cachyos-eac-${pkgver}-${pkgrel}-x86_64.pkg.tar.zst";
      hash = "sha256-F0tSYYjsobYz0JxiVoXHLpS7inQElZCSAFJGyK2CUT8=";
    };
  };

  # cachyos-eac-ca.crt (PEM, for sbverify) and cachyos-eac-ca.der (for the BIOS "append db" dialog)
  signingKey = stdenvNoCC.mkDerivation {
    name = "cachyos-eac-signing-key-1-2";
    src = fetchurl {
      url = "${mirror}/cachyos-eac-signing-key-1-2-any.pkg.tar.zst";
      hash = "sha256-qnr47+0KwggYoPxCMiFQckI3arqzJJusQVJN3ztLxI0=";
    };
    nativeBuildInputs = [ zstd ];
    unpackPhase = ''tar --zstd -xf "$src"'';
    installPhase = ''
      install -Dm644 usr/share/cachyos-eac/cachyos-eac-ca.crt $out/cachyos-eac-ca.crt
      install -Dm644 usr/share/cachyos-eac/cachyos-eac-ca.der $out/cachyos-eac-ca.der
    '';
  };

  # The CachyOS-signed systemd-boot, byte for byte. Copied to the ESP as
  # EFI/cachyos-eac/systemd-bootx64.efi by boot.loader.systemd-boot.extraFiles.
  systemdBootSigned = stdenvNoCC.mkDerivation {
    name = "systemd-boot-cachyos-signed-262.2_1-1";
    src = fetchurl {
      url = "${mirror}/systemd-boot-cachyos-signed-262.2_1-1-x86_64.pkg.tar.zst";
      hash = "sha256-VVOov5qZydkkFEFOmRT7A1YIrr8AnDea8NNnJXqt/KY=";
    };
    nativeBuildInputs = [ zstd ];
    dontFixup = true;
    unpackPhase = ''tar --zstd -xf "$src"'';
    installPhase = "install -Dm644 usr/lib/systemd/boot/efi/systemd-bootx64.efi.signed $out/systemd-bootx64.efi";
  };
in
{
  inherit kernel signingKey systemdBootSigned;
  linuxPackages = lib.makeExtensible (self: {
    inherit kernel;
    inherit (pkgs) stdenv;
    kernelAtLeast = lib.versionAtLeast kernel.version;
    kernelOlder = lib.versionOlder kernel.version;
  });
}
