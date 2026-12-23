#!/usr/bin/env python3
# SPDX-License-Identifier: MPL-2.0
"""Development bootstrap for DealTales. Standard library only.

Reads dependencies.toml and installs, verifies or reports the pinned tools.
The justfile calls this script. Run `python3 tools/dev.py --help` for the
subcommands. Python is a development dependency only.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import re
import shutil
import signal
import struct
import subprocess
import sys
import tempfile
import threading
import time
import tomllib
import urllib.request
import xml.etree.ElementTree as ElementTree
import zipfile
import zlib
from collections import Counter
from concurrent.futures import ThreadPoolExecutor, as_completed
from functools import partial
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "dependencies.toml"
CACHE = ROOT / ".cache" / "deps"
VENV = ROOT / ".venv"
PIN_MARKER = ".dealtales-pin"
DEFAULT_ENGINE = "godot-4.7.2"


class DevError(Exception):
    """A failure with a message the developer can act on."""


_live_groups: dict[int, bool] = {}
_stopping = 0
_launching_on_main = False


def kill_group(pid: int, sig: int = signal.SIGKILL) -> bool:
    try:
        os.killpg(pid, sig)
        return True
    except ProcessLookupError:
        return False


def stop_children(sig: int, _frame) -> None:
    global _stopping
    if _stopping:
        return
    _stopping = sig
    # Only verify stages need a grace period to relay cancellation. Waiting
    # at both levels could kill a coordinator before it kills its engines.
    groups = _live_groups.copy()
    for pid, coordinator in groups.items():
        kill_group(pid, signal.SIGTERM if coordinator else signal.SIGKILL)
    if any(groups.values()):
        time.sleep(0.25)
        for pid in _live_groups.copy():
            kill_group(pid)
    if not _launching_on_main:
        raise SystemExit(128 + sig)


def install_handlers() -> None:
    for sig in (signal.SIGINT, signal.SIGTERM):
        signal.signal(sig, stop_children)


def run_group(
    command: list[str],
    *,
    timeout: float = 600,
    reject_orphans: bool = False,
    coordinator: bool = False,
    **kwargs,
) -> subprocess.CompletedProcess:
    """Own the entire session, even when the wrapper exits before its children."""
    global _launching_on_main
    if _stopping:
        raise SystemExit(128 + _stopping)
    on_main = threading.current_thread() is threading.main_thread()
    process = None
    try:
        if on_main:
            _launching_on_main = True
        process = subprocess.Popen(command, start_new_session=True, **kwargs)
        _live_groups[process.pid] = coordinator
        if on_main:
            _launching_on_main = False
        if _stopping:
            raise SystemExit(128 + _stopping)
        try:
            stdout, stderr = process.communicate(timeout=timeout)
        except subprocess.TimeoutExpired as error:
            # Like cancellation, give nested coordinators time to stop their groups.
            if coordinator:
                kill_group(process.pid, signal.SIGTERM)
                time.sleep(0.25)
            kill_group(process.pid)
            error.output, error.stderr = process.communicate()
            raise
    finally:
        if on_main:
            _launching_on_main = False
        if process is not None:
            leftovers = kill_group(process.pid)
            process.wait()
            _live_groups.pop(process.pid, None)
    if leftovers and reject_orphans:
        raise DevError("engine left orphan processes")
    return subprocess.CompletedProcess(command, process.returncode, stdout, stderr)


def manifest() -> dict:
    with MANIFEST.open("rb") as handle:
        return tomllib.load(handle)


def run(args: list[str], cwd: Path | None = None) -> str:
    result = run_group(args, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    if result.returncode != 0:
        raise DevError(
            f"command failed ({result.returncode}): {' '.join(args)}\n{result.stdout}{result.stderr}"
        )
    return result.stdout.strip()


def engine_path() -> str:
    """Resolve the engine from $GODOT, else the pinned name on PATH."""
    requested = os.environ.get("GODOT") or DEFAULT_ENGINE
    resolved = shutil.which(requested)
    if resolved is None:
        raise DevError(
            f"Godot not found: '{requested}'. Install the build pinned in dependencies.toml "
            f"as '{DEFAULT_ENGINE}' on PATH, or set GODOT to its path. "
            "`python3 tools/dev.py fetch-godot DIR` downloads and verifies it."
        )
    return resolved


def engine_version(path: str) -> str:
    return run([path, "--version"]).splitlines()[-1].strip()


def check_engine() -> tuple[str, str]:
    pin = manifest()["godot"]["build"]
    path = engine_path()
    version = engine_version(path)
    if version != pin:
        raise DevError(
            f"Godot version mismatch: {path} reports '{version}', the manifest pins '{pin}'."
        )
    return path, version


def file_digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_marker(target: Path, commit: str, generated: list[str]) -> None:
    """Record the commit and a hash of every installed file.

    Files the engine or the plug-in rewrites are left out: the ones the
    manifest lists as generated, and import settings.
    """
    skipped = {PIN_MARKER, *generated}
    files: dict[str, str] = {}
    for path in sorted(target.rglob("*")):
        relative = path.relative_to(target).as_posix()
        if path.is_file() and relative not in skipped and not relative.endswith(".import"):
            files[relative] = file_digest(path)
    record = {"commit": commit, "files": files}
    (target / PIN_MARKER).write_text(json.dumps(record, indent=1) + "\n", encoding="utf-8")


def addon_problem(target: Path, commit: str) -> str:
    """Why the installed add-on is not the pinned one, or an empty string."""
    marker = target / PIN_MARKER
    if not marker.is_file():
        return f"not installed at {commit}"
    try:
        record = json.loads(marker.read_text(encoding="utf-8"))
        found: str = record["commit"]
        files: dict[str, str] = record["files"]
    except (ValueError, KeyError, TypeError):
        return f"no file record for {commit}"
    if found != commit:
        return f"installed at {found}, the manifest pins {commit}"
    changed = [
        name
        for name, digest in files.items()
        if not (target / name).is_file() or file_digest(target / name) != digest
    ]
    if changed:
        more = f" and {len(changed) - 3} more" if len(changed) > 3 else ""
        return f"changed since install: {', '.join(changed[:3])}{more}"
    return ""


def install_addon(key: str, spec: dict) -> str:
    commit: str = spec["commit"]
    target = ROOT / spec["target"]
    problem = addon_problem(target, commit)
    if not problem:
        return "already installed"
    restored = target.exists()

    repo = CACHE / key
    if not (repo / ".git").is_dir():
        repo.mkdir(parents=True, exist_ok=True)
        run(["git", "init", "--quiet", "."], cwd=repo)
        run(["git", "remote", "add", "origin", spec["repository"] + ".git"], cwd=repo)
    try:
        run(["git", "cat-file", "-e", commit + "^{commit}"], cwd=repo)
    except DevError:
        run(["git", "fetch", "--quiet", "--depth", "1", "origin", commit], cwd=repo)
    run(["git", "-c", "advice.detachedHead=false", "checkout", "--quiet", "--force", commit], cwd=repo)
    run(["git", "clean", "-fdxq"], cwd=repo)

    head = run(["git", "rev-parse", "HEAD"], cwd=repo)
    if head != commit:
        raise DevError(f"{key}: fetched {head}, the manifest pins {commit}.")
    tree = run(["git", "rev-parse", f"{commit}:{spec['source']}"], cwd=repo)
    if tree != spec["tree"]:
        raise DevError(f"{key}: tree {tree} does not match the manifest's {spec['tree']}.")

    # The engine gives each script a .uid file the upstream tree may not
    # ship. A restore keeps them, so identifiers the import cache already
    # knows stay the same.
    uids: dict[str, bytes] = {}
    if target.exists():
        for path in target.rglob("*.uid"):
            uids[path.relative_to(target).as_posix()] = path.read_bytes()
        shutil.rmtree(target)
    excluded = set(spec.get("exclude", []))

    def ignore(directory: str, names: list[str]) -> set[str]:
        if Path(directory) == repo / spec["source"]:
            return excluded & set(names)
        return set()

    shutil.copytree(repo / spec["source"], target, ignore=ignore)
    if not (ROOT / spec["license_file"]).is_file():
        raise DevError(f"{key}: license file {spec['license_file']} is missing after install.")
    write_marker(target, commit, spec.get("generated", []))
    for name, content in uids.items():
        kept = target / name
        if not kept.exists() and kept.with_suffix("").is_file():
            kept.write_bytes(content)
    return f"restored ({problem})" if restored else "installed"


def venv_python() -> Path:
    return VENV / "bin" / "python"


def gdtoolkit_version() -> str:
    python = venv_python()
    if not python.is_file():
        return ""
    code = "import importlib.metadata as m; print(m.version('gdtoolkit'))"
    result = run_group([str(python), "-c", code], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    return result.stdout.strip() if result.returncode == 0 else ""


def install_python_tools(spec: dict) -> str:
    wanted: str = spec["gdtoolkit"]["version"]
    if gdtoolkit_version() == wanted:
        return "already installed"
    minimum = tuple(int(part) for part in spec["minimum"].split("."))
    if sys.version_info[:2] < minimum:
        raise DevError(f"Python {spec['minimum']} or newer is required, found {sys.version.split()[0]}.")
    run([sys.executable, "-m", "venv", "--clear", str(VENV)])
    run(
        [
            str(venv_python()),
            "-m",
            "pip",
            "install",
            "--quiet",
            "--disable-pip-version-check",
            "--require-hashes",
            "-r",
            str(ROOT / spec["requirements"]),
        ]
    )
    found = gdtoolkit_version()
    if found != wanted:
        raise DevError(f"gdtoolkit {wanted} expected in .venv, found '{found}'.")
    return "installed"


# The editor leaks objects when a headless import or export exits with the
# pinned plug-ins enabled. These exact lines appear on a clean import of the
# unmodified add-ons on Godot 4.7.2 and say nothing about project code. They
# are removed from editor runs of the real project only. Runs of project
# scripts, the plug-in-free isolation project, rendered scenes and exported
# builds are never filtered, so a leak there is a failure.
EDITOR_EXIT_NOISE = (
    re.compile(
        r"WARNING: \d+ ObjectDB instances were leaked at exit "
        r"\(run with `--verbose` for details\)\."
    ),
    re.compile(r"ERROR: \d+ resources still in use at exit \(run with --verbose for details\)\."),
    re.compile(r"ERROR: Pages in use exist at exit in PagedAllocator: \w+"),
    re.compile(r"ERROR: \d+ RID allocations of type '\w+' were leaked at exit\."),
)
# The engine source location printed under each of those lines.
EDITOR_EXIT_LOCATION = re.compile(
    r"\s+at: (cleanup \(core/object/object\.cpp|clear \(core/io/resource\.cpp"
    r"|~PagedAllocator \(\./core/templates/paged_allocator\.h):\d+\)"
)
EDITOR_ARGUMENTS = ("--import", "--export-release", "--export-debug", "--export-pack")
DIAGNOSTIC = re.compile(r"ERROR|WARNING|FAILED|Parse Error|Compile Error")
ANSI = re.compile(r"\x1b\[[0-9;]*m")


def strip_editor_exit_noise(lines: list[str]) -> list[str]:
    """Drop the known editor exit lines, each with its one location line."""
    kept: list[str] = []
    after_noise = False
    for line in lines:
        if any(pattern.fullmatch(line) for pattern in EDITOR_EXIT_NOISE):
            after_noise = True
            continue
        if after_noise and EDITOR_EXIT_LOCATION.fullmatch(line):
            after_noise = False
            continue
        after_noise = False
        kept.append(line)
    return kept


def diagnostics(lines: list[str]) -> list[str]:
    return [line for line in lines if DIAGNOSTIC.search(line)]


def is_editor_run(arguments: list[str]) -> bool:
    """True when the engine runs as the editor: an import or an export."""
    return any(argument in EDITOR_ARGUMENTS for argument in arguments)


def run_engine(
    engine: str,
    arguments: list[str],
    label: str,
    quiet: bool = False,
    project: Path = ROOT,
) -> str:
    """Run Godot headless on the project. Fail on a nonzero exit or any diagnostic.

    A script error can leave the engine waiting forever, so every run has a
    time limit and a timeout is a failure.
    """
    command = [engine, "--headless", "--path", str(project), *arguments]
    try:
        result = run_group(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=300)
    except subprocess.TimeoutExpired as error:
        raise DevError(f"{label} timed out: {' '.join(command)}") from error
    raw = (result.stdout + result.stderr).splitlines()
    lines = [ANSI.sub("", line) for line in raw]
    if project == ROOT and is_editor_run(arguments):
        lines = strip_editor_exit_noise(lines)
    problems = diagnostics(lines)
    if not quiet or problems or result.returncode != 0:
        for line in lines:
            if line.strip() and not line.startswith("["):
                print(line)
    if result.returncode != 0 or problems:
        raise DevError(f"{label} failed with exit code {result.returncode}: {' '.join(command)}")
    return "\n".join(lines)


def import_project(engine: str) -> None:
    run_engine(engine, ["--import"], "project import", quiet=True)


def cmd_check(args: argparse.Namespace) -> None:
    engine, _version = check_engine()
    if not args.skip_import:
        import_project(engine)
    run_engine(engine, ["--script", "res://tools/check.gd"], "native project validation")


def cmd_setup(_args: argparse.Namespace) -> None:
    data = manifest()
    engine, version = check_engine()
    print(f"godot       {version}  {engine}")
    for key, spec in data["addons"].items():
        print(f"{key:<11} {spec['version']} @ {spec['commit'][:7]}  {install_addon(key, spec)}")
    print(f"gdtoolkit   {data['python']['gdtoolkit']['version']}  {install_python_tools(data['python'])}")
    import_project(engine)
    print("import      ok")


def cmd_doctor(_args: argparse.Namespace) -> None:
    data = manifest()
    failures: list[str] = []

    try:
        engine, version = check_engine()
        print(f"godot            {version}  {engine}")
    except DevError as error:
        failures.append(str(error))

    for key, spec in data["addons"].items():
        problem = addon_problem(ROOT / spec["target"], spec["commit"])
        state = "ok" if not problem else "MISSING OR CHANGED"
        print(f"{key:<16} {spec['version']} @ {spec['commit'][:7]}  {spec['target']}  {state}")
        if problem:
            failures.append(f"{key}: {problem}. Run `just setup` to restore it.")

    wanted = data["python"]["gdtoolkit"]["version"]
    found = gdtoolkit_version()
    print(f"gdtoolkit        {found or 'missing'}  {VENV.relative_to(ROOT)}")
    if found != wanted:
        failures.append(f"gdtoolkit {wanted} is not installed in .venv. Run `just setup`.")

    just = shutil.which("just")
    print(f"just             {run([just, '--version']) if just else 'missing'}")
    print(f"python           {sys.version.split()[0]}  {sys.executable}")

    templates = templates_directory()
    has_templates = (templates / "linux_release.x86_64").is_file()
    print(
        f"export templates {'present' if has_templates else 'absent'}  {templates}"
        "  (needed for `just export-linux` only)"
    )
    display = os.environ.get("WAYLAND_DISPLAY") or os.environ.get("DISPLAY")
    print(f"display          {display or 'none'}  (needed for `just play` and `just play-host` only)")
    xvfb = shutil.which("xvfb-run")
    print(f"xvfb-run         {xvfb or 'missing'}  (needed for `just screenshot` and `just export-play` only)")

    if failures:
        raise DevError("\n".join(failures))
    print("doctor: ok")


def isolated_project_settings() -> str:
    """The real project settings without the plug-in autoloads and plug-ins.

    The warning rules stay, so the add-on is held to the same checks. The
    main scene goes too: it is an example, and examples are not copied.
    """
    kept: list[str] = []
    skipping = False
    for line in (ROOT / "project.godot").read_text(encoding="utf-8").splitlines():
        if line.startswith("["):
            skipping = line.strip() in ("[autoload]", "[editor_plugins]", "[internationalization]")
        if not skipping and not line.startswith("run/main_scene="):
            kept.append(line)
    return "\n".join(kept) + "\n"


TYPING_LOADER = """extends SceneTree


