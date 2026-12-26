# Caelestia KDE fork

## Branches and upstream

- `origin` is `anjrv/caelestia-kde`. `upstream` is `caelestia-kde/caelestia`.
- Develop and test fork changes on `integration`. Keep `main` for tested releases.
  Check `git status -sb` and preserve existing work before changing branches.
- For upstream updates, fetch `upstream/main` and merge it into `integration`
  with the existing pins. Keep upstream merges, dependency updates and local
  patches in separate commits so regressions are easier to isolate.

## Downstream patches

Keep packaging in `nix/`. For shell changes specific to this fork, create
`nix/patches/` when needed and save one focused patch per fix. Generate diffs
from the repository root with paths such as `a/shell/...`. Add each patch in
application order to `patches` in `nix/shell.nix`.

```nix
patches = [ ./patches/example.patch ];
```

Leave the corresponding upstream source unchanged so the patch applies once.
Add new files to Git before a flake build. Check that the affected files are
included in the derivation's source file set. After upstream merges, review
patch offsets and fuzz, and retire fixes incorporated upstream.

## Runtime and pinning

Quickshell, Qt, Protobuf and Caelestia's native QML plugins must stay compatible.
Quick Share links to Protobuf and Services uses private Qt headers. Keep them
on the same Nixpkgs snapshot in `flake.nix` and `flake.lock`. Skwd archives and
models have separate hashes in `nix/skwd-sources.nix`. Standalone utilities
including Matugen are in `nix/tools.nix`. Arch manages Plasma, KWin and their
native plugins, including `skwd-paper-plasma`.

## Validation and deployment

This workstation uses the `radeon` package for its RX 7900 XTX. Check the
current generation and service health with `caelestia-deploy status`.
Run these checks from the checkout to validate a candidate without restarting the desktop.

```sh
nix flake check --no-build
./caelestia-deploy build --package radeon
./caelestia-deploy check
```

Run focused tests for the changed behavior too. The headless checks cannot
verify live rendering. When deploying, `./caelestia-deploy switch` reruns
checks and restarts the shell and Skwd. Verify IPC, both displays and video
wallpaper playback. Plasma launches the Vulkan renderer separately, so the
daemon can respond even when rendering fails.

Use `caelestia-deploy generations` to list builds. From a TTY, use
`~/.local/bin/caelestia-deploy rollback` to undo the last switch or
`~/.local/bin/caelestia-deploy restore` to return to the original Arch setup.
Preserve the original installation and backups. See the
[deployment guide](nix/README.md) for prerequisites, recovery and profile tests.
