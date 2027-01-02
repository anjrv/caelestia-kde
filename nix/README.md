# Caelestia KDE with Nix

## Shared development and manual startup

On x86-64 NixOS or Arch, install Nix with flakes and nix-command, Git, and
optionally direnv with its shell hook. Use the same checkout and lock file on
both hosts. Review `.envrc` and `flake.nix` before allowing the environment.

```sh
direnv allow
./nix/try.sh                 # minimal, no Skwd downloads
./nix/try.sh default         # full build with host graphics discovery
./nix/try.sh radeon          # full build with pinned Mesa for AMD
```

Without direnv, use `nix develop --command ./nix/try.sh minimal`. The shell
provides the build and check commands. Nix builds the native plugins and
Quickshell against the same snapshot. Entering the directory never starts
services. Build results stay reachable through ignored `result-<variant>`
links. The checks use temporary homes, a private Weston compositor and,
for full builds, a private Skwd socket. They check QML loading and wallpaper
processing without testing your actual GPU, touch input or panel layout.

For a first V3 trial, run `./nix/try.sh minimal run` inside Plasma Wayland.
This repeats the checks and launches the packaged shell in the foreground.
Press Ctrl+C to exit. Keep Plasma running. Panels may overlap and the shell
can write user preferences. No startup units or Plasma plugins are installed.
The full variants include the wallpaper binaries but the foreground command
does not start a persistent wallpaper daemon. Avoid a second copy if you
already run Caelestia on the Desktop.

The packaged launcher supplies Material Symbols Rounded, Rubik, JetBrainsMono
Nerd Font and Noto Color Emoji through its own fontconfig file. System fonts
remain available. The Arch setup helpers for Face Auth, Ollama and Quick Share
are unavailable on NixOS. Configure those services on the host instead.

To read the latest startup messages after a manual launch, inspect
`$XDG_RUNTIME_DIR/quickshell/by-id/<instance>/log.log`.

## Application shortcuts

A command saved under `general.apps` in `shell.json` takes precedence, even
when it matches the old default. Remove the key or set it to `[]` to inherit
the environment of the running shell.

| Setting | Environment in priority order | Fallback |
| --- | --- | --- |
| `terminal` | `TERMINAL` | `konsole` |
| `browser` | `BROWSER` | `xdg-open` |
| `editor` | `VISUAL`, then `EDITOR` | `kate` |

Commands can include arguments. Use double quotes around arguments containing
spaces. The browser shortcut accepts colon-separated alternatives and skips
unavailable programs. It opens the browser without a URL. The file manager
shortcut uses `explorer` and opens the home folder for the desktop default.

Run `./nix/tests/test-app-environment.sh result-radeon` to test a built package
with temporary preferences.

Use the existing deployment workflow below only for a configured Arch host.
On a fresh Plasma installation skip the Arch installer and system tweaks.


## Managed deployment

This CLI targets an existing user installation with active
`caelestia-shell.service` and `skwd-walld.service`, standard Arch paths,
and a working Plasma session. Use your normal account. It requires Nix with
flakes and nix-command, Git, Python 3, Weston, jq, patchelf and kbuildsycoca6.
Keep the Arch installation, the Plasma wallpaper plugin and both original
units installed. Run the following from the fork.

```sh
./caelestia-deploy build --package radeon
./caelestia-deploy check
./caelestia-deploy switch
caelestia-deploy status
caelestia-deploy generations
```

Use `radeon` on this RX 7900 XTX desktop. It selects the pinned Mesa EGL
vendor for Quickshell and RADV for Skwd, including the renderer launched by
Plasma. The generic `default` package assumes working graphics driver discovery.
Subsequent builds inherit the active generation’s package unless overridden. The smoke tests need private
local sockets. Switch reruns them before touching the session.

The CLI keeps a separate Nix profile in `~/.local/state/caelestia-deploy`.
A systemd user worker stops both services and the update timer, selects
the generation, links the CLI helpers, KDE desktop entries and user unit
overrides, refreshes KDE's cache and starts both services. The wallpaper
and shell can briefly disappear. Existing unit overrides stay in place.
The managed update commands decline upstream installer updates. Use the
fork to build a new candidate instead. Global desktop shortcuts that call
/usr/bin directly still use those binaries.

