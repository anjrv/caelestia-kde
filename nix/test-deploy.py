"""Exercise real Nix generations and filesystem changes, never live services."""
import os
from pathlib import Path
import runpy
import sys
import tempfile
from unittest.mock import Mock

root = Path(__file__).resolve().parent.parent
deploy = runpy.run_path(str(root / "caelestia-deploy"))["transaction"]
env = deploy.__globals__
first, second = (Path(arg).resolve(strict=True) for arg in sys.argv[1:])
assert first != second


def candidate(out):
    env["CANDIDATE"].unlink(missing_ok=True)
    env["CANDIDATE"].symlink_to(out)
    env["save"]("candidate.json", {"path": str(out)})


def isolated_run(cmd, *args, **kwargs):
    if cmd == "kbuildsycoca6":
        return 0
    assert cmd == "nix-env" and args[1] == profile
    return real_run(cmd, *args, **kwargs)


real_run = env["run"]
with tempfile.TemporaryDirectory() as folder:
    home = Path(folder)
    state = home / ".local/state/caelestia-deploy"
    state.mkdir(parents=True)
    profile = state / "profile"
    env.update(HOME=home, PROFILE=profile, STATE=state, CANDIDATE=state / "candidate",
               ctl=Mock(), probe=Mock(return_value=(1, 2)), run=isolated_run,
               healthy=Mock(), active=lambda unit: unit == env["TIMER"])
    cli = home / ".local/bin/caelestia"
    cli.parent.mkdir(parents=True)
    cli.write_text("original")
    picker = cli.parent / "skwd-wall-v2"
    picker.symlink_to("original-picker")
    candidate(first)
    env["healthy"].side_effect = [RuntimeError("bad start"), None]
    try:
        deploy("switch")
        raise AssertionError("Failure was ignored")
    except RuntimeError as exc:
        assert str(exc) == "bad start"
    assert cli.read_text() == "original" and not env["read"]("deployment")
    env["healthy"].side_effect = None
    deploy("switch")
    assert cli.resolve() == first / "bin/caelestia"
    candidate(second)
    deploy("switch")
    assert cli.resolve() == second / "bin/caelestia"
    deploy("rollback")
    assert profile.resolve() == first
    previous = env["read"]("deployment")
    env["save"]("pending", {"old": previous, "original": previous["original"]})
    env["select"](second)
    env["recover"]()
    assert profile.resolve() == first and not env["read"]("pending")
    deploy("restore")
    assert not cli.is_symlink() and cli.read_text() == "original"
    assert os.readlink(picker) == "original-picker"
    assert not os.path.lexists(home / ".local/bin/skwd-helm")
    env["ctl"].assert_any_call("start", env["TIMER"])
    print("Failed switch, promotion, rollback, interruption and restore passed")
