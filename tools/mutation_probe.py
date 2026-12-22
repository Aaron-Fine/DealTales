#!/usr/bin/env python3
# SPDX-License-Identifier: MPL-2.0
"""Check deliberate regressions in a temporary, independently imported Godot project."""

import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import dev

RULES = "hearts/hearts_rules"
SCORE = "hearts/hearts_rules_snapshot"
LESSON = "lesson/lesson_session"
PLANNER = "teaching/teaching_planner"
JUDGE = "teaching/standout_judge"
LEGAL = "hearts/hearts_legality hearts/hearts_opening"
TRICK = "hearts/hearts_settlement hearts/hearts_round"
PASS = "hearts/hearts_pass hearts/hearts_deal"
SAVE = "play/hand_boundary play/snapshot_damage"
BOT = "strategy/hearts_strategy strategy/full_hand_strategy"

# Description, source stem, unique fragment, replacement, relevant suite stems.
PROBES = [
    ("leak a pending bot decision into a remark", "play/hand_session", "_remarks.append(tricks.size())",
     'line.rule_text += str(_pending_decision.reason)\n\t\t_remarks.append(tricks.size())',
     "play/hand_session_concealed"),
    ("ignore follow suit", RULES, "else obliged", "else held", LEGAL),
    ("free opening", RULES, "elif _opens_with_two_of_clubs(state):",
     "elif not _opens_with_two_of_clubs(state):", LEGAL),
    ("allow first queen", RULES, "(state.has_lead() and card.is_queen_of_spades())",
     "(not state.has_lead() and card.is_queen_of_spades())", LEGAL),
    ("low wins", RULES, "play.card.rank > winning.card.rank", "play.card.rank < winning.card.rank", TRICK),
    ("off suit wins", RULES, "play.card.suit == winning.card.suit and ", "", TRICK),
    ("double hearts", SCORE, "return _heart_points\n\treturn 0", "return _heart_points * 2\n\treturn 0", TRICK),
    ("cheap queen", SCORE, "return _queen_of_spades_points\n\tif card",
     "return 1\n\tif card", TRICK),
    ("early moon", RULES, "== PlayingCard.PENALTY_CARD_COUNT", "== PlayingCard.PENALTY_CARD_COUNT - 1", TRICK),
    ("charge shooter", RULES, "0 if seat == shooter else", "0 if seat != shooter else", TRICK),
    ("pass right across", "hearts/hearts", "(seat + 3)", "(seat + 2)", PASS),
    ("shift pass cycle", RULES, "posmod(hand_number - 1,", "posmod(hand_number,", PASS),
    ("accept duplicates", RULES, "if seen.has(card):", "if seen.size() > cards.size():", PASS),
    ("never break hearts", "hearts/hearts_state", "_hearts_broken = true", "_hearts_broken = false", LEGAL),
    ("reverse lead restriction", RULES, "not state.hearts_broken\n\t\tand policies",
     "state.hearts_broken\n\t\tand policies", LEGAL),
    ("expose opponents", "lesson/table_snapshot", "visibility == Hearts.Visibility.OPEN",
     "visibility != Hearts.Visibility.OPEN", "play/hand_session_concealed lesson/observation"),
    ("accept stale animation", LESSON, "step_id != _step_id or _phase != LessonObservation.Phase.ANIMATING",
     "step_id > _step_id or _phase != LessonObservation.Phase.ANIMATING", "lesson/session_input lesson/session_reentry lesson/session_port_reuse"),
    ("accept stale advance", LESSON, "if step_id != _step_id:", "if step_id > _step_id:",
     "lesson/session_objective lesson/session_input"),
    ("shift snapshot", "play/boundary_data", '"next_hand_number": mark.next_hand_number,',
     '"next_hand_number": mark.next_hand_number + 1,', SAVE),
    ("change schema", "play/boundary_data", '"schema": mark.schema,', '"schema": mark.schema + 1,', SAVE),
    ("repeat winner lesson", PLANNER, "if not context.memory.knows(TeachingConcept.TRICK_WINNER)",
     "if context.memory.knows(TeachingConcept.TRICK_WINNER)", "teaching/teaching_planner"),
    ("extra praise", PLANNER, "praise_in_hand() >= voices.per_hand", "praise_in_hand() > voices.per_hand",
     "teaching/praise_planner play/praise_limit"),
    ("strict standout threshold", JUDGE, "verdict.points < least", "verdict.points <= least",
     "teaching/standout_judge teaching/standout_moon"),
    ("duck lowest", "strategy/duck_rule", "StrategyRule.highest(losing)", "StrategyRule.lowest(losing)", BOT),
    ("high fallback", "strategy/lowest_legal_rule", "StrategyRule.lowest(allowed)", "StrategyRule.highest(allowed)", BOT),
    ("mislabel follow", RULES, "return Hearts.RuleReason.FOLLOWS_SUIT",
     "return Hearts.RuleReason.OPEN_LEAD", LEGAL),
    ("mislabel void", RULES, "return Hearts.RuleReason.VOID_IN_LED_SUIT",
     "return Hearts.RuleReason.FOLLOWS_SUIT", LEGAL),
    ("invert playable caption", "hearts/hearts_rule_text", '"Can play" if result.allowed',
     '"Can play" if not result.allowed', "hearts/hearts_legality lesson/session_flow"),
    ("wrong penalty total", SCORE, "return 13 * _heart_points", "return 12 * _heart_points", TRICK),
    ("wrong queen rank", "hearts/playing_card", "_rank == Rank.QUEEN",
     "_rank == Rank.KING", TRICK),
    ("omit penalty highlights", LESSON, "evidence.append_array(trick.penalty_cards)",
     "evidence.append_array([])", "lesson/session_flow"),
    ("credit leader", LESSON, "line.about_seat(trick.winner)", "line.about_seat(leader)",
     "lesson/session_flow"),
    ("wrong cue cost", LESSON, "trick.winner, trick.points))", "trick.winner, 0))",
     "lesson/session_flow"),
    ("reverse lesson scores", LESSON, "_state.score(seat) - _initial.score(seat)",
     "_initial.score(seat) - _state.score(seat)", "lesson/session_flow lesson/session_rules"),
    ("wrong void prompt", LESSON, "return LessonLine.PROMPT_VOID",
     "return LessonLine.PROMPT_LEAD", "lesson/session_generality lesson/session_edge"),
    ("duck winners", "strategy/duck_rule", "card.rank < winner.rank", "card.rank > winner.rank", BOT),
    ("force two choices", JUDGE, "legal.size() < 2", "legal.size() < 3", "teaching/standout_judge"),
    ("omit trick cost", JUDGE, "table_points += rules", "table_points -= rules",
     "teaching/standout_judge"),
    ("ignore praise rotation", PLANNER, "speaker_after(memory.praise_count())", "speaker_after(0)",
     "teaching/praise_planner"),
    ("repeat notable line", PLANNER, "and not context.memory.has_said(said)",
     "or context.memory.has_said(said)", "teaching/teaching_planner"),
    ("ignore fresh praise", PLANNER, "and fresh.has_skill_credit:", "and not fresh.has_skill_credit:",
     "teaching/praise_planner"),
]


