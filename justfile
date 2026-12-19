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
reports := "reports"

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

# Import, then load every project script, resource and scene.
# Underlying calls: `$GODOT --headless --path . --import` and
# `$GODOT --headless --path . --script res://tools/check.gd`.
check:
    {{ dev }} check

# Run the headless GdUnit4 tests and require a report with tests in it.
# Then play the lesson in an empty project that holds only addons/dealtales.
# The --remote-debug port is never bound. It keeps a parse error from
# dropping the engine into its interactive debugger.
test:
    rm -rf {{ reports }}
    timeout 600 {{ godot }} --headless --path . -s -d --remote-debug tcp://127.0.0.1:0 \
        res://addons/gdUnit4/bin/GdUnitCmdTool.gd \
        --ignoreHeadlessMode -c -a res://tests -rd res://{{ reports }}
    {{ dev }} test-report {{ reports }}
    {{ dev }} isolation

# Run doctor, lint, check and test. Changes no tracked file.
verify: doctor lint check test
    @echo "verify: ok"

# Launch the lesson. The scene arrives with the example adapters.
play:
    @if [ -f examples/lesson/lesson.tscn ]; then \
        {{ godot }} --path . res://examples/lesson/lesson.tscn; \
    else \
        echo "just play: examples/lesson/lesson.tscn is not in this checkout yet."; \
        echo "The headless lesson runs under 'just test'."; \
        exit 1; \
    fi
