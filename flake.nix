{
  description = "Caelestia KDE desktop for x86_64 Linux";
  inputs.nixpkgs.url = "tarball+https://releases.nixos.org/nixpkgs/nixpkgs-27.05pre1144026.1e69be93f906/nixexprs.tar.zst";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; config = {}; overlays = []; };
      skwd = import ./nix/skwd.nix { inherit pkgs; };
    in {
      checks.${system}.gpu-priority = import ./nix/tests/gpu-priority.nix {
        inherit pkgs;
        inherit (self.packages.${system}) shell;
      };

      # Keep the development tools off the desktop PATH outside the checkout.
      devShells.${system}.default = pkgs.mkShellNoCC {
        packages = with pkgs; [
          bash coreutils findutils gnugrep gnused gawk git glibc.bin jq patchelf
          python3 shellcheck weston kdePackages.kservice
        ];
      };

      packages.${system} = {
        default = import ./nix/desktop.nix { inherit pkgs; };
        radeon = import ./nix/desktop.nix { inherit pkgs; radeon = true; };
        minimal = import ./nix/desktop.nix { inherit pkgs; withSkwd = false; };
        shell = import ./nix/shell.nix { inherit pkgs; };
        tools = import ./nix/tools.nix { inherit pkgs; };
        inherit (skwd) suite models;
      };
    };
}