The worker checks both PIDs, Caelestia IPC, Skwd RPC, video renderer presence
and restart counters for a stable interval within a roughly 30-second window.
Failed activation reselects the previous desktop. An ExecStopPost recovery
worker also checks for an interrupted transaction. This guard runs during
activation. It does not monitor subsequent logins or guarantee that rendered
frames look correct. Verify both displays, audio, clipboard, preview thumbnails,
recording and launching host apps after switching.

### Recovery from a TTY

Log in as the same user. The installed CLI works independently of the checkout
for rollback and restore. Use one recovery command at a time.

```sh
~/.local/bin/caelestia-deploy status
~/.local/bin/caelestia-deploy rollback
~/.local/bin/caelestia-deploy restore
journalctl --user -u caelestia-deploy -n 60
```

Rollback returns to the previous managed selection or the original desktop
on the first switch. Restore always returns to the original installation.
The Nix generations list includes trial outputs. A generation marked current
by Nix can be inactive after restore. Check the CLI status for the live selection.
Keep the profile and original backups. Manual changes to managed links
are detected before switching. Inspect any conflicting paths before proceeding.

The first switch from the original installation backs up replaced files
and snapshots `~/.config/caelestia` and `~/.config/skwd-wall-v2` under
`original-*/config-snapshot` in the deployment state directory. Restore
returns the integration files and timer state. User settings and history
remain writable across generations. Recover settings selectively from the
snapshot if a migration changed them. The installed recovery command remains.

## Build and check individual components

Use separate Nix output links for candidates and known-good builds. Keep them
until you retire those builds so garbage collection can preserve their dependencies.

```sh
nix-build ./nix --cores 6 -o result-candidate
./nix/check.sh result-candidate
./nix/check.sh result-candidate --wayland
```

The check inspects shared libraries, prints the resolved Protobuf and Qt paths,
and starts a small offscreen config with a temporary home. It never starts the
desktop config. The second check requires Weston and compiles the installed
entrypoint under a private headless Wayland compositor without instantiating it.
Running the launcher without a config override **does** start
the desktop. Avoid running two desktops in the same session.

## Desktop tools and wallpaper suite

For the full x86-64 Arch candidate, use this build in place of the shell-only
build above. The two model archives total about 950 MiB.

```sh
nix-build ./nix/desktop.nix -o result-desktop
./nix/check-desktop.sh result-desktop --daemon
./nix/check.sh result-desktop --wayland
```

The desktop check uses jq and patchelf. The optional `--daemon` flag tests
a private Skwd socket and scans a copy of the bundled wallpaper in a temporary
home. It leaves the session daemon alone.

Use `--arg withSkwd false` to omit Skwd and the models. The host remains
available on PATH. For just the utilities, build `./nix/tools.nix`.
The desktop launcher and helper wrappers put the selected tools on PATH.
Try `result-desktop/bin/caelestia-color wallpaper -p /path/to/image` for a
palette preview. The tools include Matugen, ImageMagick, FFmpeg, Tesseract
(English and orientation data), Swappy, cliphist, wl-clipboard, wl-clip-persist,
app2unit, brightnessctl, ddcutil and gpu-screen-recorder. Existing clipboard
watchers, global shortcuts and user services outside these wrappers keep their
existing commands. Device permissions and GPU drivers remain host concerns.

The packaged `cliphist` accepts up to 32,000,000 bytes per entry. Larger
entries are skipped. Restoring an image from history or pins uses the
packaged `wl-copy --png-fallback`. A JPEG stays first in the offer. If an
application requests PNG, ImageMagick encodes a temporary PNG before sending
it to avoid corrupt incremental Xwayland transfers. This does not affect
ordinary copies or require `wl-clip-persist`.

