# SPDX-License-Identifier: MPL-2.0
"""Tests for tools/dev.py. Standard library only. Run by `just test-tools`.

Every destructive case works on a temporary directory that stands in for
the repository. Nothing here deletes inside the real checkout.
"""

from __future__ import annotations

import os
import signal
import struct
import subprocess
import sys
import tempfile
import time
import unittest
import zipfile
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

import dev  # noqa: E402

IMPORT_NOISE = [
    "WARNING: 507 ObjectDB instances were leaked at exit (run with `--verbose` for details).",
    "   at: cleanup (core/object/object.cpp:2536)",
    "ERROR: 224 resources still in use at exit (run with --verbose for details).",
    "   at: clear (core/io/resource.cpp:822)",
    "ERROR: Pages in use exist at exit in PagedAllocator: N12VariantPools12BucketMediumE",
    "   at: ~PagedAllocator (./core/templates/paged_allocator.h:170)",
    "ERROR: Pages in use exist at exit in PagedAllocator: N12VariantPools11BucketSmallE",
    "   at: ~PagedAllocator (./core/templates/paged_allocator.h:170)",
    "ERROR: 10 RID allocations of type 'PN13RendererDummy14TextureStorage12DummyTextureE' "
    "were leaked at exit.",
]


class HostKitTest(unittest.TestCase):
    def test_kit_preserves_paths_and_excludes_host_settings_and_local_files(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(["git", "init", "-q"], cwd=root, check=True)
            for name in ("examples/a file.gd", "addons/dealtales/game.gd", "project.godot",
                         "addons/gdUnit4/test.gd", "LICENSE", "tests/test.gd"):
                (root / name).parent.mkdir(parents=True, exist_ok=True)
                (root / name).write_text("fixture", encoding="utf-8")
            subprocess.run(["git", "add", "."], cwd=root, check=True)
            (root / "examples/save.json").touch()
            archive = root / "my novel.zip"
            dev.write_host_kit(root, archive)
            with zipfile.ZipFile(archive) as kit:
                self.assertCountEqual(kit.namelist(), [
                    "examples/a file.gd", "addons/dealtales/game.gd", "DealTales-notes/LICENSE"
                ])
            with self.assertRaisesRegex(dev.DevError, "exists"):
                dev.write_host_kit(root, archive)
            (root / "examples/a file.gd").unlink()
            with self.assertRaisesRegex(dev.DevError, "Missing"):
                dev.write_host_kit(root, root / "missing.zip")


class ExitNoiseTest(unittest.TestCase):
    def test_known_editor_exit_lines_are_removed(self) -> None:
        lines = ["Godot Engine v4.7.2", *IMPORT_NOISE, "import done"]
        self.assertEqual(dev.strip_editor_exit_noise(lines), ["Godot Engine v4.7.2", "import done"])

    def test_a_project_leak_line_survives(self) -> None:
        for line in (
            "ERROR: LessonSession leaked at exit",
            "ERROR: 3 LessonSession objects leaked at exit.",
            "WARNING: ObjectDB instances leaked at exit",
            "SCRIPT ERROR: resources still in use at exit in lesson_session.gd",
            "ERROR: Pages in use exist at exit in PagedAllocator",
            "ERROR: something else still in use at exit (run with --verbose for details).",
        ):
            with self.subTest(line=line):
                self.assertEqual(dev.strip_editor_exit_noise([line]), [line])
                self.assertTrue(dev.diagnostics([line]))

    def test_a_location_line_is_dropped_only_after_known_noise(self) -> None:
        lines = [
            "ERROR: Condition failed",
            "   at: cleanup (core/object/object.cpp:2536)",
            IMPORT_NOISE[0],
            IMPORT_NOISE[1],
            "   at: cleanup (core/object/object.cpp:2536)",
        ]
        self.assertEqual(
            dev.strip_editor_exit_noise(lines),
            [
                "ERROR: Condition failed",
                "   at: cleanup (core/object/object.cpp:2536)",
                "   at: cleanup (core/object/object.cpp:2536)",
            ],
        )

    def test_a_script_location_after_noise_is_kept(self) -> None:
        lines = [IMPORT_NOISE[0], "   at: _ready (res://addons/dealtales/lesson/lesson_session.gd:10)"]
        self.assertEqual(dev.strip_editor_exit_noise(lines), [lines[1]])

    def test_unfiltered_noise_counts_as_diagnostics(self) -> None:
        self.assertEqual(len(dev.diagnostics(IMPORT_NOISE)), 5)
        self.assertEqual(dev.diagnostics(dev.strip_editor_exit_noise(IMPORT_NOISE)), [])

    def test_only_editor_runs_ask_for_the_filter(self) -> None:
        self.assertTrue(dev.is_editor_run(["--import"]))
        self.assertTrue(dev.is_editor_run(["--export-release", "Linux", "out"]))
        self.assertFalse(dev.is_editor_run(["--script", "res://tools/check.gd"]))
        self.assertFalse(dev.is_editor_run(["--script", "res://isolation_smoke.gd"]))


def write_report(directory: Path, body: str) -> None:
    target = directory / "report_1"
    target.mkdir(parents=True)
    (target / "results.xml").write_text(
        f'<?xml version="1.0" encoding="UTF-8" ?>\n{body}\n', encoding="utf-8"
    )


def suite(tests: int, failures: int = 0, errors: int = 0, skipped: int = 0, cases: int = -1) -> str:
    count = tests if cases < 0 else cases
    inner = "".join(f'<testcase name="t{index}" classname="s"></testcase>' for index in range(count))
    return (
        f'<testsuite name="s" tests="{tests}" failures="{failures}" errors="{errors}" '
        f'skipped="{skipped}">{inner}</testsuite>'
    )


def suites(*items: str) -> str:
    return f'<testsuites name="report_1">{"".join(items)}</testsuites>'


class TestReportTest(unittest.TestCase):
    def setUp(self) -> None:
        self.scratch = tempfile.TemporaryDirectory()
        self.directory = Path(self.scratch.name)

    def tearDown(self) -> None:
        self.scratch.cleanup()

    def test_a_missing_report_fails(self) -> None:
        with self.assertRaisesRegex(dev.DevError, "no results.xml"):
            dev.summarize_reports(self.directory)

    def test_an_empty_report_fails(self) -> None:
        write_report(self.directory, suites())
        with self.assertRaisesRegex(dev.DevError, "no test ran"):
            dev.summarize_reports(self.directory)

    def test_an_unreadable_report_fails(self) -> None:
        write_report(self.directory, "<testsuites><testsuite")
        with self.assertRaisesRegex(dev.DevError, "cannot be read"):
            dev.summarize_reports(self.directory)

    def test_an_all_skipped_report_fails(self) -> None:
        write_report(self.directory, suites(suite(4, skipped=4)))
        with self.assertRaisesRegex(dev.DevError, "no test ran"):
            dev.summarize_reports(self.directory)

    def test_a_failed_report_fails(self) -> None:
        write_report(self.directory, suites(suite(3, failures=1), suite(2)))
        with self.assertRaisesRegex(dev.DevError, "failed tests"):
            dev.summarize_reports(self.directory)

    def test_an_errored_report_fails(self) -> None:
        write_report(self.directory, suites(suite(3, errors=1)))
        with self.assertRaisesRegex(dev.DevError, "failed tests"):
            dev.summarize_reports(self.directory)

    def test_counters_that_disagree_with_the_cases_fail(self) -> None:
        write_report(self.directory, suites(suite(5, cases=2)))
        with self.assertRaisesRegex(dev.DevError, "inconsistent"):
            dev.summarize_reports(self.directory)

    def test_more_skipped_than_tests_is_inconsistent(self) -> None:
        write_report(self.directory, suites(suite(2, skipped=3)))
        with self.assertRaisesRegex(dev.DevError, "inconsistent"):
            dev.summarize_reports(self.directory)

    def test_a_counter_that_is_not_a_number_is_inconsistent(self) -> None:
        write_report(self.directory, suites(suite(2).replace('tests="2"', 'tests="two"')))
        with self.assertRaisesRegex(dev.DevError, "inconsistent"):
            dev.summarize_reports(self.directory)

    def test_a_passing_report_is_summed(self) -> None:
        write_report(self.directory, suites(suite(3), suite(4, skipped=1)))
        totals = dev.summarize_reports(self.directory)
        self.assertEqual(totals["tests"], 7)
        self.assertEqual(totals["skipped"], 1)
        self.assertEqual(totals["ran"], 6)
        self.assertEqual(totals["failures"], 0)


class OutputDirectoryTest(unittest.TestCase):
    """The guard in front of every recursive delete."""

    def setUp(self) -> None:
        self.scratch = tempfile.TemporaryDirectory()
        base = Path(self.scratch.name).resolve()
        self.root = base / "repo"
        (self.root / ".git").mkdir(parents=True)
        (self.root / "build").mkdir()
        (self.root / "addons").mkdir()
        (self.root / "keep.txt").write_text("keep", encoding="utf-8")
        self.outside = base / "outside"
        self.outside.mkdir()
        (self.outside / "precious.txt").write_text("precious", encoding="utf-8")

    def tearDown(self) -> None:
        self.scratch.cleanup()

    def assert_refused(self, directory: Path) -> None:
        with self.assertRaises(dev.DevError):
            dev.prepare_output(directory, root=self.root)
        self.assertTrue((self.root / ".git").is_dir())
        self.assertTrue((self.root / "keep.txt").is_file())
        self.assertTrue((self.root / "addons").is_dir())
        self.assertTrue((self.outside / "precious.txt").is_file())

    def test_the_repository_root_is_refused(self) -> None:
        self.assert_refused(self.root)
        self.assert_refused(self.root / "build" / "..")
        self.assert_refused(self.root / ".")

    def test_an_ancestor_of_the_repository_is_refused(self) -> None:
        self.assert_refused(self.root.parent)
        self.assert_refused(Path("/"))

    def test_the_build_root_itself_is_refused(self) -> None:
        self.assert_refused(self.root / "build")

    def test_other_repository_folders_are_refused(self) -> None:
        self.assert_refused(self.root / "addons")
        self.assert_refused(self.root / ".git")
        self.assert_refused(self.root / "build" / ".." / "addons")

    def test_a_path_outside_the_repository_is_refused(self) -> None:
        self.assert_refused(self.outside)
        self.assert_refused(self.outside / "new")

    def test_a_symlink_at_the_output_path_is_refused(self) -> None:
        link = self.root / "build" / "shots"
        link.symlink_to(self.outside, target_is_directory=True)
        self.assert_refused(link)
        self.assertTrue(link.is_symlink())

    def test_a_symlink_inside_build_that_leaves_it_is_refused(self) -> None:
        link = self.root / "build" / "elsewhere"
        link.symlink_to(self.outside, target_is_directory=True)
        self.assert_refused(link / "shots")

    def test_a_symlinked_build_root_is_refused(self) -> None:
        (self.root / "build").rmdir()
        (self.root / "build").symlink_to(self.outside, target_is_directory=True)
        self.assert_refused(self.root / "build" / "shots")

    def test_a_relative_path_is_read_from_the_working_directory(self) -> None:
        previous = Path.cwd()
        os.chdir(self.root)
        try:
            self.assert_refused(Path("."))
            self.assert_refused(Path(".."))
            made = dev.prepare_output(Path("build/shots"), root=self.root)
        finally:
            os.chdir(previous)
        self.assertEqual(made, self.root / "build" / "shots")

    def test_a_folder_under_build_is_emptied_and_recreated(self) -> None:
        target = self.root / "build" / "screenshots"
        target.mkdir()
        (target / "old.png").write_text("old", encoding="utf-8")
        made = dev.prepare_output(target, root=self.root)
        self.assertEqual(made, target)
        self.assertTrue(target.is_dir())
        self.assertEqual(list(target.iterdir()), [])
        self.assertTrue((self.root / "build" / ".gdignore").is_file())
        self.assertTrue((self.root / "keep.txt").is_file())

    def test_a_nested_new_folder_under_build_is_created(self) -> None:
        made = dev.prepare_output(self.root / "build" / "linux" / "shots", root=self.root)
        self.assertTrue(made.is_dir())


class AddonTreeTest(unittest.TestCase):
    def setUp(self) -> None:
        self.scratch = tempfile.TemporaryDirectory()
        self.target = Path(self.scratch.name) / "addon"
        (self.target / "editor").mkdir(parents=True)
        (self.target / "plugin.gd").write_text("extends Node\n", encoding="utf-8")
        (self.target / "LICENSE").write_text("MIT\n", encoding="utf-8")
        (self.target / "icon.svg.import").write_text("[remap]\n", encoding="utf-8")
        (self.target / "editor" / "layout_cache.json").write_text("{}\n", encoding="utf-8")
        self.generated = ["editor/layout_cache.json"]
        dev.write_marker(self.target, "abc123", self.generated)

    def tearDown(self) -> None:
        self.scratch.cleanup()

    def test_a_fresh_install_has_no_drift(self) -> None:
        self.assertEqual(dev.addon_problem(self.target, "abc123"), "")

    def test_generated_and_import_files_may_change(self) -> None:
        (self.target / "editor" / "layout_cache.json").write_text('{"a": 1}\n', encoding="utf-8")
        (self.target / "icon.svg.import").write_text("[remap]\nx=1\n", encoding="utf-8")
        (self.target / "plugin.gd.uid").write_text("uid://new\n", encoding="utf-8")
        self.assertEqual(dev.addon_problem(self.target, "abc123"), "")

    def test_an_edited_file_is_drift(self) -> None:
        (self.target / "plugin.gd").write_text("extends Node\n# patched\n", encoding="utf-8")
        self.assertIn("plugin.gd", dev.addon_problem(self.target, "abc123"))

    def test_a_deleted_file_is_drift(self) -> None:
        (self.target / "LICENSE").unlink()
        self.assertIn("LICENSE", dev.addon_problem(self.target, "abc123"))

    def test_another_commit_is_a_problem(self) -> None:
        self.assertIn("abc123", dev.addon_problem(self.target, "def456"))

    def test_a_missing_or_old_style_marker_is_a_problem(self) -> None:
        (self.target / dev.PIN_MARKER).write_text("abc123\n", encoding="utf-8")
        self.assertNotEqual(dev.addon_problem(self.target, "abc123"), "")
        (self.target / dev.PIN_MARKER).unlink()
        self.assertNotEqual(dev.addon_problem(self.target, "abc123"), "")

    def test_a_missing_folder_is_a_problem(self) -> None:
        self.assertNotEqual(dev.addon_problem(self.target / "nowhere", "abc123"), "")


def outcome(card: str, method: str, recipient: str, deltas: str = "[0, 0, 13, 0]") -> str:
    return (
        f"drive: outcome card={card} input={method} recipient={recipient} "
        f'deltas={deltas} cues=[&"hearts.last_club/trick1/queen_taken"]'
    )


class DriveOutcomeTest(unittest.TestCase):
    """Each club is played by pointer and by keyboard with one outcome."""

    def setUp(self) -> None:
        self.lines = [
            "drive: scene=lesson route=king input=pointer",
            outcome("KC", "pointer", "learner"),
            outcome("5C", "pointer", "william", "[13, 0, 0, 0]"),
            outcome("5C", "keyboard", "william", "[13, 0, 0, 0]"),
            outcome("KC", "keyboard", "learner"),
            outcome("KC", "pointer", "learner"),
        ]

    def test_matching_outcomes_pass(self) -> None:
        self.assertEqual(sorted(dev.compare_outcomes(self.lines)), ["5C", "KC"])

    def test_a_club_never_played_by_keyboard_fails(self) -> None:
        del self.lines[4]
        with self.assertRaisesRegex(dev.DevError, "KC was not played by keyboard"):
            dev.compare_outcomes(self.lines)

    def test_a_club_never_played_fails(self) -> None:
        lines = [line for line in self.lines if "card=5C" not in line]
        with self.assertRaisesRegex(dev.DevError, "5C was not played by"):
            dev.compare_outcomes(lines)

    def test_a_different_recipient_by_another_method_fails(self) -> None:
        self.lines[4] = outcome("KC", "keyboard", "william")
        with self.assertRaisesRegex(dev.DevError, "KC ended differently"):
            dev.compare_outcomes(self.lines)

    def test_different_deltas_or_cues_fail(self) -> None:
        self.lines[3] = outcome("5C", "keyboard", "william", "[7, 0, 0, 0]")
        with self.assertRaisesRegex(dev.DevError, "5C ended differently"):
            dev.compare_outcomes(self.lines)
        self.lines[3] = outcome("5C", "keyboard", "william", "[13, 0, 0, 0]").replace(
            "cues=[", "cues=[&\"extra\", "
        )
        with self.assertRaisesRegex(dev.DevError, "5C ended differently"):
            dev.compare_outcomes(self.lines)

    def test_the_configured_drives_cover_both_methods(self) -> None:
        methods = {method for _scene, _route, method in dev.DRIVES}
        self.assertEqual(methods, {"pointer", "keyboard"})


def hand_outcome(route: str, totals: str = "[6, 3, 4, 13]", runner: str = "same") -> str:
    return (
        f"  drive: hand outcome route={route} seed=11 plays=45cf2411eb198850 "
        f'totals={totals} cues=[&"hearts.seed.11/hand1/trick7/queen_taken"] runner={runner}'
    )


class HandOutcomeTest(unittest.TestCase):
    """V04/V05: the full-hand runs must finish, agree with the headless
    runner, and end the same with hands open and concealed."""

    def setUp(self) -> None:
        routes = dev.HAND_ROUTES + dev.TEACH_ROUTES
        self.lines = ["noise", *(hand_outcome(route) for route in routes)]

    def test_matching_outcomes_pass(self) -> None:
        self.assertEqual(
            sorted(dev.compare_hand_outcomes(self.lines)),
            sorted(dev.HAND_ROUTES + dev.TEACH_ROUTES),
        )

    def test_a_route_that_never_finished_fails(self) -> None:
        for route in dev.HAND_ROUTES + dev.TEACH_ROUTES:
            lines = [line for line in self.lines if f"route={route} " not in line]
            with self.assertRaisesRegex(dev.DevError, f"the {route} hand was not played"):
                dev.compare_hand_outcomes(lines)

    def test_a_result_that_differs_from_the_runner_fails(self) -> None:
        self.lines[3] = hand_outcome("moon", runner="DIFFERENT")
        with self.assertRaisesRegex(dev.DevError, "moon hand differs from the headless runner"):
            dev.compare_hand_outcomes(self.lines)

    def test_open_and_concealed_must_end_the_same(self) -> None:
        self.lines[2] = hand_outcome("concealed", "[6, 3, 5, 12]")
        with self.assertRaisesRegex(dev.DevError, "differently with hands open and concealed"):
            dev.compare_hand_outcomes(self.lines)

    def test_the_talking_table_must_end_the_same_open_and_concealed(self) -> None:
        self.lines = [line for line in self.lines if "route=teach-concealed " not in line]
        self.lines.append(hand_outcome("teach-concealed", "[6, 3, 5, 12]"))
        with self.assertRaisesRegex(dev.DevError, "talking table ended differently"):
            dev.compare_hand_outcomes(self.lines)

    def test_one_route_ending_two_ways_fails(self) -> None:
        self.lines.append(hand_outcome("open", "[0, 0, 0, 26]"))
        with self.assertRaisesRegex(dev.DevError, "open hand ended two ways"):
            dev.compare_hand_outcomes(self.lines)

    def test_the_drives_play_every_hand_route_and_the_menu(self) -> None:
        routes = {route for scene, route, _method in dev.DRIVES if scene == "play"}
        self.assertEqual(routes, set(dev.HAND_ROUTES))
        self.assertIn("menu", {scene for scene, _route, _method in dev.DRIVES})
        methods = {method for scene, _route, method in dev.DRIVES if scene == "play"}
        self.assertEqual(methods, {"pointer", "keyboard"})

    def test_the_drives_play_the_talking_table_and_the_host_story(self) -> None:
        printed = {
            f"{scene}-{route}" for scene, route, _method in dev.DRIVES if scene in ("teach", "story")
        }
        self.assertEqual(printed, set(dev.TEACH_ROUTES))
        methods = {method for scene, _route, method in dev.DRIVES if scene == "teach"}
        self.assertEqual(methods, {"pointer", "keyboard"})

    def test_one_run_can_be_chosen_by_scene_or_by_route(self) -> None:
        self.assertEqual(dev.chosen_drives(""), dev.DRIVES)
        self.assertEqual(dev.chosen_drives("play:moon"), [("play", "moon", "keyboard")])
        self.assertEqual(len(dev.chosen_drives("play")), len(dev.HAND_ROUTES))
        with self.assertRaisesRegex(dev.DevError, "no scripted run is named play:nothing"):
            dev.chosen_drives("play:nothing")

    def test_every_driver_script_is_staged_for_the_export(self) -> None:
        on_disk = {path.name for path in dev.DRIVE_FOLDER.glob("*.gd")} - {"drive.gd"}
        self.assertEqual(set(dev.DRIVE_SCRIPTS), on_disk)


SCENE_RUN = [
    "ERROR: The remote port number must be between 1 and 65535 (inclusive).",
    "   at: connect_to_host (core/io/stream_peer_tcp.cpp:69)",
    "ERROR: Remote Debugger: Unable to connect to host '127.0.0.1:0'.",
    "   at: create_tcp (core/debugger/remote_debugger_peer.cpp:247)",
    "Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org",
    "OpenGL API 4.6 (Core Profile) Mesa - Compatibility - Using Device: Mesa - llvmpipe",
    "  res://tests/examples/hand_scene_test.gd > test_a_full_hand PASSED 2s 125ms",
    "Overall Summary: 87 test cases | 0 errors | 0 failures | 0 flaky | 0 skipped | 0 orphans |",
    "Exit code: 0",
]


class SceneTestDiagnosticsTest(unittest.TestCase):
    """`just test-scenes` fails on engine output the test report cannot see."""

    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.reports = Path(self.temporary.name)

    def check(self, returncode: int, extra: list[str]) -> None:
        dev.check_scene_tests(returncode, SCENE_RUN + extra, self.reports)

    def test_a_clean_run_passes_and_keeps_the_whole_log(self) -> None:
        self.check(0, [])
        kept = (self.reports / dev.SCENE_TEST_LOG).read_text(encoding="utf-8").splitlines()
        self.assertEqual(kept, SCENE_RUN)

    def test_exit_zero_with_an_engine_error_fails(self) -> None:
        error = "ERROR: Condition \"!is_inside_tree()\" is true. Returning: Transform2D()"
        with self.assertRaisesRegex(dev.DevError, "1 problems"):
            self.check(0, [error, "   at: get_global_transform (scene/main/canvas_item.cpp:497)"])
        self.assertEqual(dev.scene_test_problems(0, SCENE_RUN + [error]), [error])

    def test_exit_zero_with_a_script_error_fails(self) -> None:
        with self.assertRaises(dev.DevError):
            self.check(0, ["SCRIPT ERROR: Invalid call. Nonexistent function 'nope' in base 'Nil'."])

    def test_exit_zero_with_a_warning_fails(self) -> None:
        with self.assertRaises(dev.DevError):
            self.check(0, ["WARNING: Node 'Trick' was modified from inside an instance."])

    def test_exit_zero_with_a_leak_report_fails(self) -> None:
        for leak in IMPORT_NOISE[::2]:
            with self.subTest(leak=leak), self.assertRaises(dev.DevError):
                self.check(0, [leak])
        with self.assertRaises(dev.DevError):
            self.check(0, ["WARNING: 3 orphan nodes were detected in the test suite."])

    def test_a_suite_that_leaves_nodes_behind_is_named(self) -> None:
        run = [
            "Run Test Suite: res://tests/a_test.gd",
            "  Statistics: 3 test cases | 0 errors | 0 failures | 0 flaky | 0 skipped | 0 orphans |",
            "Run Test Suite: res://tests/b_test.gd",
            "  Statistics: 2 test cases | 0 errors | 0 failures | 0 flaky | 0 skipped | 14 orphans |",
            "Overall Summary: 5 test cases | 0 errors | 0 failures | 0 flaky | 14 orphans |",
        ]
        named = "res://tests/b_test.gd left 14 orphan nodes"
        self.assertEqual(dev.failure_lines(run), [named])
        self.assertEqual(dev.scene_test_problems(0, run), [named])

    def test_a_failed_test_and_a_nonzero_exit_fail(self) -> None:
        failed = "  res://tests/examples/hand_scene_test.gd > test_a_full_hand FAILED 2s"
        self.assertEqual(dev.scene_test_problems(0, SCENE_RUN + [failed]), [failed.strip()])
        self.assertEqual(
            dev.scene_test_problems(100, SCENE_RUN), ["the engine exited with code 100"]
        )

    def test_the_failing_log_is_kept_too(self) -> None:
        with self.assertRaisesRegex(dev.DevError, dev.SCENE_TEST_LOG):
            self.check(0, ["WARNING: something"])
        log = (self.reports / dev.SCENE_TEST_LOG).read_text(encoding="utf-8")
        self.assertIn("WARNING: something", log)

    def test_only_the_exact_debugger_lines_are_allowed(self) -> None:
        self.assertEqual(dev.scene_test_problems(0, SCENE_RUN), [])
        near = "ERROR: Remote Debugger: Unable to connect to host '127.0.0.1:6007'."
        self.assertEqual(dev.scene_test_problems(0, [near]), [near])
        prefixed = "x " + SCENE_RUN[0]
        self.assertEqual(dev.scene_test_problems(0, [prefixed]), [prefixed])


class ShardTest(unittest.TestCase):
    """Suites dealt out over several engines: each once, none lost."""

    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.folder = Path(temporary.name)
        for index in range(7):
            (self.folder / f"s{index}_test.gd").write_text("x" * (index + 1), encoding="utf-8")

    def test_every_suite_is_dealt_once_with_the_largest_apart(self) -> None:
        suites = dev.find_suites(self.folder)
        shards = dev.deal_suites(suites, 3)
        self.assertEqual([len(shard) for shard in shards], [3, 2, 2])
        self.assertEqual(sorted(sum(shards, [])), suites)
        self.assertEqual([shard[0].name[:2] for shard in shards], ["s6", "s5", "s4"])

    def test_no_shard_is_empty(self) -> None:
        suites = dev.find_suites(self.folder)
        self.assertEqual(len(dev.deal_suites(suites, 50)), 7)
        self.assertEqual(len(dev.deal_suites(suites, 0)), 1)

    def test_a_folder_without_suites_fails(self) -> None:
        with self.assertRaisesRegex(dev.DevError, "no test suite"):
            dev.find_suites(self.folder / "nothing")

    def test_a_suite_that_never_reported_fails(self) -> None:
        suites = dev.find_suites(self.folder)
        dev.check_every_suite_ran(suites, {"suites": 7})
        with self.assertRaisesRegex(dev.DevError, "7 suites were started and 6 reported"):
            dev.check_every_suite_ran(suites, {"suites": 6})

    def test_every_run_gets_a_user_folder_of_its_own(self) -> None:
        command = [sys.executable, "-c", "import os; print(os.environ['XDG_DATA_HOME'])"]
        seen = {dev.run_alone(command, "probe", 30)[1][0] for _ in range(2)}
        self.assertEqual(len(seen), 2)
        self.assertNotIn(os.environ.get("XDG_DATA_HOME", ""), seen)

    def test_an_interrupt_leaves_no_engine_behind(self) -> None:
        note = self.folder / "pid"
        engine = f"import os, time; open({str(note)!r}, 'w').write(str(os.getpid())); time.sleep(60)"
        runner = (
            f"import signal, sys; sys.path.insert(0, {str(Path(dev.__file__).parent)!r})\n"
            "import dev\n"
            "signal.signal(signal.SIGINT, dev.on_interrupt)\n"
            f"dev.run_alone([sys.executable, '-c', {engine!r}], 'probe', 60)"
        )
        started = subprocess.Popen([sys.executable, "-c", runner], stderr=subprocess.DEVNULL)
        until = time.monotonic() + 20
        while time.monotonic() < until and not (note.exists() and note.read_text()):
            time.sleep(0.05)
        pid = int(note.read_text())
        started.send_signal(signal.SIGINT)
        self.assertNotEqual(started.wait(20), 0)
        while time.monotonic() < until and Path(f"/proc/{pid}/cmdline").exists():
            time.sleep(0.05)
        self.assertFalse(Path(f"/proc/{pid}/cmdline").exists())


def display(size: str = "1280x720") -> str:
    return f"drive: display {size} renderer=gl_compatibility adapter=llvmpipe (LLVM 23.1.6, 256 bits)"


class DisplayRecordTest(unittest.TestCase):
    """Every scripted run reports the display it was drawn on, once."""

    def test_one_record_is_returned(self) -> None:
        lines = ["drive: scene=play route=open input=pointer", "  " + display(), "DRIVE OK"]
        self.assertEqual(dev.display_record(lines), display())

    def test_a_run_without_a_record_fails(self) -> None:
        with self.assertRaisesRegex(dev.DevError, "found 0"):
            dev.display_record(["drive: scene=play route=open input=pointer", "DRIVE OK"])

    def test_two_records_fail(self) -> None:
        with self.assertRaisesRegex(dev.DevError, "found 2"):
            dev.display_record([display(), display()])

    def test_another_resolution_fails(self) -> None:
        with self.assertRaisesRegex(dev.DevError, "1280x720"):
            dev.display_record([display("1024x768")])

    def test_a_record_without_a_renderer_does_not_count(self) -> None:
        with self.assertRaisesRegex(dev.DevError, "found 0"):
            dev.display_record(["drive: display 1280x720 renderer= adapter="])

    def test_the_virtual_display_is_the_size_the_record_must_name(self) -> None:
        self.assertEqual(dev.DISPLAY_SIZE, "1280x720")


class TemplatesPinTest(unittest.TestCase):
    """Installed export templates count only with a record of the pinned archive."""

    SPEC = {"files": ["linux_release.x86_64", "version.txt"], "sha512": "a" * 128}

    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.target = Path(self.temporary.name)
        for name in self.SPEC["files"]:
            (self.target / name).write_text("template", encoding="utf-8")
        self.marker = self.target / dev.PIN_MARKER

    def test_a_record_of_the_pinned_archive_is_accepted(self) -> None:
        self.marker.write_text("a" * 128 + "\n", encoding="utf-8")
        self.assertEqual(dev.templates_state(self.target, self.SPEC), "pinned")

    def test_a_missing_record_is_a_cache_miss(self) -> None:
        self.assertNotEqual(dev.templates_state(self.target, self.SPEC), "pinned")
        self.assertIn("no record", dev.templates_state(self.target, self.SPEC))

    def test_an_empty_record_is_a_cache_miss(self) -> None:
        for text in ("", "\n", "   \n"):
            self.marker.write_text(text, encoding="utf-8")
            with self.subTest(text=text):
                self.assertIn("no record", dev.templates_state(self.target, self.SPEC))

    def test_a_record_of_another_archive_is_a_cache_miss(self) -> None:
        self.marker.write_text("b" * 128 + "\n", encoding="utf-8")
        self.assertIn("another archive", dev.templates_state(self.target, self.SPEC))

    def test_a_missing_template_is_a_cache_miss_whatever_the_record(self) -> None:
        self.marker.write_text("a" * 128 + "\n", encoding="utf-8")
        (self.target / "version.txt").unlink()
        self.assertEqual(dev.templates_state(self.target, self.SPEC), "incomplete")


class TypingProbeTest(unittest.TestCase):
    """V02: the three probe runs, judged from output the pinned engine printed."""

    LOADED_THIRD = (0, [f"typing probe: loaded {dev.THIRD_PARTY_PROBE}"])
    LOADED_OWNED = (0, [f"typing probe: loaded {dev.OWNED_PROBE}"])
    REJECTED_OWNED = (
        1,
        [
            f"typing probe: rejected {dev.OWNED_PROBE}",
            'SCRIPT ERROR: Parse Error: Parameter "value" has no static type. '
            "(Warning treated as error.)",
            f'ERROR: Failed to load script "{dev.OWNED_PROBE}" with error "Parse error".',
        ],
    )

    def test_the_expected_three_runs_pass(self) -> None:
        problems = dev.typing_probe_problems(
            self.LOADED_THIRD, self.REJECTED_OWNED, self.LOADED_OWNED
        )
        self.assertEqual(problems, [])

    def test_an_accepted_untyped_declaration_fails(self) -> None:
        problems = dev.typing_probe_problems(
            self.LOADED_THIRD, self.LOADED_OWNED, self.LOADED_OWNED
        )
        self.assertEqual(
            problems, ["an untyped declaration under addons/dealtales was accepted"]
        )

    def test_a_rejection_for_another_reason_fails(self) -> None:
        other = (1, [f"typing probe: rejected {dev.OWNED_PROBE}", "SCRIPT ERROR: Parse Error: x"])
        problems = dev.typing_probe_problems(self.LOADED_THIRD, other, self.LOADED_OWNED)
        self.assertEqual(problems, ["the untyped declaration failed for some other reason"])

    def test_a_checked_third_party_add_on_fails(self) -> None:
        rejected = (
            1,
            [
                f"typing probe: rejected {dev.THIRD_PARTY_PROBE}",
                'SCRIPT ERROR: Parse Error: Parameter "value" has no static type. '
                "(Warning treated as error.)",
            ],
        )
        problems = dev.typing_probe_problems(rejected, self.REJECTED_OWNED, self.LOADED_OWNED)
        self.assertEqual(
            problems, ["an untyped third-party add-on script was not left alone"]
        )

    def test_a_third_party_warning_without_a_failure_still_fails(self) -> None:
        warned = (0, [*self.LOADED_THIRD[1], "WARNING: something about the add-on"])
        problems = dev.typing_probe_problems(warned, self.REJECTED_OWNED, self.LOADED_OWNED)
        self.assertEqual(len(problems), 1)

    def test_a_rejected_typed_declaration_fails(self) -> None:
        problems = dev.typing_probe_problems(
            self.LOADED_THIRD, self.REJECTED_OWNED, self.REJECTED_OWNED
        )
        self.assertEqual(
            problems, ["the typed declaration under addons/dealtales was rejected"]
        )

    def test_the_probe_sources_differ_only_in_their_types(self) -> None:
        self.assertIn("func twice(value):", dev.UNTYPED_SOURCE)
        self.assertIn("func twice(value: int) -> int:", dev.TYPED_SOURCE)
        self.assertEqual(
            dev.UNTYPED_SOURCE.replace("(value)", "(value: int) -> int"), dev.TYPED_SOURCE
        )



def write_png(path: Path, width: int, height: int, rows: list[bytes], kinds: list[int]) -> None:
    """An 8-bit RGB image. Each row is given already filtered, with its filter."""

    def chunk(kind: bytes, data: bytes) -> bytes:
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    raw = b"".join(bytes([kind]) + row for kind, row in zip(kinds, rows))
    path.write_bytes(
        dev.PNG_SIGNATURE
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw))
        + chunk(b"IEND", b"")
    )


