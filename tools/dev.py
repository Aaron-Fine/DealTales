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
import os
import re
import shutil
import signal
import struct
import subprocess
import sys
import tempfile
import tomllib
import urllib.request
import xml.etree.ElementTree as ElementTree
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "dependencies.toml"
CACHE = ROOT / ".cache" / "deps"
VENV = ROOT / ".venv"
PIN_MARKER = ".dealtales-pin"
DEFAULT_ENGINE = "godot-4.7.2"


class DevError(Exception):
    """A failure with a message the developer can act on."""


def manifest() -> dict:
    with MANIFEST.open("rb") as handle:
        return tomllib.load(handle)


def run(args: list[str], cwd: Path | None = None) -> str:
    result = subprocess.run(args, cwd=cwd, capture_output=True, text=True, check=False)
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


def addon_marker(target: Path) -> str:
    marker = target / PIN_MARKER
    return marker.read_text(encoding="utf-8").strip() if marker.is_file() else ""


def install_addon(key: str, spec: dict) -> str:
    commit: str = spec["commit"]
    target = ROOT / spec["target"]
    if addon_marker(target) == commit:
        return "already installed"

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

    if target.exists():
        shutil.rmtree(target)
    excluded = set(spec.get("exclude", []))

    def ignore(directory: str, names: list[str]) -> set[str]:
        if Path(directory) == repo / spec["source"]:
            return excluded & set(names)
        return set()

    shutil.copytree(repo / spec["source"], target, ignore=ignore)
    if not (ROOT / spec["license_file"]).is_file():
        raise DevError(f"{key}: license file {spec['license_file']} is missing after install.")
    (target / PIN_MARKER).write_text(commit + "\n", encoding="utf-8")
    return "installed"


def venv_python() -> Path:
    return VENV / "bin" / "python"


def gdtoolkit_version() -> str:
    python = venv_python()
    if not python.is_file():
        return ""
    code = "import importlib.metadata as m; print(m.version('gdtoolkit'))"
    result = subprocess.run([str(python), "-c", code], capture_output=True, text=True, check=False)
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


# The editor plug-ins leak objects when a headless import exits. These lines
# appear on a clean import of the unmodified pinned add-ons and say nothing
# about project code, so they are the only diagnostics that are not failures.
EXIT_NOISE = re.compile(r"leaked at exit|still in use at exit|Pages in use exist at exit")
DIAGNOSTIC = re.compile(r"ERROR|WARNING|FAILED|Parse Error|Compile Error")
ANSI = re.compile(r"\x1b\[[0-9;]*m")


def strip_exit_noise(lines: list[str]) -> list[str]:
    kept: list[str] = []
    after_noise = False
    for line in lines:
        if EXIT_NOISE.search(line):
            after_noise = True
            continue
        if after_noise and line.lstrip().startswith("at: "):
            continue
        after_noise = False
        kept.append(line)
    return kept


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
        result = subprocess.run(command, capture_output=True, text=True, check=False, timeout=300)
    except subprocess.TimeoutExpired as error:
        raise DevError(f"{label} timed out: {' '.join(command)}") from error
    raw = (result.stdout + result.stderr).splitlines()
    lines = strip_exit_noise([ANSI.sub("", line) for line in raw])
    problems = [line for line in lines if DIAGNOSTIC.search(line)]
    if not quiet or problems or result.returncode != 0:
        for line in lines:
            if line.strip() and not line.startswith("["):
                print(line)
    if result.returncode != 0 or problems:
        raise DevError(f"{label} failed with exit code {result.returncode}: {' '.join(command)}")
    return "\n".join(lines)


def import_project(engine: str) -> None:
    run_engine(engine, ["--import"], "project import", quiet=True)


def cmd_check(_args: argparse.Namespace) -> None:
    engine, _version = check_engine()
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
        found = addon_marker(ROOT / spec["target"])
        state = "ok" if found == spec["commit"] else "MISSING OR WRONG COMMIT"
        print(f"{key:<16} {spec['version']} @ {spec['commit'][:7]}  {spec['target']}  {state}")
        if found != spec["commit"]:
            failures.append(f"{key} is not installed at {spec['commit']}. Run `just setup`.")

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

