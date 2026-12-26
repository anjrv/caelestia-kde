# The non-flake entry points use the same tarball as the flake.
let
  pin = (builtins.fromJSON (builtins.readFile ../flake.lock)).nodes.nixpkgs.locked;
in import (builtins.fetchTarball {
  inherit (pin) url;
  sha256 = pin.narHash;
}) { config = {}; overlays = []; }