class BaselineTest(unittest.TestCase):
    def setUp(self) -> None:
        self._temporary = tempfile.TemporaryDirectory()
        self.folder = Path(self._temporary.name)
        self.addCleanup(self._temporary.cleanup)

    def flat(self, name: str, color: tuple[int, int, int], changed: int = 0) -> Path:
        """A 100 by 10 image of one colour, its first pixels inverted."""
        path = self.folder / name
        path.parent.mkdir(parents=True, exist_ok=True)
        other = bytes(255 - part for part in color)
        row = other * changed + bytes(color) * (100 - changed)
        write_png(path, 100, 10, [row] * 10, [0] * 10)
        return path

    def test_every_row_filter_is_undone(self) -> None:
        path = self.folder / "filters.png"
        plain = bytes([10, 20, 30, 40, 50, 60])
        # Sub, up, average and Paeth rows that all restore to `plain`.
        sub = bytes([10, 20, 30, 30, 30, 30])
        up = bytes(6)
        average = bytes([5, 10, 15, 15, 15, 15])
        paeth = bytes([0, 0, 0, 0, 0, 0])
        write_png(path, 2, 5, [plain, sub, up, average, paeth], [0, 1, 2, 3, 4])
        width, height, channels, pixels = dev.read_png(path)
        self.assertEqual((width, height, channels), (2, 5, 3))
        self.assertEqual(pixels, plain * 5)

    def test_a_file_that_is_no_png_is_refused(self) -> None:
        path = self.folder / "text.png"
        path.write_text("not an image", encoding="utf-8")
        with self.assertRaises(dev.DevError):
            dev.read_png(path)

    def test_equal_images_do_not_differ(self) -> None:
        first = dev.read_png(self.flat("a.png", (10, 90, 40)))
        second = dev.read_png(self.flat("b.png", (10, 90, 40)))
        self.assertEqual(dev.image_difference(first, second), 0.0)

    def test_a_small_step_in_colour_is_not_a_difference(self) -> None:
        first = dev.read_png(self.flat("a.png", (10, 90, 40)))
        second = dev.read_png(self.flat("b.png", (10, 90 + dev.BASELINE_CHANNEL_STEP, 40)))
        self.assertEqual(dev.image_difference(first, second), 0.0)

    def test_changed_pixels_are_counted(self) -> None:
        first = dev.read_png(self.flat("a.png", (10, 90, 40)))
        second = dev.read_png(self.flat("b.png", (10, 90, 40), changed=7))
        self.assertAlmostEqual(dev.image_difference(first, second), 0.07)

    def test_another_size_differs_entirely(self) -> None:
        first = dev.read_png(self.flat("a.png", (10, 90, 40)))
        path = self.folder / "small.png"
        write_png(path, 1, 1, [bytes([10, 90, 40])], [0])
        self.assertEqual(dev.image_difference(first, dev.read_png(path)), 1.0)

    def listed(self, *names: str) -> None:
        """Writes the manifest of the baselines folder."""
        (self.folder / "base").mkdir(exist_ok=True)
        dev.write_baseline_manifest(self.folder / "base", list(names))

    def test_matching_checkpoints_pass(self) -> None:
        self.listed("table.png")
        self.flat("base/table.png", (10, 90, 40))
        self.flat("shots/table.png", (10, 90, 40))
        report, problems = dev.compare_baselines(self.folder / "shots", self.folder / "base")
        self.assertEqual(len(report), 1)
        self.assertEqual(problems, [])

    def test_a_changed_checkpoint_fails(self) -> None:
        self.listed("table.png")
        self.flat("base/table.png", (10, 90, 40))
        self.flat("shots/table.png", (10, 90, 40), changed=1)
        _report, problems = dev.compare_baselines(self.folder / "shots", self.folder / "base")
        self.assertEqual(len(problems), 1)
        self.assertIn("table.png", problems[0])

    def test_a_missing_checkpoint_fails(self) -> None:
        self.listed("table.png")
        self.flat("base/table.png", (10, 90, 40))
        (self.folder / "shots").mkdir()
        _report, problems = dev.compare_baselines(self.folder / "shots", self.folder / "base")
        self.assertEqual(len(problems), 1)
        self.assertIn("no such checkpoint", problems[0])

    def test_no_baseline_at_all_fails(self) -> None:
        (self.folder / "base").mkdir()
        (self.folder / "shots").mkdir()
        _report, problems = dev.compare_baselines(self.folder / "shots", self.folder / "base")
        self.assertEqual(len(problems), 1)

    def test_a_deleted_baseline_fails_by_the_manifest(self) -> None:
        # V12: the images are not their own inventory.
        self.listed("table.png", "menu.png")
        self.flat("base/table.png", (10, 90, 40))
        self.flat("shots/table.png", (10, 90, 40))
        self.flat("shots/menu.png", (10, 90, 40))
        report, problems = dev.compare_baselines(self.folder / "shots", self.folder / "base")
        self.assertEqual(len(report), 1)
        self.assertEqual(len(problems), 1)
        self.assertIn("menu.png", problems[0])
        self.assertIn("no baseline image", problems[0])

    def test_a_baseline_the_manifest_does_not_list_fails(self) -> None:
        self.listed("table.png")
        for name in ("table.png", "extra.png"):
            self.flat(f"base/{name}", (10, 90, 40))
            self.flat(f"shots/{name}", (10, 90, 40))
        _report, problems = dev.compare_baselines(self.folder / "shots", self.folder / "base")
        self.assertEqual(len(problems), 1)
        self.assertIn("extra.png", problems[0])

    def test_baselines_with_no_manifest_fail(self) -> None:
        self.flat("base/table.png", (10, 90, 40))
        self.flat("shots/table.png", (10, 90, 40))
        _report, problems = dev.compare_baselines(self.folder / "shots", self.folder / "base")
        self.assertEqual(len(problems), 1)
        self.assertIn(dev.BASELINE_MANIFEST, problems[0])

    def signed(self) -> Path:
        record = self.folder / "base" / dev.BASELINE_REVIEW
        record.write_text('reviewed_by = "A person"\n', encoding="utf-8")
        return record

    def test_an_update_restores_a_deleted_baseline_and_clears_the_review(self) -> None:
        self.listed("table.png", "menu.png")
        self.flat("base/table.png", (10, 90, 40))
        self.flat("shots/table.png", (1, 2, 3))
        self.flat("shots/menu.png", (4, 5, 6))
        self.signed()
        self.assertEqual(dev.update_baselines(self.folder / "shots", self.folder / "base"), 2)
        _report, problems = dev.compare_baselines(self.folder / "shots", self.folder / "base")
        self.assertEqual(problems, [])
        self.assertEqual(dev.baseline_review(self.folder / "base"), "")

    def test_an_update_refuses_a_symlinked_destination(self) -> None:
        # V3: a link planted where a baseline goes is not written through.
        self.listed("table.png", "menu.png")
        self.flat("base/table.png", (10, 90, 40))
        self.flat("shots/table.png", (1, 2, 3))
        self.flat("shots/menu.png", (4, 5, 6))
        victim = self.folder / "victim.txt"
        victim.write_text("keep me", encoding="utf-8")
        (self.folder / "base" / "menu.png").symlink_to(victim)
        record = self.signed()
        before = (self.folder / "base" / "table.png").read_bytes()
        with self.assertRaises(dev.DevError) as raised:
            dev.update_baselines(self.folder / "shots", self.folder / "base")
        self.assertIn("symbolic link", str(raised.exception))
        self.assertEqual(victim.read_text(encoding="utf-8"), "keep me")
        # Refused before anything was replaced, so the signature still holds.
        self.assertEqual((self.folder / "base" / "table.png").read_bytes(), before)
        self.assertEqual(dev.baseline_review(self.folder / "base"), "A person")
        # The review record and the folder itself are held to the same rule.
        (self.folder / "base" / "menu.png").unlink()
        record.unlink()
        record.symlink_to(victim)
        with self.assertRaises(dev.DevError):
            dev.update_baselines(self.folder / "shots", self.folder / "base")
        self.assertEqual(victim.read_text(encoding="utf-8"), "keep me")
        (self.folder / "link").symlink_to(self.folder / "base", target_is_directory=True)
        with self.assertRaises(dev.DevError):
            dev.update_baselines(self.folder / "shots", self.folder / "link")

    def test_an_update_with_a_checkpoint_missing_replaces_nothing(self) -> None:
        self.listed("table.png", "menu.png")
        self.flat("base/table.png", (10, 90, 40))
        self.flat("shots/table.png", (1, 2, 3))
        self.signed()
        before = (self.folder / "base" / "table.png").read_bytes()
        with self.assertRaises(dev.DevError):
            dev.update_baselines(self.folder / "shots", self.folder / "base")
        self.assertEqual((self.folder / "base" / "table.png").read_bytes(), before)
        self.assertEqual(dev.baseline_review(self.folder / "base"), "A person")

    def test_an_update_that_fails_half_way_leaves_no_signature(self) -> None:
        # V11: the review is cleared before the first image is replaced.
        self.listed("table.png", "menu.png")
        for name in ("table.png", "menu.png"):
            self.flat(f"base/{name}", (10, 90, 40))
            self.flat(f"shots/{name}", (1, 2, 3))
        self.signed()
        real = dev.shutil.copyfile
        copied: list[str] = []

        def failing(source: Path, target: Path) -> None:
            if copied:
                raise OSError("the disk is full")
            copied.append(str(source))
            real(source, target)

        dev.shutil.copyfile = failing
        try:
            with self.assertRaises(OSError):
                dev.update_baselines(self.folder / "shots", self.folder / "base")
        finally:
            dev.shutil.copyfile = real
        self.assertEqual(len(copied), 1)
        self.assertEqual(dev.baseline_review(self.folder / "base"), "")
        # No half-written image is left under a baseline's name.
        for name in ("table.png", "menu.png"):
            dev.read_png(self.folder / "base" / name)
        self.assertEqual(sorted(p.name for p in (self.folder / "base").glob("*.tmp")), [])

    def test_the_kept_manifest_lists_the_kept_images(self) -> None:
        listed = dev.baseline_manifest(dev.BASELINES)
        self.assertEqual(sorted(listed), sorted(p.name for p in dev.BASELINES.glob("*.png")))
        self.assertGreaterEqual(len(listed), 14)

    def test_the_review_is_empty_until_someone_signs(self) -> None:
        base = self.folder / "base"
        base.mkdir()
        self.assertEqual(dev.baseline_review(base), "")
        (base / dev.BASELINE_REVIEW).write_text('reviewed_by = ""\n', encoding="utf-8")
        self.assertEqual(dev.baseline_review(base), "")
        (base / dev.BASELINE_REVIEW).write_text('reviewed_by = "A person"\n', encoding="utf-8")
        self.assertEqual(dev.baseline_review(base), "A person")


if __name__ == "__main__":
    unittest.main()