DRIVER = ROOT / "tools" / "drive" / "driver.gd"
# One rendered run per entry: scene, the learner's first choice.
DRIVES = [("lesson", "king"), ("lesson", "five"), ("host", "king")]
# Mesa's software renderer cannot change V-Sync. That line is the only
# rendered-run diagnostic that is not a failure.
RENDER_NOISE = re.compile(r"Could not set V-Sync mode")
EXPORT_FORBIDDEN = ("tests/", "tools/", "reports/", "build/", "docs/", "addons/gdUnit4/")
EXPORT_FORBIDDEN_WORDS = ("gdunit", "drive.gd", "driver.gd", "isolation_smoke", "check.gd")
EXPORT_REQUIRED = (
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


def run_rendered(command: list[str], label: str, timeout: int = 180) -> str:
    """Run a program on a private virtual display and return its output.

    Xvfb gives the run its own X server, so nothing opens on the desktop of
    whoever is using the machine. The whole process group is stopped on a
    timeout, so no engine or Xvfb is left behind.
    """
    if shutil.which("xvfb-run") is None:
        raise DevError("xvfb-run is not installed. Rendered runs need Xvfb.")
    environment = dict(os.environ)
    environment.pop("WAYLAND_DISPLAY", None)
    wrapped = ["xvfb-run", "-a", "-s", "-screen 0 1280x720x24", *command]
    process = subprocess.Popen(
        wrapped,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        env=environment,
        start_new_session=True,
    )
    try:
        output, _ = process.communicate(timeout=timeout)
    except subprocess.TimeoutExpired as error:
        os.killpg(process.pid, signal.SIGTERM)
        output, _ = process.communicate()
        for line in output.splitlines()[:60]:
            print(f"  {ANSI.sub('', line)}")
        raise DevError(f"{label} timed out: {' '.join(command)}") from error
    lines = strip_exit_noise([ANSI.sub("", line) for line in output.splitlines()])
    lines = [line for line in lines if not RENDER_NOISE.search(line)]
    problems = [line for line in lines if DIAGNOSTIC.search(line)]
    passed = process.returncode == 0 and not problems and "DRIVE OK" in lines
    for line in lines:
        if line.startswith("drive:") or line.startswith("DRIVE") or not passed:
            if line.strip():
                print(f"  {line}")
    if not passed:
        raise DevError(f"{label} failed with exit code {process.returncode}: {' '.join(command)}")
    return "\n".join(lines)


def drive_arguments(scene: str, route: str, shots: Path) -> list[str]:
    return ["--", f"--scene={scene}", f"--route={route}", f"--shots={shots}"]


def prepare_output(directory: Path) -> Path:
    """An empty output folder that the Godot importer leaves alone."""
    directory = directory.resolve()
    if directory.exists():
        shutil.rmtree(directory)
    directory.mkdir(parents=True)
    (ROOT / "build").mkdir(exist_ok=True)
    (ROOT / "build" / ".gdignore").touch()
    return directory


def cmd_screenshot(args: argparse.Namespace) -> None:
    """Drive both examples on a virtual display and save named checkpoints."""
    engine, _version = check_engine()
    import_project(engine)
    shots = prepare_output(Path(args.directory))
    for scene, route in DRIVES:
        print(f"{scene} {route}")
        run_rendered(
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
                *drive_arguments(scene, route, shots),
            ],
            f"rendered run {scene} {route}",
        )
    saved = sorted(shots.glob("*.png"))
    if not saved:
        raise DevError(f"no screenshot was saved under {shots}.")
    print(f"screenshot: {len(saved)} checkpoints in {shots}")


def templates_directory() -> Path:
    folder = manifest()["godot"]["export_templates"]["folder"]
    return Path.home() / ".local/share/godot/export_templates" / folder