func _initialize() -> void:
\tvar failed: int = 0
\tfor path: String in OS.get_cmdline_user_args():
\t\tvar script: GDScript = ResourceLoader.load(path) as GDScript
\t\tif script == null or not script.can_instantiate():
\t\t\tfailed += 1
\t\t\tprint("typing probe: rejected %s" % path)
\t\telse:
\t\t\tprint("typing probe: loaded %s" % path)
\tquit(1 if failed > 0 else 0)
"""
UNTYPED_SOURCE = "extends RefCounted\n\n\nfunc twice(value):\n\treturn value * 2\n"
TYPED_SOURCE = "extends RefCounted\n\n\nfunc twice(value: int) -> int:\n\treturn value * 2\n"
OWNED_PROBE = "res://addons/dealtales/typing_probe.gd"
THIRD_PARTY_PROBE = "res://addons/third_party/typing_probe.gd"
UNTYPED_MESSAGE = "has no static type"


def typing_probe_problems(
    third_party: tuple[int, list[str]],
    untyped: tuple[int, list[str]],
    typed: tuple[int, list[str]],
) -> list[str]:
    """Judge the three probe runs. Each is an exit code and its output lines.

    The untyped script under a third-party add-on must load with nothing
    reported. The same text under addons/dealtales must be rejected for its
    missing type and nothing else. Typed, it must load.
    """
    problems: list[str] = []
    code, lines = third_party
    if code != 0 or diagnostics(lines) or f"typing probe: loaded {THIRD_PARTY_PROBE}" not in lines:
        problems.append("an untyped third-party add-on script was not left alone")
    code, lines = untyped
    if code == 0 or f"typing probe: rejected {OWNED_PROBE}" not in lines:
        problems.append("an untyped declaration under addons/dealtales was accepted")
    elif not any(UNTYPED_MESSAGE in line and "Warning treated as error" in line for line in lines):
        problems.append("the untyped declaration failed for some other reason")
    code, lines = typed
    if code != 0 or diagnostics(lines) or f"typing probe: loaded {OWNED_PROBE}" not in lines:
        problems.append("the typed declaration under addons/dealtales was rejected")
    return problems


def engine_output(engine: str, project: Path, arguments: list[str]) -> tuple[int, list[str]]:
    """Run Godot headless and return its exit code and clean output lines."""
    command = [engine, "--headless", "--path", str(project), *arguments]
    try:
        result = run_group(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=120)
    except subprocess.TimeoutExpired as error:
        raise DevError(f"typing probe timed out: {' '.join(command)}") from error
    raw = (result.stdout + result.stderr).splitlines()
    return result.returncode, [ANSI.sub("", line).strip() for line in raw]


def cmd_check_typing(_args: argparse.Namespace) -> None:
    """V02: the project's warning rules reject an untyped project declaration.

    Runs in a scratch project that carries the real warning settings. No
    file of the checkout is written.
    """
    engine, _version = check_engine()
    with tempfile.TemporaryDirectory(prefix="dealtales-typing-") as scratch:
        project = Path(scratch)
        (project / "project.godot").write_text(isolated_project_settings(), encoding="utf-8")
        (project / "loader.gd").write_text(TYPING_LOADER, encoding="utf-8")
        owned = project / "addons" / "dealtales" / "typing_probe.gd"
        third_party = project / "addons" / "third_party" / "typing_probe.gd"
        owned.parent.mkdir(parents=True)
        third_party.parent.mkdir(parents=True)
        third_party.write_text(UNTYPED_SOURCE, encoding="utf-8")
        loader = ["--script", "res://loader.gd", "--"]
        first = engine_output(engine, project, [*loader, THIRD_PARTY_PROBE])
        owned.write_text(UNTYPED_SOURCE, encoding="utf-8")
        second = engine_output(engine, project, [*loader, OWNED_PROBE])
        owned.write_text(TYPED_SOURCE, encoding="utf-8")
        third = engine_output(engine, project, [*loader, OWNED_PROBE])
    problems = typing_probe_problems(first, second, third)
    if problems:
        for label, (code, lines) in (("third party", first), ("untyped", second), ("typed", third)):
            print(f"-- {label}: exit {code}")
            for line in lines:
                if line:
                    print(f"   {line}")
        raise DevError("typing probe failed: " + "; ".join(problems))
    print(
        "check-typing: an untyped declaration under addons/dealtales is rejected, "
        "typed it loads, and a third-party add-on is left alone"
    )


def cmd_isolation(_args: argparse.Namespace) -> None:
    """Play the lesson in a project that holds only addons/dealtales."""
    engine, _version = check_engine()
    with tempfile.TemporaryDirectory(prefix="dealtales-isolation-") as scratch:
        project = Path(scratch)
        (project / "project.godot").write_text(isolated_project_settings(), encoding="utf-8")
        shutil.copytree(
            ROOT / "addons" / "dealtales",
            project / "addons" / "dealtales",
            ignore=shutil.ignore_patterns("*.uid", "*.import"),
        )
        shutil.copy(ROOT / "tools" / "isolation_smoke.gd", project / "isolation_smoke.gd")
        present = sorted(path.name for path in (project / "addons").iterdir())
        if present != ["dealtales"]:
            raise DevError(f"isolation project is not isolated: {present}")
        run_engine(engine, ["--import"], "isolation import", quiet=True, project=project)
        run_engine(
            engine,
            ["--script", "res://isolation_smoke.gd"],
            "add-on isolation smoke",
            project=project,
        )


def cmd_fetch_godot(args: argparse.Namespace) -> None:
    spec = manifest()["godot"]
    directory = Path(args.directory).resolve()
    directory.mkdir(parents=True, exist_ok=True)
    archive = directory / spec["archive"]
    if not archive.is_file():
        print(f"downloading {spec['url']}")
        with urllib.request.urlopen(spec["url"]) as response, archive.open("wb") as handle:
            shutil.copyfileobj(response, handle)
    digest = hashlib.sha512(archive.read_bytes()).hexdigest()
    if digest != spec["sha512"]:
        archive.unlink()
        raise DevError(f"SHA-512 mismatch for {spec['archive']}: got {digest}.")
    with zipfile.ZipFile(archive) as bundle:
        bundle.extract(spec["binary"], directory)
    binary = directory / spec["binary"]
    binary.chmod(0o755)
    link = directory / DEFAULT_ENGINE
    if link.is_symlink() or link.exists():
        link.unlink()
    link.symlink_to(spec["binary"])
    print(f"verified {binary}")
    print(f"linked   {link}")


# --- Rendered runs, screenshots and the Linux export -----------------------

DRIVE_FOLDER = ROOT / "tools" / "drive"
# The driver scripts an exported build loads as loose files beside its pack.
DRIVE_SCRIPTS = (
    "driver.gd",
    "drive_kit.gd",
    "hand_driver.gd",
    "menu_driver.gd",
    "shown_faces.gd",
    "concealed_scan.gd",
    "teach_driver.gd",
)
# One rendered run per entry: scene, the learner's first club, input method.
# The method does not follow from the club. A lesson run plays its first
# club, restarts and plays the other club by the same method, so the two
# lesson runs play each club by pointer and by keyboard.
# Longest first by approximate wall time in serial llvmpipe runs.
DRIVES = [
    ("play", "concealed", "keyboard"),
    ("story", "resume", "keyboard"),
    ("play", "open", "pointer"),
    ("story", "concealed", "keyboard"),
    ("teach", "concealed", "keyboard"),
    ("teach", "open", "pointer"),
    ("lesson", "king", "pointer"),
    ("lesson", "five", "keyboard"),
    ("host", "king", "pointer"),
    ("menu", "tour", "pointer"),
    ("play", "match", "pointer"),
    ("play", "moon", "keyboard"),
]
# Every full-hand route prints one of these. The open and the concealed run
# play the same seed and must print the same plays, totals and cues.
HAND_ROUTES = ("open", "concealed", "moon", "match")
# The runs of v0.3 print the same kind of line: the talking table with the
# other hands open and concealed, and the host story that stores a hand and
# resumes the match. Each must agree with the headless runner, which is
# H01 with the commentary on. The open and the concealed table are not
# compared with each other: the standout judge sees less of a concealed
# table, so its cue may differ by design.
TEACH_ROUTES = ("teach-open", "teach-concealed", "story-resume", "story-concealed")
HAND_OUTCOME = re.compile(r"drive: hand outcome route=(\S+) (.+) runner=(\S+)")
DRIVE_CARDS = ("5C", "KC")
DRIVE_METHODS = ("pointer", "keyboard")
OUTCOME = re.compile(r"drive: outcome card=(\S+) input=(\S+) (.+)")
# Mesa's software renderer cannot change V-Sync. That line is the only
# rendered-run diagnostic that is not a failure.
RENDER_NOISE = re.compile(r"Could not set V-Sync mode")
EXPORT_FORBIDDEN = ("tests/", "tools/", "reports/", "build/", "docs/", "addons/gdUnit4/")
EXPORT_FORBIDDEN_WORDS = (
    "gdunit",
    "drive.gd",
    "driver.gd",
    "drive_kit.gd",
    "isolation_smoke",
    "check.gd",
)
EXPORT_REQUIRED = (
    "examples/menu/menu.tscn",
    "examples/play/play.tscn",
    "examples/play/hand_lines.dialogue.import",
    "examples/shared/cards/card_face_mini.tscn",
    "examples/lesson/lesson.tscn",
    "examples/host/host.tscn",
    "addons/dealtales/lesson/lesson_session.gd",
    "addons/dealtales/hearts/hearts_last_club.tres",
    "addons/simple_cards/editor/layout_cache.json",
    "addons/simple_cards/LICENSE",
    "addons/dialogue_manager/LICENSE",
    "examples/fonts/atkinson-hyperlegible-next/OFL.txt",
    "examples/fonts/source-serif-4/LICENSE.md",
    "LICENSE",
)


def run_on_display(
    command: list[str], label: str, timeout: int, *, log: Path | None = None, display: int = 99
) -> tuple[int, list[str]]:
    """Run a program on a private virtual display. Return its exit code and output.

    Xvfb gives the run its own X server, so nothing opens on the desktop of
    whoever is using the machine. The whole process group is stopped on a
    timeout, so no engine or Xvfb is left behind.
    """
    if shutil.which("xvfb-run") is None:
        raise DevError("xvfb-run is not installed. Rendered runs need Xvfb.")
    with tempfile.TemporaryDirectory(prefix="dealtales-display-") as home:
        environment = isolated_env(Path(home))
        environment["MESA_SHADER_CACHE_DIR"] = home
        if log is not None:
            environment["LP_NUM_THREADS"] = "1"
        return capture_display(command, label, timeout, environment, log, display)


def capture_display(
    command: list[str],
    label: str,
    timeout: int,
    environment: dict[str, str],
    log: Path | None,
    display: int,
) -> tuple[int, list[str]]:
    environment.pop("WAYLAND_DISPLAY", None)
    wrapped = ["xvfb-run", "-n", str(display), "-a", "-s", f"-screen 0 {DISPLAY_SIZE}x24", *command]
    try:
        result = run_group(
            wrapped,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            errors="replace",
            env=environment,
            timeout=timeout,
        )
        output = result.stdout
    except subprocess.TimeoutExpired as error:
        output = error.output or ""
        if log is not None:
            log.write_text(output, encoding="utf-8")
        else:
            for line in output.splitlines()[:60]:
                print(f"  {ANSI.sub('', line)}")
        raise DevError(f"{label} timed out: {' '.join(command)}") from error
    if log is not None:
        log.write_text(output, encoding="utf-8")
    lines = [ANSI.sub("", line) for line in output.splitlines()]
    return result.returncode, [line for line in lines if not RENDER_NOISE.search(line)]


# The virtual display every rendered run gets, and the one record of it a
# scripted run must print: resolution, renderer and adapter.
DISPLAY_SIZE = "1280x720"
DRIVE_DISPLAY = re.compile(r"drive: display (\d+x\d+) renderer=(\S+) adapter=(\S.*)")


def display_record(lines: list[str]) -> str:
    """The one display record of a scripted run, or an error.

    Every scripted run reports the resolution, the renderer and the adapter
    the engine really used. A run that reports none, more than one or
    another resolution did not run on the display the checkpoints assume.
    """
    records = [line.strip() for line in lines if DRIVE_DISPLAY.fullmatch(line.strip())]
    if len(records) != 1:
        raise DevError(f"expected one display record from the run, found {len(records)}.")
    found = DRIVE_DISPLAY.fullmatch(records[0])
    if found is None or found.group(1) != DISPLAY_SIZE:
        raise DevError(f"the run was not drawn at {DISPLAY_SIZE}: {records[0]}")
    return records[0]


def run_rendered(command: list[str], log: Path, display: int, exported: bool) -> list[str]:
    returncode, lines = run_on_display(command, log.stem, 300, log=log, display=display)
    # No exit-leak filter here: a leak in a rendered or exported run is real.
    if returncode or diagnostics(lines) or "DRIVE OK" not in lines:
        raise DevError(f"failed with exit code {returncode}: {' '.join(command)}")
    display_record(lines)
    if exported and not any("template=true" in line for line in lines):
        raise DevError("the run did not report an export template build.")
    return lines


def run_drives(
    command: list[str], shots: Path, jobs: int, *, only: str = "", exported: bool = False
) -> None:
    logs = shots / "logs"
    logs.mkdir()
    combined = []
    failures = []
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        pending = {}
        for index, drive in enumerate(chosen_drives(only)):
            log = logs / ("-".join(drive) + ".log")
            args = command + drive_arguments(*drive, shots)
            # Older xvfb-run versions race when -a starts at the same number.
            future = pool.submit(run_rendered, args, log, 100 + 10 * index, exported)
            pending[future] = (" ".join(drive), log)
        for future in as_completed(pending):
            label, log = pending[future]
            print(f"## {label} ({log})")
            combined.append(f"## {label}")
            try:
                lines = future.result()
            except (DevError, OSError, subprocess.SubprocessError) as error:
                failures.append(f"{label}: {error}")
                lines = []
                try:
                    if log.exists():
                        lines = log.read_text(encoding="utf-8").splitlines()
                        print(*lines, sep="\n")
                    else:
                        log.write_text(f"{error}\n", encoding="utf-8")
                except OSError as log_error:
                    failures.append(f"{log}: {log_error}")
                print(f"{label}: {error}", flush=True)
            else:
                for line in lines:
                    if line.startswith(("drive:", "DRIVE")):
                        print(f"  {line}", flush=True)
            combined.extend(lines)
    if exported:
        (shots.parent / "export-play.log").write_text("\n".join(combined) + "\n", encoding="utf-8")
    if only:
        print(f"screenshot: only {only}, so the outcomes are not compared")
    else:
        try:
            report_outcomes(combined)
        except DevError as error:
            failures.append(str(error))
    if failures:
        raise DevError("\n".join(failures))


def drive_arguments(scene: str, route: str, method: str, shots: Path) -> list[str]:
    return ["--", f"--scene={scene}", f"--route={route}", f"--input={method}", f"--shots={shots}"]


def compare_outcomes(lines: list[str]) -> dict[str, str]:
    """Require each club played by each input method with one same outcome.

    The driver prints one outcome line per finished run: the card, the input
    method, then the queen recipient, score deltas and cue IDs. Returns the
    outcome per card.
    """
    seen: dict[str, dict[str, set[str]]] = {}
    for line in lines:
        found = OUTCOME.fullmatch(line.strip())
        if found:
            card, method, rest = found.groups()
            seen.setdefault(card, {}).setdefault(method, set()).add(rest)
    outcomes: dict[str, str] = {}
    for card in DRIVE_CARDS:
        by_method = seen.get(card, {})
        for method in DRIVE_METHODS:
            if method not in by_method:
                raise DevError(f"{card} was not played by {method} in the rendered runs.")
        distinct = set().union(*by_method.values())
        if len(distinct) != 1:
            raise DevError(f"{card} ended differently by input method: {sorted(distinct)}")
        outcomes[card] = distinct.pop()
    return outcomes


def compare_hand_outcomes(lines: list[str]) -> dict[str, str]:
    """Require every full-hand route, agreement with the headless runner and
    one same outcome with the other seats open and concealed.

    The hand driver prints one line per finished match: the route, then the
    seed, a digest of every accepted action, the totals and the cue IDs, then
    whether HeartsRunner produced the same result. Returns the outcome per
    route.
    """
    outcomes: dict[str, str] = {}
    for line in lines:
        found = HAND_OUTCOME.fullmatch(line.strip())
        if found:
            route, rest, runner = found.groups()
            if runner != "same":
                raise DevError(f"the {route} hand differs from the headless runner: {rest}")
            if route in outcomes and outcomes[route] != rest:
                raise DevError(f"the {route} hand ended two ways: {outcomes[route]} and {rest}")
            outcomes[route] = rest
    for route in HAND_ROUTES + TEACH_ROUTES:
        if route not in outcomes:
            raise DevError(f"the {route} hand was not played to its end in the rendered runs.")
    if outcomes["open"] != outcomes["concealed"]:
        raise DevError(
            "the same seed ended differently with hands open and concealed: "
            f"{outcomes['open']} and {outcomes['concealed']}"
        )
    # T02 with the commentary on: what is said differs, what is played does not.
    if outcomes["teach-open"] != outcomes["teach-concealed"]:
        raise DevError(
            "the talking table ended differently with hands open and concealed: "
            f"{outcomes['teach-open']} and {outcomes['teach-concealed']}"
        )
    return outcomes


def report_outcomes(lines: list[str]) -> None:
    for card, result in sorted(compare_outcomes(lines).items()):
        print(f"{card} by pointer and by keyboard: {result}")
    hands = compare_hand_outcomes(lines)
    print(f"full hand, open and concealed: {hands['open']}")
    for route in HAND_ROUTES[2:] + TEACH_ROUTES:
        print(f"full hand, {route}: {hands[route]}")


# Generated output lives under these gitignored folders of the repository.
OUTPUT_ROOTS = ("build",)


def checked_output(directory: Path, root: Path = ROOT) -> Path:
    """The real path of an output folder, or an error. Deletes nothing.

    Output folders are emptied before use, so the only acceptable place is
    strictly beneath one of OUTPUT_ROOTS. The repository root, its ancestors,
    its other folders, the output root itself, any path outside and any
    symbolic link are refused.
    """
    root = Path(os.path.realpath(root))
    lexical = Path(os.path.abspath(directory))
    real = Path(os.path.realpath(lexical))
    if lexical.is_symlink():
        raise DevError(f"{directory} is a symbolic link. Output folders must be real folders.")
    for name in OUTPUT_ROOTS:
        base = root / name
        if base.is_symlink() or Path(os.path.realpath(base)) != base:
            raise DevError(f"{base} is a symbolic link. Refusing to write output through it.")
        if real != base and real.is_relative_to(base):
            if real.exists() and not real.is_dir():
                raise DevError(f"{directory} is a file, not a folder.")
            return real
    allowed = ", ".join(f"{name}/" for name in OUTPUT_ROOTS)
    raise DevError(
        f"{directory} is not an output folder. Choose a folder inside {allowed} of the "
        "repository, for example build/screenshots. Nothing was deleted."
    )


def prepare_output(directory: Path, root: Path = ROOT) -> Path:
    """An empty output folder that the Godot importer leaves alone."""
    target = checked_output(directory, root)
    root = Path(os.path.realpath(root))
    if target.exists():
        shutil.rmtree(target)
    target.mkdir(parents=True)
    (root / "build").mkdir(exist_ok=True)
    (root / "build" / ".gdignore").touch()
    return target


def chosen_drives(only: str) -> list[tuple[str, str, str]]:
    """Every scripted run, or the runs of one scene or one SCENE:ROUTE."""
    if not only:
        return list(DRIVES)
    scene, _, route = only.partition(":")
    chosen = [drive for drive in DRIVES if drive[0] == scene and route in ("", drive[1])]
    if not chosen:
        known = ", ".join(sorted({f"{drive[0]}:{drive[1]}" for drive in DRIVES}))
        raise DevError(f"no scripted run is named {only}. Known runs: {known}.")
    return chosen


def cmd_screenshot(args: argparse.Namespace) -> None:
    """Drive both examples on a virtual display and save named checkpoints."""
    engine, _version = check_engine()
    import_project(engine)
    shots = prepare_output(Path(args.directory))
    run_drives(
        [
            engine,
            "--path",
            str(ROOT),
            "--display-driver",
            "x11",
            "--audio-driver",
            "Dummy",
            "--script",
            "res://tools/drive/drive.gd",
        ],
        shots,
        args.jobs,
        only=args.only,
    )
    saved = sorted(shots.glob("*.png"))
    if not saved:
        raise DevError(f"no screenshot was saved under {shots}.")
    print(f"screenshot: {len(saved)} checkpoints in {shots}")


BASELINES = ROOT / "tests" / "baselines"
BASELINE_REVIEW = "REVIEW.toml"
# The checkpoints that must have a kept image, by file name. The images
# are not their own inventory: one deleted by mistake would otherwise just
# stop being compared.
BASELINE_MANIFEST = "MANIFEST.toml"
BASELINE_REVIEW_TEXT = (
    "# Name the person who looked at every image in this folder after\n"
    "# its last change. Empty means nobody has.\n"
    'reviewed_by = ""\n'
)
# A pixel counts as changed when a channel moves by more than this, and
# an image as changed when more than this share of its pixels did. Text
# is drawn by FreeType and the scene by llvmpipe, whose rounding may
# differ between two versions. A moved card or a changed line of text
# changes far more than this.
BASELINE_CHANNEL_STEP = 24
BASELINE_SHARE = 0.002
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
PNG_CHANNELS = {2: 3, 6: 4}


def read_png(path: Path) -> tuple[int, int, int, bytes]:
    """Width, height, channels and the unfiltered pixels of an 8-bit PNG.

    Standard library only, so the comparison needs nothing installed.
    """
    data = path.read_bytes()
    if not data.startswith(PNG_SIGNATURE):
        raise DevError(f"{path} is not a PNG file.")
    at = len(PNG_SIGNATURE)
    header: bytes = b""
    packed = bytearray()
    while at + 8 <= len(data):
        (length,) = struct.unpack(">I", data[at : at + 4])
        kind = data[at + 4 : at + 8]
        body = data[at + 8 : at + 8 + length]
        if kind == b"IHDR":
            header = body
        elif kind == b"IDAT":
            packed += body
        at += 12 + length
    if len(header) != 13:
        raise DevError(f"{path} has no image header.")
    width, height, depth, color, _compression, _filter, interlace = struct.unpack(
        ">IIBBBBB", header
    )
    if depth != 8 or color not in PNG_CHANNELS or interlace != 0:
        raise DevError(f"{path}: only 8-bit RGB or RGBA without interlacing is read.")
    channels = PNG_CHANNELS[color]
    stride = width * channels
    raw = zlib.decompress(bytes(packed))
    if len(raw) != height * (stride + 1):
        raise DevError(f"{path} holds {len(raw)} bytes, not {height} rows of {stride + 1}.")
    pixels = bytearray(height * stride)
    previous = bytearray(stride)
    for y in range(height):
        start = y * (stride + 1)
        kind = raw[start]
        row = bytearray(raw[start + 1 : start + 1 + stride])
        if kind == 1:
            for x in range(channels, stride):
                row[x] = (row[x] + row[x - channels]) & 255
        elif kind == 2:
            row = bytearray((a + b) & 255 for a, b in zip(row, previous))
        elif kind == 3:
            for x in range(stride):
                left = row[x - channels] if x >= channels else 0
                row[x] = (row[x] + ((left + previous[x]) >> 1)) & 255
        elif kind == 4:
            for x in range(stride):
                left = row[x - channels] if x >= channels else 0
                above = previous[x]
                corner = previous[x - channels] if x >= channels else 0
                estimate = left + above - corner
                near_left = abs(estimate - left)
                near_above = abs(estimate - above)
                near_corner = abs(estimate - corner)
                if near_left <= near_above and near_left <= near_corner:
                    best = left
                elif near_above <= near_corner:
                    best = above
                else:
                    best = corner
                row[x] = (row[x] + best) & 255
        elif kind != 0:
            raise DevError(f"{path}: row {y} uses the unknown filter {kind}.")
        pixels[y * stride : (y + 1) * stride] = row
        previous = row
    return width, height, channels, bytes(pixels)


def image_difference(
    first: tuple[int, int, int, bytes],
    second: tuple[int, int, int, bytes],
    threshold: int = BASELINE_CHANNEL_STEP,
) -> float:
    """The share of pixels whose red, green or blue differs by more than
    [threshold]. 1.0 when the sizes differ."""
    if first[:2] != second[:2]:
        return 1.0
    width, height, channels_a, a = first
    _w, _h, channels_b, b = second
    differing = 0
    for index in range(width * height):
        i = index * channels_a
        j = index * channels_b
        if (
            abs(a[i] - b[j]) > threshold
            or abs(a[i + 1] - b[j + 1]) > threshold
            or abs(a[i + 2] - b[j + 2]) > threshold
        ):
            differing += 1
    return differing / (width * height)


def baseline_review(directory: Path) -> str:
    """Who looked at the baselines, or an empty string when nobody has."""
    record = directory / BASELINE_REVIEW
    if not record.is_file():
        return ""
    with record.open("rb") as handle:
        return str(tomllib.load(handle).get("reviewed_by", "")).strip()


def baseline_manifest(directory: Path) -> list[str]:
    """The checkpoints that must have a baseline. Empty when no manifest is kept."""
    record = directory / BASELINE_MANIFEST
    if not record.is_file():
        return []
    with record.open("rb") as handle:
        return [str(name) for name in tomllib.load(handle).get("checkpoints", [])]


def write_baseline_manifest(directory: Path, names: list[str]) -> None:
    lines = [
        "# The checkpoints of `just screenshot` that must have a kept image here.",
        "# `just baselines` fails when one is missing or an image is not listed.",
        "# `python3 tools/dev.py baselines build/screenshots --update` restores them.",
        "checkpoints = [",
        *[f'    "{name}",' for name in sorted(names)],
        "]",
    ]
    (directory / BASELINE_MANIFEST).write_text("\n".join(lines) + "\n", encoding="utf-8")


def compare_baselines(shots: Path, baselines: Path) -> tuple[list[str], list[str]]:
    """Compare every checkpoint the manifest requires with its baseline.

    Returns the lines of the report and the problems among them. A required
    checkpoint with no baseline is a problem, and so is an image the
    manifest does not list.
    """
    report: list[str] = []
    problems: list[str] = []
    names = baseline_manifest(baselines)
    if not names:
        problems.append(f"{baselines / BASELINE_MANIFEST} lists no required checkpoint.")
        return report, problems
    for name in sorted(path.name for path in baselines.glob("*.png")):
        if name not in names:
            problems.append(f"{name}: a baseline image that {BASELINE_MANIFEST} does not list.")
    for name in sorted(names):
        if not (baselines / name).is_file():
            problems.append(
                f"{name}: required by {BASELINE_MANIFEST}, but no baseline image. "
                "Restore it from git, or with --update."
            )
            continue
        fresh = shots / name
        if not fresh.is_file():
            problems.append(f"{name}: no such checkpoint in {shots}.")
            continue
        share = image_difference(read_png(baselines / name), read_png(fresh))
        line = f"{name}: {share * 100:.3f}% of pixels differ"
        report.append(line)
        if share > BASELINE_SHARE:
            problems.append(f"{line}, more than {BASELINE_SHARE * 100:.1f}%.")
    return report, problems


def update_baselines(shots: Path, baselines: Path) -> int:
    """Replace every baseline the manifest requires, one deleted included.

    Everything is checked before anything is written: each checkpoint must
    exist, and neither the folder nor any file written may be a symbolic
    link, which is never followed. Then the review is cleared first and the
    images are replaced one by one, each written beside its place and moved
    in whole. A run that fails half way therefore leaves no signature on
    replaced images and no half-written image.
    """
    names = baseline_manifest(baselines)
    if not names:
        raise DevError(f"{baselines / BASELINE_MANIFEST} lists no required checkpoint.")
    if baselines.is_symlink() or Path(os.path.realpath(baselines)) != Path(
        os.path.abspath(baselines)
    ):
        raise DevError(f"{baselines} is a symbolic link. Refusing to write baselines through it.")
    written = [BASELINE_REVIEW, *names]
    for name in written + [f"{name}.tmp" for name in written]:
        if Path(name).name != name:
            raise DevError(f"{name}: a baseline is a file name, not a path.")
        if (baselines / name).is_symlink():
            raise DevError(f"{baselines / name} is a symbolic link. Nothing was replaced.")
    for name in names:
        if not (shots / name).is_file():
            raise DevError(f"{name}: no such checkpoint in {shots}. Nothing was replaced.")
    review = baselines / f"{BASELINE_REVIEW}.tmp"
    review.write_text(BASELINE_REVIEW_TEXT, encoding="utf-8")
    os.replace(review, baselines / BASELINE_REVIEW)
    for name in names:
        partial = baselines / f"{name}.tmp"
        try:
            shutil.copyfile(shots / name, partial)
            os.replace(partial, baselines / name)
        finally:
            partial.unlink(missing_ok=True)
    return len(names)


def cmd_baselines(args: argparse.Namespace) -> None:
    """Compare checkpoints with the kept baselines, or replace the baselines."""
    shots = Path(args.directory)
    if not shots.is_absolute():
        shots = ROOT / shots
    if args.update:
        count = update_baselines(shots, BASELINES)
        print(f"baselines: {count} images replaced from {shots}. The review is cleared.")
        return
    report, problems = compare_baselines(shots, BASELINES)
    for line in report:
        print(line)
    reviewer = baseline_review(BASELINES)
    if reviewer:
        print(f"baselines: reviewed by {reviewer}")
    else:
        print("baselines: no person has reviewed these images yet")
    if problems:
        raise DevError(
            "the checkpoints differ from the baselines:\n  "
            + "\n  ".join(problems)
            + "\nLook at both images. Fix the scene, or run with --update and have the new"
            " images reviewed."
        )
    print(f"baselines: {len(report)} checkpoints match")


DISPLAY_LINE = re.compile(r"OpenGL API .*|Vulkan .* - Using Device.*")
# The scene tests start the engine with `--remote-debug tcp://127.0.0.1:0`,
# our own argument: a port that is never bound keeps a script error from
# dropping the engine into its interactive debugger. The engine answers
# with exactly these two lines, in every run. Source: Godot's
# core/io/stream_peer_tcp.cpp and core/debugger/remote_debugger_peer.cpp.
# Nothing else is allowed: any other error, warning or leak report fails.
SCENE_TEST_NOISE = (
    re.compile(r"ERROR: The remote port number must be between 1 and 65535 \(inclusive\)\."),
    re.compile(r"ERROR: Remote Debugger: Unable to connect to host '127\.0\.0\.1:0'\."),
)
SCENE_TEST_LOG = "engine.log"


def scene_test_problems(returncode: int, lines: list[str]) -> list[str]:
    """What is wrong with a scene-test run on a display. Empty when clean.

    The same policy as a scripted run: a nonzero exit, a failed test and any
    engine error, warning or leak report are failures, whatever the exit
    code and the test report say.
    """
    kept = [line for line in lines if not any(p.fullmatch(line) for p in SCENE_TEST_NOISE)]
    problems = [line.strip() for line in diagnostics(kept)]
    if returncode != 0:
        problems.insert(0, f"the engine exited with code {returncode}")
    return problems


def check_scene_tests(returncode: int, lines: list[str], reports: Path) -> None:
    """Keep the whole log of a scene-test run and fail on any problem in it."""
    log = reports / SCENE_TEST_LOG
    log.write_text("\n".join(lines) + "\n", encoding="utf-8")
    problems = scene_test_problems(returncode, lines)
    for line in problems[:60]:
        print(f"  {line}")
    if problems:
        raise DevError(
            f"scene tests on a display: {len(problems)} problems, exit code {returncode}. "
            f"Full log: {log}"
        )


# The scene suites take about five and a half minutes on a desktop and
# more than twice that on a two-core CI runner with a software renderer.
# The limit is there to stop a hung engine, not to time the suites.
SCENE_TESTS_SECONDS = 1500


def cmd_test_scenes(args: argparse.Namespace) -> None:
    """Run the example scene tests on a virtual display, with a renderer."""
    engine, _version = check_engine()
    import_project(engine)
    reports = prepare_output(Path(args.directory))
    relative = reports.relative_to(Path(os.path.realpath(ROOT)))
    returncode, lines = run_on_display(
        [
            engine,
            "--path",
            str(ROOT),
            "--display-driver",
            "x11",
            "--audio-driver",
            "Dummy",
            "-s",
            "-d",
            "--remote-debug",
            "tcp://127.0.0.1:0",
            "res://addons/gdUnit4/bin/GdUnitCmdTool.gd",
            "-c",
            "-a",
            "res://tests/examples",
            "-rd",
            f"res://{relative}",
        ],
        "scene tests on a display",
        SCENE_TESTS_SECONDS,
    )
    renderer = next((line.strip() for line in lines if DISPLAY_LINE.match(line.strip())), "")
    check_scene_tests(returncode, lines, reports)
    if not renderer:
        raise DevError("the scene tests did not report a renderer. Did they run headless?")
    totals = summarize_reports(reports)
    print(f"display  {DISPLAY_SIZE} under Xvfb, {renderer}")
    print(
        f"test-scenes: {totals['tests']} tests on a display, failures: 0, errors: 0, "
        f"skipped: {totals['skipped']}, no engine error, warning or leak, "
        f"report: {relative}, log: {relative / SCENE_TEST_LOG}"
    )


def templates_directory() -> Path:
    folder = manifest()["godot"]["export_templates"]["folder"]
    return Path.home() / ".local/share/godot/export_templates" / folder


def templates_state(target: Path, spec: dict) -> str:
    """Whether a templates folder holds the pinned templates: "pinned" or why not.

    The folder counts only when every file is there and its record names the
    pinned archive. A folder with no record, an empty one or another digest
    was not installed from the archive the manifest pins, as far as anyone
    can tell, so it is a cache miss and is installed again.
    """
    if not all((target / name).is_file() for name in spec["files"]):
        return "incomplete"
    marker = target / PIN_MARKER
    recorded = marker.read_text(encoding="utf-8").strip() if marker.is_file() else ""
    if not recorded:
        return "have no record of the archive they came from"
    if recorded != spec["sha512"]:
        return "are from another archive"
    return "pinned"


def cmd_fetch_templates(_args: argparse.Namespace) -> None:
    """Download, verify and install the pinned Linux x86_64 export templates."""
    spec = manifest()["godot"]["export_templates"]
    target = templates_directory()
    marker = target / PIN_MARKER
    state = templates_state(target, spec)
    if state == "pinned":
        print(f"export templates already installed in {target} (from the pinned archive)")
        return
    if state != "incomplete":
        print(f"export templates in {target} {state}. Installing again.")
    CACHE.mkdir(parents=True, exist_ok=True)
    archive = CACHE / spec["archive"]
    if not archive.is_file():
        print(f"downloading {spec['url']} (about 1.3 GB)")
        with urllib.request.urlopen(spec["url"]) as response, archive.open("wb") as handle:
            shutil.copyfileobj(response, handle)
    digest = hashlib.sha512()
    with archive.open("rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    if digest.hexdigest() != spec["sha512"]:
        archive.unlink()
        raise DevError(f"SHA-512 mismatch for {spec['archive']}: got {digest.hexdigest()}.")
    target.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive) as bundle:
        for name in spec["files"]:
            with bundle.open(f"templates/{name}") as source, (target / name).open("wb") as out:
                shutil.copyfileobj(source, out)
            (target / name).chmod(0o755 if name != "version.txt" else 0o644)
    archive.unlink()
    marker.write_text(spec["sha512"] + "\n", encoding="utf-8")
    print(f"verified and installed {', '.join(spec['files'])} in {target}")


def read_pack(path: Path) -> list[str]:
    """List the files in a Godot 4 .pck without running the engine."""
    with path.open("rb") as handle:
        data = handle.read()
    if data[:4] != b"GDPC":
        raise DevError(f"{path} is not a Godot pack.")
    version = struct.unpack_from("<I", data, 4)[0]
    offset = 4 + 4 + 12 + 4 + 8  # magic, format, engine version, flags, file base
    if version >= 3:
        offset = struct.unpack_from("<Q", data, offset)[0]
    else:
        offset += 16 * 4
    count = struct.unpack_from("<I", data, offset)[0]
    offset += 4
    names: list[str] = []
    for _index in range(count):
        length = struct.unpack_from("<I", data, offset)[0]
        offset += 4
        raw = data[offset : offset + length]
        offset += length + 8 + 8 + 16 + 4  # path, offset, size, md5, flags
        names.append(raw.rstrip(b"\x00").decode("utf-8").removeprefix("res://"))
    if not names or len(names) > 100000:
        raise DevError(f"could not read the file table of {path} (format {version}).")
    return sorted(names)


def inspect_pack(pack: Path) -> list[str]:
    names = read_pack(pack)
    forbidden = [
        name
        for name in names
        if name.startswith(EXPORT_FORBIDDEN)
        or any(word in name.lower() for word in EXPORT_FORBIDDEN_WORDS)
    ]
    # An exported resource is stored under its own path or as PATH.remap.
    present = set(names) | {name.removesuffix(".remap") for name in names}
    present |= {name.removesuffix(".gdc") + ".gd" for name in names if name.endswith(".gdc")}
    missing = [name for name in EXPORT_REQUIRED if name not in present]
    for name in forbidden:
        print(f"  must not ship: {name}")
    for name in missing:
        print(f"  missing: {name}")
    if forbidden or missing:
        raise DevError(f"{pack.name} does not hold what the export should hold.")
    return names


def cmd_export_linux(args: argparse.Namespace) -> None:
    """Build the Linux desktop export with the checked-in preset."""
    engine, version = check_engine()
    templates = templates_directory()
    if not (templates / "linux_release.x86_64").is_file():
        raise DevError(
            f"export templates are missing from {templates}. "
            "Run `python3 tools/dev.py fetch-templates`."
        )
    output = prepare_output(Path(args.directory))
    binary = output / "DealTales.x86_64"
    import_project(engine)
    run_engine(engine, ["--export-release", "Linux", str(binary)], "Linux export", quiet=True)
    pack = binary.with_suffix(".pck")
    if not binary.is_file() or not pack.is_file():
        raise DevError(f"the export did not write {binary} and {pack}.")
    names = inspect_pack(pack)
    (output / "pack-contents.txt").write_text("\n".join(names) + "\n", encoding="utf-8")
    # License texts beside the binary, where a person can read them.
    licenses = output / "licenses"
    licenses.mkdir()
    data = manifest()
    shutil.copy(ROOT / "LICENSE", licenses / "DealTales-MPL-2.0.txt")
    for key, spec in data["addons"].items():
        if spec["runtime"]:
            shutil.copy(ROOT / spec["license_file"], licenses / f"{key}-LICENSE.txt")
    for key, spec in (data["fonts"] | data["audio"]).items():
        source = ROOT / spec["license_file"]
        shutil.copy(source, licenses / f"{key}-{source.name}")
    run_engine(
        engine,
        ["--script", "res://tools/engine_license.gd", "--", str(licenses / "Godot-Engine.txt")],
        "engine license text",
        quiet=True,
    )
    print(f"engine   {version}")
    print(f"binary   {binary}  {binary.stat().st_size} bytes")
    print(f"pack     {pack}  {pack.stat().st_size} bytes, {len(names)} files")
    print(f"listing  {output / 'pack-contents.txt'}")
    print("export-linux: ok, no test, tool or GdUnit4 file in the pack")


DRIVE_OVERRIDE = """[application]

