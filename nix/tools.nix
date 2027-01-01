{ pkgs ? import ./pkgs.nix }:
# Only expose desktop commands. Avoid shadowing the host's whole userland.
pkgs.buildEnv {
  name = "caelestia-tools";
  paths = with pkgs; [
    matugen imagemagick ffmpeg swappy
    (tesseract.override { enableLanguages = [ "eng" "osd" ]; })
    (cliphist.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        substituteInPlace cliphist.go \
          --replace-fail "len(input) > 5*1e6 { // don't store >5MB" "len(input) > 32*1e6 {"
      '';
    }))
    (wl-clipboard.overrideAttrs (old: {
      patches = (old.patches or []) ++ [ ./patches/jpeg-png-fallback.patch ];
      postPatch = (old.postPatch or "") + ''
        substituteInPlace src/types/copy-action.c \
          --replace-fail "@magick@" "${imagemagick}/bin/magick"
      '';
    }))
    (writeShellScriptBin "caelestia-copy-x11" ''
      set -euo pipefail
      umask 077
      tmp="$(${coreutils}/bin/mktemp -d -p "$XDG_RUNTIME_DIR")"
      trap '${coreutils}/bin/rm -rf -- "$tmp"' EXIT
      case "$1" in
        history) cliphist decode "$2" > "$tmp/input" ;;
        pin) ${coreutils}/bin/cat -- "$2" > "$tmp/input" ;;
        *) exit 2 ;;
      esac
      # Publish only a complete PNG. Keep the original in history.
      if [[ "$(${coreutils}/bin/head -c 4 "$tmp/input")" == $'\x89PNG' ]]; then
        img="$tmp/input"
      else
        img="$tmp/output.png"
        ${imagemagick}/bin/magick "$tmp/input[0]" -strip -define png:compression-level=6 \
          -define png:compression-filter=5 "$img"
      fi
      ${xclip}/bin/xclip -selection clipboard -in -t image/png < "$img" >/dev/null 2>&1
    '')
    app2unit
    (wl-clip-persist.overrideAttrs (old: {
      patches = (old.patches or []) ++ [ ./patches/clipboard-formats.patch ];
    }))
    brightnessctl ddcutil gpu-screen-recorder
  ];
  pathsToLink = [ "/bin" ];
}
