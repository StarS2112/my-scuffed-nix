{ pkgs, ... }:

# Workaround: Chromium-based apps crash their GPU process on this RX 550.
#
# Mesa 26.3 + older AMD GPUs (GFX6-8, e.g. Polaris / RX 550) on native Wayland: Chromium's GPU
# process aborts (SIGILL, exit code 132) three times at startup, then falls back to software
# rendering (--use-gl=disabled). That breaks things like video in Vesktop/Discord calls.
# Seen here since the 7.3 kernel; Mesa was 26.3.0 before that too.
#
# Fixed upstream in Chromium 160 ("[ozone] Don't range-check DRM modifier halves as EGLint",
# CL 8847181). Remove this module once Brave and Electron (Vesktop, Discord) are on Chromium 160+.
#
# AMD_DEBUG=notiling makes Mesa avoid tiled buffers for these apps only (games keep tiling).
let
  noTiling =
    pkg:
    pkgs.symlinkJoin {
      name = "${pkg.name}-amd-notiling";
      paths = [ pkg ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        for b in "$out"/bin/*; do
          wrapProgram "$b" --set AMD_DEBUG notiling
        done
        # Menu entries that start the original by its store path (Brave does) must point here.
        # Others (Exec=vesktop, Exec=Discord) go through PATH and already reach the wrapper.
        materialize() { # a symlinked dir -> a real dir of symlinks, so files in it can be replaced
          [ -L "$1" ] || return 0
          local t; t=$(readlink -f "$1"); rm "$1"; mkdir "$1"
          for e in "$t"/*; do ln -s "$e" "$1/"; done
        }
        if grep -qs "${pkg}/bin/" "$out"/share/applications/*.desktop; then
          materialize "$out/share"
          materialize "$out/share/applications"
          for d in "$out"/share/applications/*.desktop; do
            grep -q "${pkg}/bin/" "$d" || continue
            cp --remove-destination "$(readlink -f "$d")" "$d"
            substituteInPlace "$d" --replace-fail "${pkg}/bin/" "$out/bin/"
          done
        fi
      '';
      inherit (pkg) meta;
    };
in
{
  nixpkgs.overlays = [
    (final: prev: {
      brave = noTiling prev.brave;
      discord = noTiling prev.discord;
      vesktop = noTiling prev.vesktop;
    })
  ];
}
