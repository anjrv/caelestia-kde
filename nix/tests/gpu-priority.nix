{ pkgs, shell }:
pkgs.stdenv.mkDerivation {
  name = "caelestia-gpu-priority-test";
  inherit (shell) src patches;
  nativeBuildInputs = [ pkgs.pkg-config ];
  buildInputs = [ pkgs.qt6.qtbase ];
  dontWrapQtApps = true;
  dontConfigure = true;
  buildPhase = ''
    services=shell/plugin/src/Caelestia/Services
    $CXX -std=c++20 -UNDEBUG -fPIC -I"$services" \
      ${./gpu-priority.cpp} "$services/gpuprobe.cpp" \
      $(pkg-config --cflags --libs Qt6Core) -o gpu-priority
    ./gpu-priority
  '';
  installPhase = "touch $out";
}
