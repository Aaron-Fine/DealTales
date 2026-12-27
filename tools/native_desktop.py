# SPDX-License-Identifier: MPL-2.0
"""Verify a native desktop project and an isolated copy of its release package."""
import argparse
import shutil
import subprocess
import sys
from pathlib import Path

import dev

WINDOWS = sys.platform == "win32"
PRESET = "Windows Desktop" if WINDOWS else "macOS"
OUT = dev.ROOT / "build/native"
PACKAGE = OUT / "package"
ARCHIVE = OUT / "DealTales.zip"
EVIDENCE = OUT / "evidence"
ROUTES = (("duel", "cassino"), ("duel", "cribbage"), ("duel", "gin"), ("play", "open"))


def executable(folder: Path) -> Path:
    return folder / ("DealTales.exe" if WINDOWS else "DealTales.app/Contents/MacOS/DealTales")


def build(engine: str) -> None:
    dev.cmd_fetch_templates(argparse.Namespace())
    dev.prepare_output(PACKAGE)
    ARCHIVE.unlink(missing_ok=True)
    target = PACKAGE / ("DealTales.exe" if WINDOWS else "DealTales.app")
    dev.run_engine(engine, ["--export-release", PRESET, str(target)], "native release")
    packs = list(PACKAGE.rglob("*.pck"))
    if not executable(PACKAGE).is_file() or len(packs) != 1:
        raise dev.DevError(f"Expected one runnable application and one pack in {PACKAGE}")
    names = dev.inspect_pack(packs[0])
    (EVIDENCE / "pack.txt").write_text("\n".join(names) + "\n", encoding="utf-8")
    dev.write_licenses(PACKAGE, engine)
    if WINDOWS:
        shutil.make_archive(str(OUT / "DealTales"), "zip", PACKAGE)
    else:
        subprocess.run(["ditto", "-c", "-k", "--sequesterRsrc", str(PACKAGE),
                        str(ARCHIVE)], check=True)
    print(f"{PRESET}: packaged {len(names)} resources", flush=True)


def window(binary: Path, cwd: Path, label: str, args: list[str]) -> list[str]:
    log = EVIDENCE / f"{label}.log"
    log.unlink(missing_ok=True)
    command = [str(binary), "--audio-driver", "Dummy", "--resolution", "960x540",
               "--position", "0,0", "--borderless", "--rendering-driver", "opengl3_angle",
               "--log-file", str(log), *args]
    print("Opening", label, binary, flush=True)
    result = subprocess.run(command, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            timeout=480, encoding="utf-8", errors="replace")
    # Windows GUI binaries may have no console. Check both streams for diagnostics.
    console = dev.ANSI.sub("", result.stdout)
    saved = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    lines = (saved if "DRIVE OK" in saved or "HOST OK" in saved else console).splitlines()
    print(console or saved, flush=True)
    problems = dev.diagnostics((console + "\n" + saved).splitlines())
    if result.returncode or problems:
        raise dev.DevError(f"{label} exited {result.returncode}: {problems[:5]}")
    return lines


def play(binary: Path, cwd: Path, exported: bool) -> None:
    mode = "release" if exported else "editor"
    shots = dev.prepare_output(EVIDENCE / mode)
    if not exported:
        lines = window(binary, cwd, "host", ["res://tools/host_smoke.tscn"])
        if "HOST OK games=12 pointer=true" not in lines:
            raise dev.DevError("Scaled pointer checks did not complete on a native display")
    for scene, route in ROUTES:
        args = [] if exported else ["--script", "res://tools/drive/drive.gd"]
        args += dev.drive_arguments(scene, route, "pointer", shots)
        label = f"{mode}-{route}"
        lines = window(binary, cwd, label, args)
        print(dev.display_record(lines))
        required = ["DRIVE OK", "runner=same", f"template={str(exported).lower()}",
                    f"scene={scene} route={route} input=pointer"]
        for marker in required:
            if not any(marker in line for line in lines):
                raise dev.DevError(f"{label} did not report {marker}")
        turn = "07-learner-turn" if scene == "play" else "11-turn"
        frame = shots / f"{scene}-{route}-{turn}.png"
        width, height, channels, pixels = dev.read_png(frame)
        if (width, height) != (960, 540) or len(set(pixels[::channels])) < 32:
            raise dev.DevError(f"Blank or wrong-sized frame: {frame} ({width}x{height})")
        print(f"{label}: pointer play and rendered frame verified", flush=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("step", choices=("build", "editor", "release"))
    args = parser.parse_args()
    if sys.platform not in ("darwin", "win32"):
        raise dev.DevError("Use the Xvfb recipes for Linux.")
    engine, _ = dev.check_engine()
    EVIDENCE.mkdir(parents=True, exist_ok=True)
    if args.step == "build":
        build(engine)
    elif args.step == "editor":
        play(Path(engine), dev.ROOT, False)
    else:
        # Test the actual archive, including app permissions and bundled licenses.
        stage = dev.prepare_output(OUT / "drive")
        if WINDOWS:
            shutil.unpack_archive(ARCHIVE, stage)
        else:
            subprocess.run(["ditto", "-x", "-k", str(ARCHIVE), str(stage)], check=True)
        binary = executable(stage)
        if not (stage / "licenses/Godot-Engine.txt").stat().st_size:
            raise dev.DevError("Missing engine notices in release")
        window(binary, stage, "launch", ["--quit-after", "90"])
        # Only add the driver to the unpacked copy after the real entry point exits.
        dev.write_drive_files(binary.parent)
        if not WINDOWS:
            dev.write_drive_files(binary.parent.parent / "Resources")
        play(binary, binary.parent, True)


if __name__ == "__main__":
    try:
        main()
    except dev.DevError as error:
        sys.exit(str(error))
