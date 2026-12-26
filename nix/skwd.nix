{ pkgs ? import ./pkgs.nix, radeon ? false }:
let
  inherit (pkgs) lib;
  sources = import ./skwd-sources.nix { inherit pkgs; };
  package = pname: version: archives: extra: pkgs.stdenvNoCC.mkDerivation ({
    inherit pname version;
    meta.platforms = [ "x86_64-linux" ];
    nativeBuildInputs = with pkgs; [ autoPatchelfHook zstd ];
    dontUnpack = true;
    dontStrip = true;
    installPhase = ''
      mkdir -p "$out"
      for archive in ${lib.escapeShellArgs archives}; do
        tar --zstd -xf "$archive" -C "$out" --strip-components=1 usr
      done
      runHook postInstall
    '';
  } // extra);
in {
  suite = package "skwd-suite" "1.0.0-beta.29"
    (with sources; [ wall deck paper lens ]) {
      nativeBuildInputs = with pkgs; [ autoPatchelfHook zstd makeWrapper ];
      buildInputs = with pkgs; [
        stdenv.cc.cc.lib freetype alsa-lib shaderc.lib dav1d libva zlib libdrm
      ];
      # These are also opened via dlopen by the Rust picker and renderers.
      runtimeDependencies = with pkgs; map lib.getLib [
        wayland fontconfig libxkbcommon vulkan-loader libglvnd libpulseaudio
        libx11 libxi libxcursor libyuv
      ];
      postInstall = ''
        addAutoPatchelfSearchPath "$out/lib/skwd-paper"
        # Only the desktop composition knows the model and tool paths.
        rm "$out/lib/systemd/user/skwd-walld.service"
        ${lib.optionalString radeon ''
          # Plasma executes this sibling of skwd-paper-v2 directly. It does
          # not inherit the daemon's Vulkan driver settings.
          mkdir -p "$out/libexec"
          mv "$out/bin/skwd-wall-vk" "$out/libexec/"
          makeWrapper "$out/libexec/skwd-wall-vk" "$out/bin/skwd-wall-vk" \
            --set VK_DRIVER_FILES "${pkgs.mesa}/share/vulkan/icd.d/radeon_icd.x86_64.json"
        ''}
      '';
    };

  models = package "skwd-models" "1.0.0" [ sources.semantic sources.drawing ] {
    buildInputs = [ pkgs.stdenv.cc.cc.lib ];
    postInstall = ''
      substituteInPlace "$out/share/skwd-deck/models/drawing/pack.json" \
        --replace-fail /usr/share/skwd-lens "$out/share/skwd-lens"
    '';
  };
}
