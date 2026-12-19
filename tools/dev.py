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

    templates = Path.home() / ".local/share/godot/export_templates" / data["godot"]["version"].replace("-", ".")
    print(
        f"export templates {'present' if templates.is_dir() else 'absent'}  {templates}"
        "  (not needed for `just verify`)"
    )
    display = os.environ.get("WAYLAND_DISPLAY") or os.environ.get("DISPLAY")
    print(f"display          {display or 'none'}  (not needed for `just verify`, needed for `just play`)")

    if failures:
        raise DevError("\n".join(failures))
    print("doctor: ok")


def isolated_project_settings() -> str:
    """The real project settings without the plug-in autoloads and plug-ins.

    The warning rules stay, so the add-on is held to the same checks.
    """
    kept: list[str] = []
    skipping = False
    for line in (ROOT / "project.godot").read_text(encoding="utf-8").splitlines():
        if line.startswith("["):
            skipping = line.strip() in ("[autoload]", "[editor_plugins]", "[internationalization]")
        if not skipping:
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
