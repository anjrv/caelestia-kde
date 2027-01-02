{ pkgs }:
# Keep the shell's entire in-process dependency graph on one snapshot.
let
  inherit (pkgs) lib qt6 kdePackages quickshell;
  revision = lib.trim (builtins.readFile ../scripts/m3shapes-revision);
  shapes = builtins.fetchTarball {
    url = "https://codeload.github.com/soramanew/m3shapes/tar.gz/${revision}";
    sha256 = "sha256-kfHyzZaPHgqZML48OA+5JwBOsLdQJ2ci/aGPShvUB4Y=";
  };
in
pkgs.stdenv.mkDerivation {
  pname = "caelestia-kde-shell";
  version = lib.removePrefix "VERSION=v" (lib.trim (builtins.readFile ../.github/version.env));
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../shell ../scripts ../src/bin ../src/matugen ../src/schemes
      ../src/dots-extra ../assets/org.quickshell.desktop ../.github/version.env
    ];
  };

  patches = [
    ./patches/prefer-discrete-gpu.patch
    ./patches/skip-unused-widget-blur.patch
    ./patches/lazy-widget-effects.patch
    ./patches/widget-coverage.patch
    ./patches/widget-suspension.patch
    ./patches/shared-media-position.patch
    ./patches/restore-clipboard-images.patch
    ./patches/steam-image-paste.patch
    ./patches/app-environment.patch
  ];
  postPatch = ''
    # The desktop dotfiles submodule is outside this shell-only build.
    mkdir -p src/dots
    # Keep the helper ownership check on trusted absolute paths. The packaged
    # setup scripts target Arch and must not edit a declarative NixOS host.
    substituteInPlace shell/utils/PrivilegedHelpers.qml \
      --replace-fail '/usr/bin/stat' '${pkgs.coreutils}/bin/stat' \
      --replace-fail 'PATH=/usr/sbin:/usr/bin:/sbin:/bin; export PATH' \
        'if [[ -e /etc/NIXOS ]]; then exit 0; fi; PATH=/usr/sbin:/usr/bin:/sbin:/bin; export PATH'
    for file in shell/utils/PrivilegedHelpers.qml shell/services/{QuickShare,FaceAuth}Setup.qml \
                shell/modules/nexus/pages/AiSettingsPage.qml; do
      substituteInPlace "$file" --replace-fail '"/bin/bash"' '"${pkgs.bash}/bin/bash"'
    done
    substituteInPlace shell/modules/bar/popouts/kblayout/KbLayoutModel.qml \
      --replace-fail /usr/share/X11/xkb '${pkgs.xkeyboard_config}/share/X11/xkb'
  '';
  cmakeDir = "../shell";
  cmakeFlags = [
    "-DCAELESTIA_OFFLINE=ON"
    "-DCAELESTIA_M3SHAPES_SOURCE_DIR=${shapes}"
    "-DREQUIRE_CAVA=ON"
    "-DDISTRIBUTOR=Nix"
    "-DINSTALL_QMLDIR=${qt6.qtbase.qtQmlPrefix}"
    "-DINSTALL_BINDIR=libexec/caelestia"
    "-DINSTALL_LIBDIR=lib/caelestia"
  ];
  nativeBuildInputs = with pkgs; [
    cmake ninja pkg-config protobuf spirv-tools qt6.qtshadertools qt6.qttools qt6.wrapQtAppsHook
  ];
  buildInputs = (with pkgs; [
    protobuf openssl libqalculate pipewire aubio libcava lm_sensors icu
    libx11 libxcursor wayland libsysprof-capture pulseaudio
  ]) ++ (with qt6; [
    qtbase qtdeclarative qtwayland qt5compat qtmultimedia qtsvg qtimageformats
  ]) ++ (with kdePackages; [
    kwindowsystem kguiaddons networkmanager-qt pulseaudio-qt
    kglobalaccel kconfig krunner kpipewire
  ]);

  dontWrapQtApps = true;
  preFixup = ''
    config="$out/etc/xdg/quickshell/caelestia"
    mkdir -p "$out/bin"
    makeWrapper ${quickshell}/bin/quickshell "$out/bin/caelestia-nix" \
      --unset LD_LIBRARY_PATH --unset QML_IMPORT_PATH --unset QT_PLUGIN_PATH \
      --unset QT_QPA_PLATFORM_PLUGIN_PATH --unset QS_CONFIG_NAME \
      --unset NIXPKGS_QT6_QML_IMPORT_PATH \
      --set QML2_IMPORT_PATH "$out/${qt6.qtbase.qtQmlPrefix}:$config" \
      --set CAELESTIA_LIB_DIR "$out/lib/caelestia" \
      --set CAELESTIA_SHELL_CONFIG "$config/shell.qml" \
      --prefix PATH : "${quickshell}/bin:${pkgs.pciutils}/bin" \
      --prefix XDG_DATA_DIRS : "${pkgs.libdrm}/share" \
      --set QS_CONFIG_PATH "$config/shell.qml" \
      "''${qtWrapperArgs[@]}"
  '';
}
