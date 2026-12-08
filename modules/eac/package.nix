# CachyOS's prebuilt, CachyOS-signed EAC kernel + the CachyOS-signed systemd-boot + the CachyOS
# EAC CA. Adapted from github:Afterlight0338/fortnite-nixos-claudified (NVIDIA parts removed: this
# machine has an AMD GPU, and amdgpu ships inside the signed kernel package).
#
# Versions and hashes live in pins.json. To update them: `eac-update` (see "Updating the kernel"
# in README.md), which also re-extracts kernel-config from the new image.
{
  lib,
  pkgs,
  stdenvNoCC,
  fetchurl,
  zstd,
  kmod,
}:
let
  # CachyOS's mirror only keeps the current version of each package; superseded versions move to
  # the archive. Trying both keeps this pin buildable after CachyOS moves on, so `update` (a new
  # nixpkgs) never breaks it. The hashes make sure both places serve the identical, signed file.
  mirror = "https://mirror.cachyos.org/repo/x86_64/cachyos";
  archive = "https://archive.cachyos.org/archive/cachyos";
  cachyosUrls = file: [
    "${mirror}/${file}"
    "${archive}/${file}"
  ];
  pins = lib.importJSON ./pins.json;
  inherit (pins.kernel) pkgver pkgrel;

  kernel = import ./kernel.nix {
    inherit lib stdenvNoCC fetchurl zstd kmod;
    sources.kernel = {
      pkgname = "linux-cachyos-eac";
      inherit pkgver pkgrel;
      modDirVersion = "${pkgver}-${pkgrel}-cachyos-eac";
      urls = cachyosUrls "linux-cachyos-eac-${pkgver}-${pkgrel}-x86_64.pkg.tar.zst";
      inherit (pins.kernel) hash;
    };
  };

  # cachyos-eac-ca.crt (PEM, for sbverify) and cachyos-eac-ca.der (for the BIOS "append db" dialog)
  signingKey = stdenvNoCC.mkDerivation {
    name = "cachyos-eac-signing-key-${pins.signingKey.version}";
    src = fetchurl {
      urls = cachyosUrls "cachyos-eac-signing-key-${pins.signingKey.version}-any.pkg.tar.zst";
      inherit (pins.signingKey) hash;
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
    name = "systemd-boot-cachyos-signed-${pins.systemdBoot.version}";
    src = fetchurl {
      urls = cachyosUrls "systemd-boot-cachyos-signed-${pins.systemdBoot.version}-x86_64.pkg.tar.zst";
      inherit (pins.systemdBoot) hash;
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