run/main_scene="res://drive_main.tscn"
"""
DRIVE_SCENE = """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://driver.gd" id="1"]

[node name="Driver" type="Node"]
script = ExtResource("1")
"""


def stage_export_drive(output: Path) -> Path:
    """Put the exported binary and pack beside the driver, unchanged.

    An export template has no --script option. It does read `override.cfg`
    from its own folder and loads loose files under res:// that the pack
    lacks. So the staging folder holds links to the same binary and pack,
    an override that names a one-node scene as the main scene, and the
    driver script. The pack that ships is not touched.
    """
    stage = prepare_output(output / "drive")
    for name in ("DealTales.x86_64", "DealTales.pck"):
        try:
            os.link(output / name, stage / name)
        except OSError:
            shutil.copy2(output / name, stage / name)
    for name in DRIVE_SCRIPTS:
        shutil.copy(DRIVE_FOLDER / name, stage / name)
    (stage / "override.cfg").write_text(DRIVE_OVERRIDE, encoding="utf-8")
    (stage / "drive_main.tscn").write_text(DRIVE_SCENE, encoding="utf-8")
    return stage


def cmd_export_play(args: argparse.Namespace) -> None:
    """Play both routes and the host story in the exported build."""
    output = checked_output(Path(args.directory))
    binary = output / "DealTales.x86_64"
    if not binary.is_file():
        raise DevError(f"{binary} is missing. Run `just export-linux` first.")
    inspect_pack(binary.with_suffix(".pck"))
    stage = stage_export_drive(output)
    shots = prepare_output(output / "shots")
    run_drives(
        [str(stage / "DealTales.x86_64"), "--display-driver", "x11", "--audio-driver", "Dummy"],
        shots,
        args.jobs,
        exported=True,
    )
    print(f"export-play: ok, log in {output / 'export-play.log'}")


def summarize_reports(
    directory: Path, collected: list[ElementTree.Element] | None = None, *, allow_failures: bool = False
) -> dict[str, int]:
    """Validate JUnit reports and optionally collect their suites for merging.

    A report must exist, parse, agree with itself, record at least one test
    that was not skipped, and by default record no failure or error.
    """
    # The report is written by our own test run a moment earlier, so the
    # standard library parser is acceptable here.
    reports = sorted(directory.glob("**/results.xml"))
    if not reports:
        raise DevError(f"no results.xml under {directory}. A missing report is a failure.")
    totals = {"tests": 0, "failures": 0, "errors": 0, "skipped": 0}
    for report in reports:
        try:
            root = ElementTree.parse(report).getroot()
        except ElementTree.ParseError as error:
            raise DevError(f"{report} cannot be read: {error}") from error
        suites = [root] if root.tag == "testsuite" else root.findall("testsuite")
        if collected is not None:
            collected.extend(suites)
        for suite in suites:
            try:
                counts = {name: int(suite.get(name, "0") or "0") for name in totals}
            except ValueError as error:
                raise DevError(f"{report} is inconsistent: {error}") from error
            cases = len(suite.findall("testcase"))
            if (
                min(counts.values()) < 0
                or counts["skipped"] > counts["tests"]
                or cases != counts["tests"]
            ):
                raise DevError(
                    f"{report} is inconsistent: suite {suite.get('name')} claims {counts} "
                    f"and lists {cases} test cases."
                )
            for name in totals:
                totals[name] += counts[name]
        declared = root.get("tests") if root.tag == "testsuites" else None
        if declared is not None and declared != str(sum(len(s.findall("testcase")) for s in suites)):
            raise DevError(f"{report} is inconsistent: the total {declared} is not the sum.")
    totals["ran"] = totals["tests"] - totals["skipped"]
    totals["report_count"] = len(reports)
    if totals["ran"] <= 0:
        raise DevError(
            f"no test ran ({totals['tests']} listed, {totals['skipped']} skipped). "
            "A run without an executed test is a failure."
        )
    if not allow_failures and (totals["failures"] or totals["errors"]):
        raise DevError(
            f"the report records failed tests: {totals['failures']} failures, "
            f"{totals['errors']} errors."
        )
    return totals


def shard_files(
    sizes: dict[str, int], durations: dict[str, float], jobs: int
) -> list[tuple[float, list[str]]]:
    """Place longest suites first. Estimate new suites from seconds per known byte."""
    if jobs < 1 or not sizes:
        raise DevError("need positive shard count and at least one *_test.gd file")
    known = [p for p in sorted(sizes) if p in durations]
    rate = sum(durations[p] for p in known) / max(1, sum(sizes[p] for p in known))
    weights = {p: durations.get(p, size * (rate or 1 / 2000)) for p, size in sizes.items()}
    groups = [[] for _ in range(min(jobs, len(sizes)))]
    loads = [0.0] * len(groups)
    for path in sorted(sizes, key=lambda p: (-weights[p], p)):
        index = min(range(len(groups)), key=lambda i: (loads[i], len(groups[i])))
        groups[index].append(path)
        loads[index] += weights[path]
    return list(zip(loads, groups))


def suite_path(suite: ElementTree.Element) -> str:
    return f"{suite.get('package')}/{suite.get('name')}.gd"


def check_coverage(files: list[str], suites: list[ElementTree.Element]) -> None:
    for suite in suites:
        if suite.find("testcase") is None or suite.get("tests") == "0":
            raise DevError(f"{suite_path(suite)}: zero test cases")
    expected = Counter(files)
    actual = Counter(map(suite_path, suites))
    if expected != actual or len(expected) != len(files):
        raise DevError(
            f"suite mismatch: missing {list(expected - actual)}, "
            f"unexpected or repeated {list(actual - expected)}"
        )


def failure_messages(suites: list[ElementTree.Element]) -> list[str]:
    messages = []
    for suite in suites:
        for case in suite.findall("testcase"):
            for issue in case.findall("failure") + case.findall("error"):
                detail = " ".join(filter(None, [issue.get("message"), (issue.text or "").strip()]))
                messages.append(f"{suite_path(suite)} {case.get('name')}: {detail}")
    return messages


def isolated_env(home: Path) -> dict[str, str]:
    env = os.environ.copy()
    for key in ("DATA", "CONFIG", "CACHE", "STATE"):
        env[f"XDG_{key}_HOME"] = str(home / key)
    return env


def run_shard(engine: str, project: Path, folder: Path, files: list[str]) -> int:
    folder.mkdir(parents=True)
    command = [
        engine,
        "--headless",
        "--path",
        str(project),
        "-s",
        "-d",
        "--remote-debug",
        "tcp://127.0.0.1:0",
        "res://addons/gdUnit4/bin/GdUnitCmdTool.gd",
        "--ignoreHeadlessMode",
        "-c",
    ]
    for path in files:
        command.extend(["-a", "res://" + path])
    command.extend(["-rd", "res://" + folder.relative_to(project).as_posix()])
    with tempfile.TemporaryDirectory(dir=folder) as home, (folder / "engine.log").open("w") as log:
        try:
            return run_group(
                command,
                env=isolated_env(Path(home)),
                cwd=project,
                stdout=log,
                reject_orphans=True,
                stderr=subprocess.STDOUT,
                timeout=600,
            ).returncode
        except subprocess.TimeoutExpired as error:
            raise DevError("timed out after 600s") from error


def run_stage(command: list[str]) -> subprocess.CompletedProcess:
    return run_group(
        command, cwd=ROOT, coordinator=True, stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT, text=True, errors="replace",
    )


def run_tests(
    engine: str, jobs: int, start: float | None = None,
    stages: dict[str, tuple[float, list[str]]] | None = None,
) -> None:
    if start is None:
        start = time.monotonic()
    sizes = {
        p.relative_to(ROOT).as_posix(): p.stat().st_size
        for p in (ROOT / "tests").rglob("*_test.gd")
        if p.is_file()
    }
    cache = ROOT / "build" / "suite-times.json"
    try:
        durations = json.loads(cache.read_text())
        if not isinstance(durations, dict) or not all(
            isinstance(t, (float, int)) and math.isfinite(t) and t >= 0 for t in durations.values()
        ):
            durations = {}
    except (OSError, ValueError):
        durations = {}
    groups = shard_files(sizes, durations, 3 * jobs)
    reports = ROOT / "reports" / "headless"
    if reports.resolve() != reports:
        raise DevError("refusing symlinked reports directory")
    if reports.exists():
        shutil.rmtree(reports)
    merged = ElementTree.Element("testsuites")
    problems = []
    counts = Counter()
    reports.mkdir(parents=True)
    # Submit in decreasing estimated seconds. No worker waits for another worker.
    work = [
        (seconds, name, partial(run_stage, command))
        for name, (seconds, command) in (stages or {}).items()
    ]
    shards = {}
    for index, (seconds, files) in enumerate(groups, 1):
        name = f"shard-{index}"
        folder = reports / str(index)
        shards[name] = (folder, files)
        work.append((seconds, name, partial(run_shard, engine, ROOT, folder, files)))
    work.sort(key=lambda item: item[0], reverse=True)
    failures = []
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        pending = {pool.submit(run): name for _, name, run in work}
        for future in as_completed(pending):
            name = pending[future]
            if name not in shards:
                print(f"## {name}")
                try:
                    result = future.result()
                    print(result.stdout, flush=True)
                    if result.returncode:
                        failures.append(name)
                except (OSError, subprocess.SubprocessError, DevError) as error:
                    print(error)
                    failures.append(name)
                continue
            folder, files = shards[name]
            try:
                code = future.result()
                suites = []
                totals = summarize_reports(folder, suites, allow_failures=True)
                merged.extend(suites)
                counts.update(totals)
                problems.extend(failure_messages(suites))
                check_coverage(files, suites)
                if code or totals["failures"] or totals["errors"]:
                    raise DevError(
                        f"exit {code}, {totals['failures']} failures, {totals['errors']} errors"
                    )
            except (DevError, OSError) as error:
                problems.append(f"{folder}/engine.log: {error}")
    for key in ("tests", "failures", "errors", "skipped"):
        merged.set(key, str(counts[key]))
    total = counts["tests"]
    if stages:
        print("## test")
    ElementTree.ElementTree(merged).write(reports / "merged.xml", encoding="utf-8")
    print(
        f"{total} tests, {len(merged)} suites, {len(groups)} shards in {time.monotonic() - start:.2f}s"
    )
    times = {suite_path(s): float(s.get("time", "0")) for s in merged}
    for path in sorted(times, key=times.get, reverse=True)[:10]:
        print(f"  {times[path]:7.3f}s  {path}")
    if failures:
        problems.append("failed stages: " + ", ".join(failures))
    if problems:
        raise DevError("\n".join(problems))
    check_coverage(list(sizes), list(merged))
    cache.parent.mkdir(exist_ok=True)
    cache.write_text(json.dumps(times, indent=2))


def cmd_test(args: argparse.Namespace) -> None:
    start = time.monotonic()
    if args.jobs < 1:
        raise DevError("TEST_JOBS must be positive")
    engine, _ = check_engine()
    if not args.skip_import:
        import_project(engine)
    stages = {"isolation": ISOLATION_STAGE} if args.isolation else {}
    run_tests(engine, args.jobs, start, stages)


def cpu_count() -> int:
    return getattr(os, "process_cpu_count", os.cpu_count)() or 1


def positive_jobs(value: str) -> int:
    jobs = int(value)
    if jobs < 1:
        raise argparse.ArgumentTypeError("job count must be positive")
    return jobs


DEV_COMMAND = [sys.executable, str(Path(__file__).resolve())]
ISOLATION_STAGE = (2.0, [*DEV_COMMAND, "isolation"])


def arena_shard(engine: str, args: argparse.Namespace, bounds: tuple[int, int]) -> list[list[int]]:
    start, end = bounds
    script = "cassino_arena" if args.cassino else "strategy_arena"
    command = [engine, "--headless", "--path", str(ROOT), "-s", f"res://tools/{script}.gd",
               "--", args.a, args.b, args.without, str(start), str(end)]
    with tempfile.TemporaryDirectory() as home:
        result = run_group(
            command, env=isolated_env(Path(home)), text=True,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        )
    rows = [json.loads(line[5:]) for line in result.stdout.splitlines() if line.startswith("DEAL ")]
    if result.returncode or "ERROR:" in result.stdout or len(rows) != end - start:
        raise DevError(f"arena shard {start}..{end} failed\n{result.stdout[-1500:]}")
    return rows


def cmd_arena(args: argparse.Namespace) -> None:
    if args.start < 0 or args.count < 1:
        raise DevError("need nonnegative start and positive count")
    engine, _ = check_engine()
    jobs = min(args.jobs, args.count, 4)
    edges = [args.start + args.count * i // jobs for i in range(jobs + 1)]
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        groups = pool.map(partial(arena_shard, engine, args), zip(edges, edges[1:]))
        rows = [row for group in groups for row in group]
    rounds = 2 if args.cassino else 4
    differences = [(row[0] - row[1]) / rounds for row in rows]
    mean = sum(differences) / args.count
    interval = "undefined for one deal"
    if args.count > 1:
        ss = sum((d - mean) ** 2 for d in differences)
        margin = 1.96 * math.sqrt(ss / (args.count * (args.count - 1)))
        interval = f"[{mean - margin:+.4f}, {mean + margin:+.4f}]"
    if args.cassino:
        print(f"{args.count} deals from {args.start}, {args.a} minus {args.b} "
              f"{mean:+.4f} points/round, paired 95% CI {interval}")
        return
    print(f"{args.count} deals from {args.start}, A minus B {mean:+.4f} points/hand, "
          f"deal-clustered 95% CI {interval}")
    tactic = args.without.lower()
    added = tactic == "pass_memory" or (tactic == "guards" and args.a == "positional")
    variant = "" if tactic == "none" else f" {'with' if added else 'without'} {tactic}"
    for i, name in enumerate((f"A {args.a}{variant}", f"B {args.b}")):
        totals = [sum(row[j] for row in rows) for j in (i, i + 2, i + 4, i + 6)]
        print(f"{name}: {totals[0] / (4 * args.count):.4f} points/hand, "
              f"moons attempted/achieved/conceded n/a/{totals[2]}/{totals[3]}")


def cmd_verify(args: argparse.Namespace) -> None:
    start = time.monotonic()
    engine, _ = check_engine()
    import_project(engine)
    stages = {
        "lint": (10.0, ["just", "lint"]),
        "check-typing": (2.0, ["just", "check-typing"]),
        "test-tools": (3.0, ["just", "test-tools"]),
        "check": (1.0, [*DEV_COMMAND, "check", "--skip-import"]),
        "isolation": ISOLATION_STAGE,
    }
    run_tests(engine, args.jobs, start, stages)
    print("verify: ok")


def cmd_test_report(args: argparse.Namespace) -> None:
    """Fail unless a JUnit report exists, ran tests and has no failures."""
    totals = summarize_reports(Path(args.directory))
    print(
        f"tests: {totals['tests']}  failures: 0  errors: 0  "
        f"skipped: {totals['skipped']}  ran: {totals['ran']}  report: {args.directory}"
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("setup", help="install pinned add-ons and tools, then import").set_defaults(
        handler=cmd_setup
    )
    commands.add_parser("doctor", help="report versions and fail on a mismatch").set_defaults(
        handler=cmd_doctor
    )
    check = commands.add_parser("check", help="import and load every project file")
    check.set_defaults(handler=cmd_check)
    commands.add_parser(
        "check-typing", help="prove an untyped project declaration fails the check"
    ).set_defaults(handler=cmd_check_typing)
    commands.add_parser(
        "isolation", help="play the lesson in a project with no plug-in installed"
    ).set_defaults(handler=cmd_isolation)
    fetch = commands.add_parser("fetch-godot", help="download and verify the pinned engine")
    fetch.add_argument("directory")
    fetch.set_defaults(handler=cmd_fetch_godot)
    scenes = commands.add_parser("test-scenes", help="example scene tests on a display")
    scenes.add_argument("directory")
    scenes.set_defaults(handler=cmd_test_scenes)
    shots = commands.add_parser("screenshot", help="rendered run of both examples under Xvfb")
    shots.add_argument("directory")
    shots.add_argument("--only", default="", help="one SCENE or SCENE:ROUTE, for example play:open")
    shots.set_defaults(handler=cmd_screenshot)
    baselines = commands.add_parser("baselines", help="compare checkpoints with tests/baselines")
    baselines.add_argument("directory")
    baselines.add_argument("--update", action="store_true")
    baselines.set_defaults(handler=cmd_baselines)
    commands.add_parser(
        "fetch-templates", help="download and verify the pinned export templates"
    ).set_defaults(handler=cmd_fetch_templates)
    export = commands.add_parser("export-linux", help="build the Linux desktop export")
    export.add_argument("directory")
    export.set_defaults(handler=cmd_export_linux)
    export_play = commands.add_parser("export-play", help="drive the exported build under Xvfb")
    export_play.add_argument("directory")
    export_play.set_defaults(handler=cmd_export_play)
    arena = commands.add_parser("compare-strategies")
    arena.add_argument("--cassino", action="store_true")
    arena.add_argument("a")
    arena.add_argument("b")
    arena.add_argument("count", type=int, nargs="?", default=1000)
    arena.add_argument("start", type=int, nargs="?", default=0)
    arena.add_argument("without", nargs="?", default="none")
    arena.add_argument("--jobs", type=positive_jobs, default=os.getenv("TEST_JOBS", 4))
    arena.set_defaults(handler=cmd_arena)
    test = commands.add_parser("test", help="shard headless tests")
    verify = commands.add_parser("verify", help="run independent checks after one import")
    verify.set_defaults(handler=cmd_verify)
    for recipe in (test, check):
        recipe.add_argument("--skip-import", action="store_true", help=argparse.SUPPRESS)
    for recipe in (test, verify):
        recipe.add_argument(
            "--jobs", type=positive_jobs, default=os.getenv("TEST_JOBS", min(6, cpu_count()))
        )
    for recipe in (shots, export_play):
        recipe.add_argument(
            "--jobs",
            type=positive_jobs,
            default=os.getenv("RENDER_JOBS", max(1, min(4, cpu_count() // 2))),
        )
    test.add_argument("--isolation", action="store_true", help="include add-on smoke test")
    test.set_defaults(handler=cmd_test)
    report = commands.add_parser("test-report", help="check the GdUnit4 JUnit report")
    report.add_argument("directory")
    report.set_defaults(handler=cmd_test_report)
    args = parser.parse_args()
    try:
        args.handler(args)
    except DevError as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    install_handlers()
    sys.exit(main())
