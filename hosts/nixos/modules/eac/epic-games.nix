# `epic-games` + its app menu entry: the official Epic Games Launcher (Linux AppImage) on NixOS.
#
# * Runs the newest ~/Downloads/EpicGamesLauncher*.AppImage the way a real AppImage runs: its squashfs
#   is mounted at $TMPDIR/.mount_EpicGa.* and APPIMAGE points at the file. The launcher's built-in
#   self-updater only works then (otherwise: "Linux install is neither a .deb nor an AppImage"; Tauri
#   only accepts APPIMAGE when the running binary is under $TMPDIR/.mount_*). The updater replaces
#   the .AppImage file in place, so the next start runs the new version.
#   Executing the .AppImage itself is not used: programs.appimage.binfmt routes that to appimage-run,
#   and the setuid fusermount does not work inside steam-run's sandbox.
# * steam-run with the host /tmp: EAC's setup unpacks itself to /tmp and is started via
#   systemd-run outside the sandbox, so a private /tmp fails with "service installation failed
#   with 203".
# * Extra libraries the launcher needs that steam-run lacks (libgpg-error.so.0 etc.).
{ lib, pkgs }:
let
  steamRunHostTmp = (pkgs.steam.override { privateTmp = false; }).run;
  extraLibs = lib.makeLibraryPath (
    with pkgs;
    [
      libgpg-error
      libgcrypt
      e2fsprogs
      gmp
    ]
  );

  launcher = pkgs.writeShellApplication {
    name = "epic-games";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      python3
      squashfuse
      libnotify
    ];
    text = ''
      img=$(find "$HOME/Downloads" -maxdepth 1 -name 'EpicGamesLauncher*.AppImage' -printf '%T@ %p\n' 2>/dev/null \
        | sort -rn | head -n1 | cut -d' ' -f2-)
      if [ -z "$img" ]; then
        notify-send "Epic Games" "No EpicGamesLauncher*.AppImage in ~/Downloads" || true
        echo "No EpicGamesLauncher*.AppImage in ~/Downloads" >&2
        exit 1
      fi

      # The squashfs starts right after the AppImage's ELF runtime (end of its section headers).
      offset=$(python3 -I -c '
      import struct, sys
      h = open(sys.argv[1], "rb").read(64)
      shoff, = struct.unpack_from("<Q", h, 0x28)
      shentsize, shnum = struct.unpack_from("<HH", h, 0x3a)
      print(shoff + shentsize * shnum)' "$img")

      tmp=''${TMPDIR:-/tmp}
      mnt=$(mktemp -d "$tmp/.mount_EpicGa.XXXXXX")
      # NixOS's setuid fusermount3 (the plain fuse3 package's copy cannot unmount).
      fum=/run/wrappers/bin/fusermount3
      cleanup() { "$fum" -u "$mnt" 2>/dev/null || "$fum" -uz "$mnt" 2>/dev/null || true; rmdir "$mnt" 2>/dev/null || true; }
      trap cleanup EXIT
      squashfuse -o "offset=$offset" "$img" "$mnt" || { echo "epic-games: could not mount $img" >&2; exit 1; }

      # Not exec: the mount has to be removed when the launcher exits.
      APPIMAGE="$img" APPDIR="$mnt" ARGV0="$img" \
      LD_LIBRARY_PATH="${extraLibs}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
        ${steamRunHostTmp}/bin/steam-run "$mnt/AppRun" "$@"
    '';
  };

  desktopItem = pkgs.makeDesktopItem {
    name = "epic-games-launcher";
    desktopName = "Epic Games Launcher";
    comment = "Epic Games Launcher (AppImage via steam-run)";
    exec = "epic-games %u";
    icon = "epic-games-launcher";
    categories = [ "Game" ];
    startupWMClass = "EpicGamesLauncher";
    # Also registers the com.epicgames.launcher:// link handler (login, store links).
    mimeTypes = [ "x-scheme-handler/com.epicgames.launcher" ];
  };
in
[
  launcher
  desktopItem
]
