{ pkgs ? import ./pkgs.nix }:
# Only expose desktop commands. Avoid shadowing the host's whole userland.
pkgs.buildEnv {
  name = "caelestia-tools";
  paths = with pkgs; [
    matugen imagemagick ffmpeg swappy
    (tesseract.override { enableLanguages = [ "eng" "osd" ]; })
    cliphist wl-clip-persist wl-clipboard app2unit
    brightnessctl ddcutil gpu-screen-recorder
  ];
  pathsToLink = [ "/bin" ];
}
