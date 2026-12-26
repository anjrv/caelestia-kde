# Upstream x86_64 release archives and published SHA-256 digests.
{ pkgs }:
let
  release = "1.0.0-beta.29";
  archive = name: version: sha256: pkgs.fetchurl {
    url = "https://github.com/liixini/skwd-wall/releases/download/v${release}/skwd-${name}-${version}-x86_64.pkg.tar.zst";
    inherit sha256;
  };
  suite = name: archive name "1.0.0_beta.29-1";
in {
  wall = suite "wall-v2" "538d20274401cf7847b639f35509dce859bd208f04bf78da5dc7eb05acf573a5";
  deck = suite "deck" "373f44404b2f2187b82d68ecd531ba527fa1d07dc9bdf588718c2e8c164a8180";
  paper = suite "paper" "cb867f8a8f812ad27a7fb9f6b563cd1f71640c075e93c2f3e072eb1c00cd5584";
  lens = suite "lens" "0a7022f596d5029d353c36f82d04bc8b839e5f383598b5398eed3155ce598555";
  semantic = archive "lens-model" "1.0.0-2" "87c206b720b7a809470008a07e109f408b38c0a18ce2481559459a3614bb8af0";
  drawing = archive "drawing-model" "1.0.0-1" "b7bdb06b262927d69dd22cfaee407150350e98458554a0e87af9d3d6679d1a78";
}