For Steam on Xwayland, focus the chat before opening clipboard history.
Selecting an image while Steam is the active or last focused app uses
`caelestia-copy-x11`. The X11 button next to the pin forces that path for
any app. Wait for the ready notification before pasting. The helper sends
a complete PNG to the X11 CLIPBOARD selection via xclip. It leaves the
original history entry or pin intact. A history watcher may also record
the new PNG. Text and direct Spectacle copies keep their usual behavior.

The workstation's `history-only.conf` user service override runs just the
two history readers. With persistence off, closing the source app can clear
the live selection. The optional packaged `wl-clip-persist` filters
Spectacle JPEG offers and fills missing text targets when enabled.

To test a build, run `nix/tests/clipboard/test.sh result-desktop/bin` with
KWin, Xwayland, a C compiler, Wayland development files and Xlib installed.
The test uses a private virtual display and synthetic data. If
`cliphist.service` uses the profile's bin directory on PATH, restart it after
switching or rolling back to pick up new watcher binaries.

Skwd uses hash-checked upstream binary archives. Update the suite and model
pins in `skwd-sources.nix` together and keep the host's `skwd-paper-plasma`
plugin compatible. The build redirects the drawing manifest to its matching
ONNX runtime. It sets the renderer override for the existing Caelestia
compatibility script and leaves the user's Skwd configuration intact.

For manual testing without the deployment CLI in a separate account with the Arch daemon unit installed, the generated
`result-desktop/drop-ins/skwd-walld.conf` can be linked as
`~/.config/systemd/user/skwd-walld.service.d/90-caelestia-nix.conf`.
Use an absolute link target, keep the Nix output rooted and reload the user
manager before restarting the service. The drop-in embeds the output path.
Replace it when promoting a new build and remove it to return to the host
daemon. Reload and restart after either change. The build never activates it.
Use the same candidate's launcher and picker. Test transitions, semantic
search and wallpaper colour updates with the host Plasma plugin before rollout.

## What the pin covers

Quick Share generates C++ from protobufs during the build and links to
libprotobuf. Its QML module is required at startup. The Services module also
uses private Qt GUI headers. Build the plugins, protoc, libprotobuf, Qt, KDE
libraries and Quickshell from one Nixpkgs snapshot. This lets pacman replace
the host copies without changing the candidate. The launcher clears inherited
library and QML paths and selects the installed config in the same store output.

Flake builds include edits to Git-tracked files in the selected directories.
Add new patch files to Git before building. Record the Git revision and build from a clean tree for releases.
To update Nixpkgs, change the release URL in `flake.nix`, run
`nix flake lock` and review the new URL and unpacked hash in `flake.lock`. M3Shapes follows
`scripts/m3shapes-revision` with a separate unpacked hash. For a deliberate
update, verify the new source and obtain its hash with
`nix store prefetch-file --unpack URL`. Change the corresponding URL or revision
and hash together. Test dependency updates separately from upstream merges.
Schedule regular reviews for security updates.

## Fork maintenance

Keep packaging and small downstream changes under `nix/`. A patch against
repository-relative paths such as `a/shell/...` can be saved in
`nix/patches/` and added to the ordered list in `shell.nix`, for example
`patches = [ ./patches/quickshare-fix.patch ];`. Nix applies these before
CMake runs. Unapplied hunks fail the build. Review offsets and fuzz after
upstream changes and drop patches once upstream incorporates the fix.
Use separate Git commits for changes you intend to send upstream.

Keep `origin` pointed at the fork and `upstream` at the original project.
Fetch upstream and merge `upstream/main` into a trial `integration` branch
based on the fork's current main. Test with unchanged pins before promoting.
Keep new pins, patch edits and upstream merges in separate commits.

To test profile management without switching live services, build two distinct
outputs and run the temporary-home test. It uses real Nix profile operations
and substitutes the service and KDE commands.

```sh
nix build .#radeon -o /tmp/cael-radeon
nix build .#default -o /tmp/cael-generic
python3 nix/test-deploy.py /tmp/cael-radeon /tmp/cael-generic
```
