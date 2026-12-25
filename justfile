# DealTales task runner. Run `just --list` for the recipes.
# The engine is $GODOT if set, else `godot-4.7.2` on PATH. `just doctor`
# fails unless it is the build pinned in dependencies.toml.

set shell := ["bash", "-euo", "pipefail", "-c"]

godot := env("GODOT", "godot-4.7.2")
python := env("PYTHON", "python3")
dev := python + " tools/dev.py"
owned := "addons/dealtales examples tests tools"
gdformat := ".venv/bin/gdformat"
gdlint := ".venv/bin/gdlint"
reports := "build/reports"
screenshots := "build/screenshots"
export := "build/linux"

# List the recipes.
default:
    @just --list

# Install the pinned add-ons and tools from dependencies.toml, then import.
setup:
    {{ dev }} setup

# Report resolved paths and versions. Fail on a missing or wrong pin.
doctor:
    {{ dev }} doctor

# Apply gdformat to project-owned GDScript. This edits files.
format:
    find {{ owned }} -name '*.gd' -print0 | xargs -0 --no-run-if-empty {{ gdformat }}

# Check formatting without edits, then run gdlint on the same files.
lint:
    find {{ owned }} -name '*.gd' -print0 | xargs -0 --no-run-if-empty {{ gdformat }} --check
    find {{ owned }} -name '*.gd' -print0 | xargs -0 --no-run-if-empty {{ gdlint }}

# Underlying calls: `$GODOT --headless --path . --import` and
# `$GODOT --headless --path . --script res://tools/check.gd`.
# Import, then load every project script, resource and scene.
check:
    {{ dev }} check

# The suites are dealt out over several engines, `--jobs` of them, each
# with a user folder of its own. Underlying call: `$GODOT --headless --path .
# -s -d --remote-debug tcp://127.0.0.1:0
# res://addons/gdUnit4/bin/GdUnitCmdTool.gd --ignoreHeadlessMode -c -a SUITE`.
# The --remote-debug port is never bound. It keeps a parse error from
# dropping the engine into its interactive debugger. The isolation step
# plays the lesson in an empty project that holds only addons/dealtales.
# Run the headless GdUnit4 tests and require a report with tests in it.
test:
    {{ dev }} test {{ reports }}
    {{ dev }} isolation

# `just test` runs the same suites headless. This run has a display and a
# renderer, so focus, layout and drawing code really execute. Underlying
# call: `xvfb-run -a -s "-screen 0 1280x720x24" $GODOT --path . -s
# res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a SUITE`, one display each.
# Run the example scene tests on a private Xvfb display.
test-scenes:
    {{ dev }} test-scenes build/reports-scenes

# Run the unit tests for tools/dev.py. Standard library only.
test-tools:
    {{ python }} -m unittest discover -s tools/tests

# Underlying call: `$GODOT --headless --path . --script
# res://tools/random_runs.gd -- --count=N --start=N`. A run is named by its
# number: it picks the ruleset, the deal and how the seats play. A failure
# prints the run, its ruleset, its deal and its accepted actions.
# Play COUNT generated legal hands and check the invariants at every step.
test-random count="10000" start="0":
    timeout 1800 {{ godot }} --headless --path . --script res://tools/random_runs.gd \
        -- --count={{ count }} --start={{ start }}

# Underlying call: `$GODOT --headless --path . --script
# res://tools/technique_bench.gd -- --game=KEY --who=KEY --seconds=N`. The
# script takes --only=KEY,KEY and --shard=N too, for more matches at once.
# Play somebody against the same player with one technique less, in turn.
bench-techniques game="cassino" who="emily" seconds="50":
    timeout 600 {{ godot }} --headless --path . --script res://tools/technique_bench.gd \
        -- --game={{ game }} --who={{ who }} --seconds={{ seconds }}

# Underlying call: `$GODOT --headless --path . --script
# res://tools/duel_runs.gd -- --count=N --start=N`. A run is named by its
# number: it picks the game, its rules, the deal and who plays. A range from
# 0 also prints how often each character beats the others.
# Play COUNT matches of Cassino, Cribbage and Gin and check every step.
test-duels count="600" start="0":
    timeout 1800 {{ godot }} --headless --path . --script res://tools/duel_runs.gd \
        -- --count={{ count }} --start={{ start }}

# Underlying call: `$GODOT --headless --path . --script
# res://tools/standout_sample.gd -- --count=N --start=N`. Four hands a
# match under the standard rules, as counted in docs/content-bill.md.
# Print how often the standout judge fires for the learner's seat.
sample-standout count="400" start="0":
    timeout 1800 {{ godot }} --headless --path . --script res://tools/standout_sample.gd \
        -- --count={{ count }} --start={{ start }}

# Prove an untyped declaration fails the check and add-ons are left alone.
check-typing:
    {{ dev }} check-typing

# Run doctor, lint, check, the typing probe and both test suites. Changes
# no tracked file. A bounded 300-run invariant sweep is part of `test`.
verify: doctor lint check check-typing test-tools test
    @echo "verify: ok"

# Launch the example project in a window: the menu, a full hand of Hearts,
# the rules settings, the teaching trick and the host story.
play:
    {{ godot }} --path .

# Launch a full hand of Hearts with the standard rules, the other hands face down.
play-hand:
    {{ godot }} --path . res://examples/play/play.tscn

# Launch the lesson in a window: one face-up Hearts trick.
play-lesson:
    {{ godot }} --path . res://examples/lesson/lesson.tscn

# Launch the host story, which starts the lesson and reads its result.
play-host:
    {{ godot }} --path . res://examples/host/host.tscn

# Launch the cribbage story: a match for two with talk between the deals.
play-story:
    {{ godot }} --path . res://examples/host/host_duel.tscn

# Underlying call: `xvfb-run -a -s "-screen 0 1280x720x24" $GODOT --path .
# --script res://tools/drive/drive.gd -- --scene=lesson --route=king
# --shots=DIR`. A failed check in the scripted run fails the recipe.
# Play the menu, the lesson, the host story and full hands on a private
# Xvfb display and save named checkpoints.
screenshot:
    {{ dev }} screenshot {{ screenshots }}

# Run `just screenshot` first. `python3 tools/dev.py baselines DIR --update`
# replaces the kept images and clears the review in REVIEW.toml.
# Compare the last checkpoints with the images under tests/baselines.
baselines:
    {{ dev }} baselines {{ screenshots }}

# Needs the export templates: `python3 tools/dev.py fetch-templates`.
# Underlying call: `$GODOT --headless --path . --export-release Linux PATH`.
# Fails when the pack holds a test, tool or GdUnit4 file.
# Build the Linux desktop export with the checked-in preset.
export-linux:
    {{ dev }} export-linux {{ export }}

# Play the same scripted routes in the exported build under Xvfb.
export-play:
    {{ dev }} export-play {{ export }}
