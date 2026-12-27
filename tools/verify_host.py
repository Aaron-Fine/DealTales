# SPDX-License-Identifier: MPL-2.0
"""Run the host lifecycle in a separate process, including shutdown diagnostics."""
import argparse
import os
import sys
from pathlib import Path

import dev


def play_games(engine: str) -> None:
    """Require a completed keyboard route and the same result as the rules runner."""
    for scene, route in (("play", "concealed"), ("duel", "cassino"),
                         ("duel", "cribbage"), ("duel", "gin")):
        log = dev.run_engine(
            engine,
            ["--fixed-fps", "60", "--script", "res://tools/drive/drive.gd", "--",
             f"--scene={scene}", f"--route={route}", "--input=keyboard"],
            f"desktop game {route}",
        )
        if "DRIVE OK" not in log.splitlines() or "runner=same" not in log:
            raise dev.DevError(f"{route} did not finish with the expected outcome.")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rendered", action="store_true")
    parser.add_argument("--setup", action="store_true", help="install pinned add-ons and import")
    parser.add_argument("--games", action="store_true", help="play all four games headlessly")
    args = parser.parse_args()
    engine, version = dev.check_engine()
    print(f"host: {sys.platform} Godot {version}", flush=True)
    if args.setup:
        # The pinned editor plug-in checks GitHub asynchronously, even during export.
        # Only seed fresh CI profiles. Never replace a developer's preferences.
        if os.environ.get("GITHUB_ACTIONS") == "true":
            data = {"darwin": Path.home() / "Library/Application Support",
                    "win32": Path(os.environ.get("APPDATA", ".")),
                    "linux": Path.home() / ".local/share"}[sys.platform]
            config = data / "Godot/app_userdata/DealTales/dialogue_manager_user_config.json"
            config.parent.mkdir(parents=True, exist_ok=True)
            if not config.exists():
                config.write_text('{"check_for_updates":false}', encoding="utf-8")
        for key, spec in dev.manifest()["addons"].items():
            print(key, dev.install_addon(key, spec))
        dev.import_project(engine)
    scene = "res://tools/host_smoke.tscn"
    if args.rendered:
        code, lines = dev.run_on_display(
            [engine, "--path", str(dev.ROOT), "--display-driver", "x11",
             "--audio-driver", "Dummy", scene], "host pointer test", 120
        )
        print("\n".join(lines))
        if code or dev.diagnostics(lines) or "HOST OK games=12 pointer=true" not in lines:
            raise dev.DevError("Rendered host failed or did not finish cleanly.")
    else:
        log = dev.run_engine(engine, [scene], "host lifecycle")
        if "HOST OK games=12 pointer=false" not in log.splitlines():
            raise dev.DevError("The headless host did not finish all encounters.")
    if args.games:
        play_games(engine)


if __name__ == "__main__":
    try:
        main()
    except dev.DevError as error:
        sys.exit(str(error))