def cmd_fetch_templates(_args: argparse.Namespace) -> None:
    """Download, verify and install the pinned Linux x86_64 export templates."""
    spec = manifest()["godot"]["export_templates"]
    target = templates_directory()
    if all((target / name).is_file() for name in spec["files"]):
        print(f"export templates already installed in {target}")
        return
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
    for key, spec in data["fonts"].items():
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
    stage = output / "drive"
    if stage.exists():
        shutil.rmtree(stage)
    stage.mkdir()
    for name in ("DealTales.x86_64", "DealTales.pck"):
        try:
            os.link(output / name, stage / name)
        except OSError:
            shutil.copy2(output / name, stage / name)
    shutil.copy(DRIVER, stage / "driver.gd")
    (stage / "override.cfg").write_text(DRIVE_OVERRIDE, encoding="utf-8")
    (stage / "drive_main.tscn").write_text(DRIVE_SCENE, encoding="utf-8")
    return stage


def cmd_export_play(args: argparse.Namespace) -> None:
    """Play both routes and the host story in the exported build."""
    output = Path(args.directory).resolve()
    binary = output / "DealTales.x86_64"
    if not binary.is_file():
        raise DevError(f"{binary} is missing. Run `just export-linux` first.")
    inspect_pack(binary.with_suffix(".pck"))
    stage = stage_export_drive(output)
    shots = output / "shots"
    if shots.exists():
        shutil.rmtree(shots)
    shots.mkdir()
    log: list[str] = []
    for scene, route in DRIVES:
        print(f"{scene} {route}")
        log.append(f"## {scene} {route}")
        result = run_rendered(
            [
                str(stage / "DealTales.x86_64"),
                "--display-driver",
                "x11",
                "--audio-driver",
                "Dummy",
                *drive_arguments(scene, route, shots),
            ],
            f"exported build {scene} {route}",
        )
        if "template=true" not in result:
            raise DevError("the run did not report an export template build.")
        log.append(result)
    (output / "export-play.log").write_text("\n".join(log) + "\n", encoding="utf-8")
    print(f"export-play: ok, log in {output / 'export-play.log'}")


def cmd_test_report(args: argparse.Namespace) -> None:
    """Fail unless a JUnit report exists, has tests and has no failures."""
    # The report is written by our own test run a moment earlier, so the
    # standard library parser is acceptable here.
    directory = Path(args.directory)
    reports = sorted(directory.glob("**/results.xml"))
    if not reports:
        raise DevError(f"no results.xml under {directory}. A missing report is a failure.")
    totals = {"tests": 0, "failures": 0, "errors": 0, "skipped": 0}
    for report in reports:
        root = ElementTree.parse(report).getroot()
        suites = [root] if root.tag == "testsuite" else root.findall("testsuite")
        for suite in suites:
            for name in totals:
                totals[name] += int(suite.get(name, "0") or "0")
    print(
        f"tests: {totals['tests']}  failures: {totals['failures']}  "
        f"errors: {totals['errors']}  skipped: {totals['skipped']}  report: {reports[-1]}"
    )
    if totals["tests"] == 0:
        raise DevError("zero tests ran. A zero-test run is a failure.")
    if totals["failures"] or totals["errors"]:
        raise DevError("the report records failed tests.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("setup", help="install pinned add-ons and tools, then import").set_defaults(
        handler=cmd_setup
    )
    commands.add_parser("doctor", help="report versions and fail on a mismatch").set_defaults(
        handler=cmd_doctor
    )
    commands.add_parser("check", help="import and load every project file").set_defaults(
        handler=cmd_check
    )
    commands.add_parser(
        "isolation", help="play the lesson in a project with no plug-in installed"
    ).set_defaults(handler=cmd_isolation)
    fetch = commands.add_parser("fetch-godot", help="download and verify the pinned engine")
    fetch.add_argument("directory")
    fetch.set_defaults(handler=cmd_fetch_godot)
    shots = commands.add_parser("screenshot", help="rendered run of both examples under Xvfb")
    shots.add_argument("directory")
    shots.set_defaults(handler=cmd_screenshot)
    commands.add_parser(
        "fetch-templates", help="download and verify the pinned export templates"
    ).set_defaults(handler=cmd_fetch_templates)
    export = commands.add_parser("export-linux", help="build the Linux desktop export")
    export.add_argument("directory")
    export.set_defaults(handler=cmd_export_linux)
    export_play = commands.add_parser("export-play", help="drive the exported build under Xvfb")
    export_play.add_argument("directory")
    export_play.set_defaults(handler=cmd_export_play)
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
    sys.exit(main())
