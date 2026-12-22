# SPDX-License-Identifier: MPL-2.0
"""Recipe scheduling tests. No engine or display needed."""

import io
import json
import os
import select
import signal
import subprocess
import sys
import tempfile
import threading
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import dev  # noqa: E402


class ParallelRecipes(unittest.TestCase):
    def test_arena_clusters_four_seats_and_preserves_the_seed_range(self):
        # Deal means of 0 and 2 give mean 1 and standard error 1.
        rows = [[20, 20, 0, 0, 0, 0, 0, 0], [28, 20, 0, 0, 1, 0, 0, 0]]
        output = io.StringIO()
        with (
            mock.patch.object(sys, "argv", ["dev.py", "compare-strategies", "positional",
                                            "casual", "2", "7", "--jobs", "4"]),
            mock.patch.object(dev, "check_engine", return_value=("engine", "")),
            mock.patch.object(dev, "arena_shard",
                              side_effect=lambda _, args, span: rows[span[0]-7:span[1]-7]) as run,
            redirect_stdout(output),
        ):
            self.assertEqual(dev.main(), 0)
        self.assertCountEqual([call.args[2] for call in run.call_args_list], [(7, 8), (8, 9)])
        self.assertIn("A minus B +1.0000", output.getvalue())
        self.assertIn("[-0.9600, +2.9600]", output.getvalue())
        self.assertIn("n/a/1/0", output.getvalue())

    def test_arena_labels_the_experimental_variants(self):
        for name, tactic, label in (
            ("positional", "guards", "with"),
            ("card_tracking", "guards", "without"),
            ("card_tracking", "pass_memory", "with"),
        ):
            output = io.StringIO()
            with (
                self.subTest(name=name, tactic=tactic),
                mock.patch.object(sys, "argv", ["dev.py", "compare-strategies", name,
                                                name, "1", "0", tactic]),
                mock.patch.object(dev, "check_engine", return_value=("engine", "")),
                mock.patch.object(dev, "arena_shard", return_value=[[0] * 8]),
                redirect_stdout(output),
            ):
                self.assertEqual(dev.main(), 0)
                self.assertIn(f"A {name} {label} {tactic}:", output.getvalue())

    def test_headless_slots_default_to_available_cpus_up_to_six(self):
        for recipe in ("verify", "test"):
            for cpus, expected in ((1, 1), (4, 4), (12, 6)):
                with (
                    mock.patch.object(sys, "argv", ["dev.py", recipe]),
                    mock.patch.dict(os.environ, {}, clear=True),
                    mock.patch.object(dev, "cpu_count", return_value=cpus),
                    mock.patch.object(dev, "cmd_" + recipe) as handler,
                ):
                    self.assertEqual(dev.main(), 0)
                    self.assertEqual(handler.call_args.args[0].jobs, expected)

    def test_render_limits_and_override(self):
        for recipe in ("screenshot", "export-play"):
            for cpus, override, jobs in ((1, None, 1), (7, None, 3), (32, None, 4), (8, "2", 2)):
                with (
                    mock.patch.object(sys, "argv", ["dev.py", recipe, "build/shots"]),
                    mock.patch.dict(os.environ, {}, clear=True),
                    mock.patch.object(dev, "cpu_count", return_value=cpus),
                    mock.patch.object(dev, "cmd_" + recipe.replace("-", "_")) as handler,
                ):
                    if override:
                        os.environ["RENDER_JOBS"] = override
                    self.assertEqual(dev.main(), 0)
                    self.assertEqual(handler.call_args.args[0].jobs, jobs)

    def test_parallel_exports_keep_private_logs_and_report_every_failure(self):
        barrier = threading.Barrier(2, timeout=5)
        warning = "WARNING: Failed to load cached shader, recompiling."

        def launch(command, *, env, **kwargs):
            self.assertEqual(env["LP_NUM_THREADS"], "1")
            self.assertNotIn("WAYLAND_DISPLAY", env)
            self.assertEqual(list(Path(env["MESA_SHADER_CACHE_DIR"]).iterdir()), [])
            barrier.wait()
            lines = ["drive: display 1280x720 renderer=gl adapter=llvmpipe", "DRIVE OK"]
            if "--scene=host" not in command:
                lines.append("drive: template=true")
            if "--scene=menu" in command:
                lines.append(warning)
            process = mock.Mock(returncode=0)
            process.communicate.return_value = ("\n".join(lines), None)
            return process

        with (
            tempfile.TemporaryDirectory() as folder,
            mock.patch.object(dev.shutil, "which", return_value="xvfb-run"),
            mock.patch.object(subprocess, "Popen", side_effect=launch) as start,
            mock.patch.object(os, "killpg"),
            mock.patch.object(dev, "report_outcomes") as compare,
            redirect_stdout(io.StringIO()) as output,
        ):
            shots = Path(folder) / "shots"
            shots.mkdir()
            with self.assertRaises(dev.DevError) as failed:
                dev.run_drives(["game"], shots, 2, exported=True)
            self.assertIn("host king", str(failed.exception))
            self.assertIn("menu tour", str(failed.exception))
            self.assertIn(warning, output.getvalue())
            self.assertEqual(output.getvalue().count("## "), 12)
            self.assertEqual(len(list((shots / "logs").glob("*.log"))), 12)
            compare.assert_called_once()
            self.assertEqual(compare.call_args.args[0].count("DRIVE OK"), 12)
            calls = start.call_args_list
            self.assertEqual(len({call.args[0][2] for call in calls}), 12)
            for key in ("MESA_SHADER_CACHE_DIR", "XDG_DATA_HOME"):
                self.assertEqual(len({call.kwargs["env"][key] for call in calls}), 12)

    def test_timed_out_drive_keeps_its_output_and_kills_the_group(self):
        process = mock.Mock(pid=123)
        process.communicate.side_effect = [
            subprocess.TimeoutExpired("game", 300),
            ("last frame before timeout", None),
        ]
        with (
            tempfile.TemporaryDirectory() as folder,
            mock.patch.object(dev.shutil, "which", return_value="xvfb-run"),
            mock.patch.object(subprocess, "Popen", return_value=process),
            mock.patch.object(os, "killpg") as kill,
            redirect_stdout(io.StringIO()) as output,
        ):
            shots = Path(folder)
            with self.assertRaisesRegex(dev.DevError, "timed out"):
                dev.run_drives(["game"], shots, 1, only="play:open")
            kill.assert_called_with(123, dev.signal.SIGKILL)
            self.assertEqual(process.communicate.call_args_list[0], mock.call(timeout=300))
            self.assertIn("last frame before timeout", output.getvalue())
            self.assertEqual(
                (shots / "logs/play-open-pointer.log").read_text(), "last frame before timeout"
            )

    def test_signal_to_verify_alone_stops_nested_sessions(self):
        # The engine ignores TERM and holds stdout open until it dies.
        engine = """
import signal, time
signal.signal(signal.SIGTERM, signal.SIG_IGN)
print("ready", flush=True)
time.sleep(10)
"""
        runner = """
import dev, sys
dev.install_handlers()
with dev.ThreadPoolExecutor(max_workers=1) as pool:
    pool.submit(dev.run_group, [sys.executable, "-c", *sys.argv[1:]],
                coordinator=len(sys.argv) > 2).result()
"""
        for sig in (signal.SIGINT, signal.SIGTERM):
            with self.subTest(sig=sig), subprocess.Popen(
                [sys.executable, "-c", runner, runner, engine],
                cwd=Path(dev.__file__).parent,
                stdout=subprocess.PIPE,
            ) as process:
                self.assertTrue(select.select([process.stdout], [], [], 5)[0])
                self.assertEqual(process.stdout.readline(), b"ready\n")
                process.send_signal(sig)
                self.assertEqual(process.wait(timeout=3), 128 + sig)
                self.assertTrue(select.select([process.stdout], [], [], 2)[0])
                self.assertEqual(process.stdout.read(1), b"")

    def test_verify_refills_light_stage_slot_while_long_shards_run(self):
        # Three long shards and lint start first. Only lint can free a slot
        # for the fourth shard, which must join the three still running.
        first = threading.Barrier(4, timeout=5)
        refill = threading.Barrier(4, timeout=5)
        lock = threading.Lock()
        active = set()
        waves = []
        peak = 0

        def work(name):
            nonlocal peak
            imported.assert_called_once_with("godot")
            with lock:
                active.add(name)
                peak = max(peak, len(active))
            try:
                if name in ("1", "2", "3", "lint"):
                    first.wait()
                    if name != "lint":
                        refill.wait()
                elif name == "4":
                    refill.wait()
            finally:
                with lock:
                    waves.append(active.copy())
                    active.remove(name)

        def run(command, **kwargs):
            name = command[1] if command[0] == "just" else command[2]
            if name == "check":
                self.assertIn("--skip-import", command)
            work(name)
            return subprocess.CompletedProcess(command, int(name == "lint"), f"{name} output")

        def shard(engine, project, folder, files):
            work(folder.name)
            folder.mkdir()
            xml = "".join(
                f'<testsuite package="tests" name="{Path(path).stem}" tests="1">'
                '<testcase/></testsuite>' for path in files
            )
            (folder / "results.xml").write_text(f"<testsuites>{xml}</testsuites>")
            return 0

        with tempfile.TemporaryDirectory() as scratch:
            root = Path(scratch)
            (root / "tests").mkdir()
            (root / "build").mkdir()
            times = {}
            for i in range(21):
                path = f"tests/{i}_test.gd"
                (root / path).touch()
                times[path] = 20 if i < 3 else 3
            (root / "build/suite-times.json").write_text(json.dumps(times))
            with (
                mock.patch.object(dev, "ROOT", root),
                mock.patch.object(dev, "check_engine", return_value=("godot", "version")),
                mock.patch.object(dev, "import_project") as imported,
                mock.patch.object(dev, "cpu_count", return_value=2),
                mock.patch.object(dev, "run_group", side_effect=run),
                mock.patch.object(dev, "run_shard", side_effect=shard),
                mock.patch.object(sys, "argv", ["dev.py", "verify"]),
                mock.patch.dict(os.environ, TEST_JOBS="4"),
                redirect_stdout(io.StringIO()) as output,
                redirect_stderr(io.StringIO()) as errors,
            ):
                self.assertEqual(dev.main(), 1)
            self.assertEqual(peak, 4)
            self.assertEqual(waves[0], {"1", "2", "3", "lint"})
            self.assertEqual(waves[1], {"1", "2", "3", "4"})
            self.assertIn("failed stages: lint", errors.getvalue())
            self.assertIn("21 tests, 21 suites, 12 shards", output.getvalue())
            for name in ("lint", "check", "check-typing", "test-tools", "isolation"):
                self.assertIn(f"## {name}\n{name} output", output.getvalue())
