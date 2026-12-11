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
      icoutils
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

      # Temp folder on the same mount as ~/Downloads: the self-updater first moves the current
      # AppImage into $TMPDIR, and /tmp is a separate mount inside steam-run ("cross-device link").
      tmp="''${XDG_CACHE_HOME:-$HOME/.cache}/epic-games/tmp"
      mkdir -p "$tmp"
      export TMPDIR="$tmp"
      mnt=$(mktemp -d "$tmp/.mount_EpicGa.XXXXXX")
      # NixOS's setuid fusermount3 (the plain fuse3 package's copy cannot unmount).
      fum=/run/wrappers/bin/fusermount3
      cleanup() { "$fum" -u "$mnt" 2>/dev/null || "$fum" -uz "$mnt" 2>/dev/null || true; rmdir "$mnt" 2>/dev/null || true; }
      trap cleanup EXIT
      squashfuse -o "offset=$offset" "$img" "$mnt" || { echo "epic-games: could not mount $img" >&2; exit 1; }

      # Menu icons, taken from the user's own files (Epic's logos are not in this repo): the launcher
      # icon from the AppImage, Fortnite's from its .exe once it is installed. Never fatal.
      install_icons() {
        local data icons fn_dir exe name tmp
        data=''${XDG_DATA_HOME:-$HOME/.local/share}
        icons="$data/icons/hicolor/256x256/apps"
        mkdir -p "$icons"
        cmp -s "$mnt/epic-games-launcher.png" "$icons/epic-games-launcher.png" \
          || install -m644 "$mnt/epic-games-launcher.png" "$icons/epic-games-launcher.png"
        [ -s "$icons/fortnite.png" ] && return 0
        fn_dir=$(python3 -I -c '
      import json, sys
      d = ""
      for line in open(sys.argv[1]):
          try:
              e = json.loads(line)
          except ValueError:
              continue
          if e.get("artifactId") == "Fortnite" and e.get("dir"):
              d = e["dir"]
      print(d)' "$data/com.epicgames.eglv2/installations.jsonl" 2>/dev/null) || return 0
        exe="$fn_dir/FortniteGame/Binaries/Win64/FortniteLauncher.exe"
        [ -n "$fn_dir" ] && [ -f "$exe" ] || return 0
        # The largest icon image in the .exe (a 256x256 PNG).
        name=$(wrestool -l -t3 "$exe" 2>/dev/null \
          | sed -nE 's/.*--name=([^ ]+) .*size=([0-9]+)\].*/\2 \1/p' | sort -rn | head -n1 | cut -d' ' -f2)
        [ -n "$name" ] || return 0
        tmp="$icons/.fortnite.png.tmp"
        if wrestool -x -t3 -n "$name" --raw "$exe" > "$tmp" 2>/dev/null \
          && [ "$(head -c 4 "$tmp" | od -An -tx1 | tr -d ' \n')" = 89504e47 ]; then
          mv "$tmp" "$icons/fortnite.png"
        else
          rm -f "$tmp"
        fi
      }
      install_icons || true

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
  # Starts Fortnite through the launcher's deep link (the launcher's own "desktop shortcut" would
  # run the .AppImage directly, without this wrapper). App id = namespace:itemId:artifactId from
  # ~/.local/share/com.epicgames.eglv2/installations.jsonl. "%%" is a literal "%" in a .desktop Exec.
  fortniteItem = pkgs.makeDesktopItem {
    name = "fortnite";
    desktopName = "Fortnite";
    comment = "Fortnite (via the Epic Games Launcher)";
    exec = ''epic-games "com.epicgames.launcher://apps/fn%%3A4fe75bbc5a674f4f9b356b5c90567da5%%3AFortnite?action=launch&silent=true"'';
    icon = "fortnite";
    categories = [ "Game" ];
  };
in
[
  launcher
  desktopItem
  fortniteItem
]