def replace_once(source: str, old: str, new: str) -> str:
    if source.count(old) != 1 or old == new:
        raise dev.DevError(f"expected one distinct replacement for {old!r}, found {source.count(old)}")
    return source.replace(old, new)


def selected(stems: str) -> list[str]:
    return [f"tests/{stem}_test.gd" for stem in stems.split()]


def failing_suites(engine: str, project: Path, label: str, files: list[str]) -> int:
    folder = project / "reports" / label
    code = dev.run_shard(engine, project, folder, files)
    log = dev.ANSI.sub("", (folder / "engine.log").read_text(errors="replace"))
    for line in log.splitlines():
        if re.search(
            r"parse error|compile error|failed to load (?:script|resource: .*\.gd\b)"
            r"|cannot load script|could not load script|\b[1-9]\d* orphans?\b",
            line,
            re.IGNORECASE,
        ):
            raise dev.DevError(f"{label}: {line.strip()}")
    suites = []
    totals = dev.summarize_reports(folder, suites, allow_failures=True)
    dev.check_coverage(files, suites)
    # The pinned GdUnitTestSessionRunner uses 100 for failures and errors.
    if code != (100 if totals["failures"] or totals["errors"] else 0):
        raise dev.DevError(f"{label}: exit {code}, {totals['errors']} errors")
    return sum(int(s.get("failures", 0)) + int(s.get("errors", 0)) > 0 for s in suites)


def probe(engine: str, project: Path) -> None:
    for name in ("addons", "examples", "tests", "tools"):
        shutil.copytree(dev.ROOT / name, project / name)
    shutil.copyfile(dev.ROOT / "project.godot", project / "project.godot")
    changes = []
    for name, stem, old, new, stems in PROBES:
        path = project / "addons" / "dealtales" / (stem + ".gd")
        original = path.read_text()
        changes.append((name, path, original, replace_once(original, old, new), selected(stems)))
    result = dev.run_group(
        [engine, "--headless", "--path", str(project), "--import"],
        cwd=project,
        timeout=300,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        env=dev.isolated_env(project / ".import-home"),
    )
    output = result.stdout + result.stderr
    if result.returncode or "SCRIPT ERROR" in output:
        raise dev.DevError(f"probe import failed: {output}")
    groups = dict.fromkeys(tuple(files) for *_, files in changes)
    for index, group in enumerate(groups):
        if failing_suites(engine, project, f"baseline-{index}", list(group)):
            raise dev.DevError(f"unmodified suites failed: {group}")
    caught = inconclusive = 0
    for index, (name, path, original, changed, files) in enumerate(changes):
        path.write_text(changed)
        try:
            count = failing_suites(engine, project, str(index), files)
        except (dev.DevError, OSError, subprocess.SubprocessError) as error:
            inconclusive += 1
            print(f"{name}: inconclusive ({error})", flush=True)
            continue
        finally:
            path.write_text(original)
        caught += count > 0
        print(f"{name}: {'caught' if count else 'survived'} ({count}/{len(files)} suites)", flush=True)
    survived = len(changes) - caught - inconclusive
    print(f"{caught} caught, {survived} survived, {inconclusive} inconclusive", flush=True)
    if inconclusive:
        raise dev.DevError("inconclusive mutations")


if __name__ == "__main__":
    dev.install_handlers()
    try:
        build = dev.ROOT / "build"
        if build.is_symlink():
            raise dev.DevError("refusing symlinked build directory")
        build.mkdir(exist_ok=True)
        (build / ".gdignore").touch()
        engine, _ = dev.check_engine()
        with tempfile.TemporaryDirectory(dir=build, prefix=".probe-") as scratch:
            probe(engine, Path(scratch))
    except (dev.DevError, OSError, subprocess.SubprocessError) as error:
        sys.exit(f"probe failed: {error}")
