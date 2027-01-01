{ withSkwd ? true, radeon ? false, pkgs ? import ./pkgs.nix }:
let
  # Preserve the host font selection while supplying the shell's icon and text fonts.
  fonts = pkgs.writeText "caelestia-fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
      <dir>${pkgs.material-symbols}/share/fonts</dir>
      <dir>${pkgs.rubik}/share/fonts</dir>
      <dir>${pkgs.nerd-fonts.jetbrains-mono}/share/fonts</dir>
      <dir>${pkgs.noto-fonts-color-emoji}/share/fonts</dir>
    </fontconfig>
  '';
  shell = import ./shell.nix { inherit pkgs; };
  tools = import ./tools.nix { inherit pkgs; };
  inherit (import ./skwd.nix { inherit pkgs radeon; }) suite models;
in
pkgs.runCommand "caelestia-desktop" {
  nativeBuildInputs = [ pkgs.makeWrapper ];
} ''
  mkdir -p "$out/bin"
  ln -s ${shell}/{etc,lib} "$out/"
  ln -s ${pkgs.quickshell}/bin/.quickshell-wrapped "$out/quickshell-elf"
  test -x "$out/quickshell-elf"
  sed "s|^Exec=.*|Exec=$(readlink -f "$out/quickshell-elf")|" \
    ${../assets/org.quickshell.desktop} > "$out/quickshell.desktop"
  echo 'Quickshell ${pkgs.quickshell.version}, Qt ${pkgs.qt6.qtbase.version}, Protobuf ${pkgs.protobuf.version}, Matugen ${pkgs.matugen.version}' > "$out/versions"
  ln -s ${tools}/bin/* "$out/bin/"
  ln -s ${pkgs.qt6.qttools}/bin/qdbus "$out/bin/qdbus6"
  ln -s ${fonts} "$out/fonts.conf"
  mkdir -p "$out/drop-ins"
  cat > "$out/drop-ins/caelestia-shell.conf" <<UNIT
[Service]
ExecStart=
ExecStart=$out/bin/caelestia-nix -n
Environment=QS_NO_RELOAD_POPUP=1 QS_DROP_EXPENSIVE_FONTS=1 QSG_RENDER_LOOP=threaded QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000
${pkgs.lib.optionalString radeon "Environment=__EGL_VENDOR_LIBRARY_FILENAMES=${pkgs.mesa}/share/glvnd/egl_vendor.d/50_mesa.json"}
UNIT
  cat > "$out/drop-ins/caelestia-update-checker.conf" <<UNIT
[Unit]
ConditionPathExists=!%h/.local/state/caelestia-deploy/profile/bin/caelestia-nix
UNIT
  args=(
    --prefix PATH : "$out/bin:${pkgs.lib.makeBinPath (with pkgs; [ quickshell bash coreutils findutils gnugrep gnused gawk jq python3 libxml2.bin ])}"
    --set CAELESTIA_BIN_DIR "$out/bin"
    --set CAELESTIA_DATA_DIR "${shell}/usr/share/caelestia"
    --set CAELESTIA_LIB_DIR "${shell}/lib/caelestia"
    --set CAELESTIA_SHELL_CONFIG "${shell}/etc/xdg/quickshell/caelestia/shell.qml"
  )

  ${pkgs.lib.optionalString withSkwd ''
    ln -s ${suite} "$out/skwd"
    ln -s ${models} "$out/models"
    args+=(
      --set SKWD_DRAWING_HOME "${models}/share/skwd-deck/models/drawing"
      --set SKWD_SEMANTIC_HOME "${models}/share/skwd-lens/models/semantic"
      --set SKWD_SEMANTIC_BIN "${suite}/bin/skwd-lens"
      --set SKWD_HELM_BIN "${suite}/bin/skwd-helm"
      --set SKWD_PAPER_REAL_BIN "${suite}/bin/skwd-paper-v2"
      --set SKWD_PAPER_STILL_BIN "${suite}/bin/skwd-wall-still"
      --set SKWD_PAPER_VK_BIN "${suite}/bin/skwd-wall-vk"
      --set-default XDG_DATA_DIRS "/usr/local/share:/usr/share"
      --prefix XDG_DATA_DIRS : "${suite}/share"
    )
    for exe in ${suite}/bin/*; do
      makeWrapper "$exe" "$out/bin/$(basename "$exe")" "''${args[@]}" \
        ${pkgs.lib.optionalString radeon "--set-default VK_DRIVER_FILES ${pkgs.mesa}/share/vulkan/icd.d/radeon_icd.x86_64.json"}
    done

    # Explicit opt-in. Keep the host unit's restart policy and session ordering.
    cat > "$out/drop-ins/skwd-walld.conf" <<UNIT
[Service]
ExecStart=
ExecStart=$out/bin/skwd-walld --wait-for-session
Environment=SKWD_WALLD=1
UNIT
  ''}

  makeWrapper ${shell}/bin/caelestia-nix "$out/bin/caelestia-nix" "''${args[@]}" \
    --set FONTCONFIG_FILE "$out/fonts.conf" \
    --set-default QS_NO_RELOAD_POPUP 1 --set-default QS_DROP_EXPENSIVE_FONTS 1 \
    --set-default QSG_RENDER_LOOP threaded --set-default QT_QUICK_FLICKABLE_WHEEL_DECELERATION 10000 \
    ${pkgs.lib.optionalString radeon "--set-default __EGL_VENDOR_LIBRARY_FILENAMES ${pkgs.mesa}/share/glvnd/egl_vendor.d/50_mesa.json"}
  for exe in ${shell}/libexec/caelestia/*; do
    name=$(basename "$exe")
    case "$name" in
      caelestia-update|caelestia-check-updates)
        ln -s ${pkgs.writeShellScript "managed-update" ''
          echo "This desktop is managed by caelestia-deploy." >&2
          exit 1
        ''} "$out/bin/$name"
        continue ;;
      caelestia-shell-ipc)
        exe=${pkgs.writeShellScript "managed-ipc" ''
          case "$1" in
            start|daemon) exec systemctl --user start caelestia-shell.service ;;
            restart) exec systemctl --user restart caelestia-shell.service ;;
            quit|kill|stop) exec systemctl --user stop caelestia-shell.service ;;
            status|running) exec systemctl --user is-active caelestia-shell.service ;;
            *) exec ${shell}/libexec/caelestia/caelestia-shell-ipc "$@" ;;
          esac
        ''} ;;
    esac
    makeWrapper "$exe" "$out/bin/$name" "''${args[@]}"
  done
''
