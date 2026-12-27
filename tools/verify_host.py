# SPDX-License-Identifier: MPL-2.0
"""Run the host lifecycle in a separate process, including shutdown diagnostics."""
import argparse
import sys

import dev


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rendered", action="store_true")
    parser.add_argument("--setup", action="store_true", help="install pinned add-ons and import")
    args = parser.parse_args()
    engine, version = dev.check_engine()
    print(f"host: {sys.platform} Godot {version}", flush=True)
    if args.setup:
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


if __name__ == "__main__":
    try:
        main()
    except dev.DevError as error:
        sys.exit(str(error))
