# Tooling and development environment

Created 2026-12-18 · Revised 2026-12-19 · v0.1 setup built, later stages proposed

**Staging** — The v0.0 spike uses none of this. v0.1 needs the pins, `just setup`, `just verify`, `just play` and the fast CI lane. Everything else on this page starts at v0.2.

**Current status** — The Godot project, the [dependency manifest](../dependencies.toml), the v0.1 recipes and the fast CI lane exist. See [what is installed](#what-is-installed-in-v01). From v0.2 the rendered recipes `just test-scenes` and `just screenshot` and the export recipes `just export-linux` and `just export-play` run locally and in their own CI lanes, beside `just test-random` and `just check-typing`. A clean checkout supports `just setup` and `just verify` without MCP, an AI account or an editor extension.

## Bootstrap from a clean checkout

1. As planned, and as it [turned out](#what-is-installed-in-v01) the rule below could not choose, since no tagged GdUnit4 lists 4.7.2 either. A smoke run on both engines decided the pin. Start the compatibility trial with Godot 4.8 standard and matching desktop export templates, the engine the spike ran on. Simple Cards lists 4.7.2 as its minimum and Dialogue Manager needs 4.6 or later. Stay on 4.8.x only if a tagged GdUnit4 release lists it. Otherwise fall back to 4.7.2 and record the reason in the manifest. Select an exact patch only after a clean import and a hand-launched export with [Simple Cards v2](https://github.com/twdoor/simple-cards-v-2), [Dialogue Manager 4](https://github.com/nathanhoad/godot_dialogue_manager) and [GdUnit4](https://github.com/godot-gdunit-labs/gdUnit4). Both plug-ins must be enabled, and each registers one autoload. Record OS, architecture and renderer. If the trial fails, document the incompatible combination before choosing a different patch.
2. Record exact tool versions, add-on commit IDs, download locations, integrity checks and licenses in a checked-in dependency manifest. Document the bootstrap prerequisites alongside it. Install [just](https://github.com/casey/just) as the task runner. Use an isolated Python environment for pinned [GDScript Toolkit](https://github.com/Scony/godot-gdscript-toolkit). Python is a development dependency only.
3. Install the pinned components into their documented paths. Keep upstream code intact. Use the same manifest locally and in GitHub Actions. A repeated setup should leave a clean worktree. Never commit editor caches, local credentials, generated reports or build outputs.
4. Verify the [toolchain checks](verification.md#toolchain-checks) with no MCP configuration. Export only the game, required assets and runtime add-ons. Exclude tests, diagnostic bridges and developer plugins. Launch the exported binary outside the editor.

## What is installed in v0.1

Prerequisites on the machine: `git`, `just` 1.25 or newer, Python 3.11 or newer, and the pinned Godot build on `PATH` as `godot-4.7.2`. Set `GODOT` to use a binary somewhere else. `python3 tools/dev.py fetch-godot DIR` downloads the build and checks its SHA-512. CI uses the same command.

| Piece | Pin | Where it lands | Committed |
|---|---|---|---|
| Godot | 4.7.2-stable standard, `4.7.2.stable.official.ed1daf0bf`, SHA-512 in the manifest | Outside the repository | No |
| Simple Cards v2 | 2.15, commit `d931fdc`, MIT | `addons/simple_cards/` | No, ignored |
| Dialogue Manager 4 | 4.3.0, commit `48d7f71`, MIT | `addons/dialogue_manager/` | No, ignored |
| GdUnit4 | v6.2.3, commit `f2e4f86`, MIT | `addons/gdUnit4/` | No, ignored |
| GDScript Toolkit | 4.8.0, MIT, hash-locked in `tools/requirements-dev.txt` | `.venv/` | No, ignored |

- **Why 4.7.2.** No tagged GdUnit4 release lists Godot 4.8. v6.2.3 lists 4.5 through 4.7.1. It does not list 4.7.2 either, but a smoke run passed on 4.7.2 and on 4.8. `just doctor` fails on any other engine build.
- **Integrity.** `just setup` fetches each add-on by full commit ID and compares the Git tree hash of the add-on folder with the manifest before copying it. The engine archive is checked against its SHA-512. Python packages install with `--require-hashes`.
- **Upstream stays intact.** Add-on folders are copied as they are. GdUnit4's own `test` folder is left out, as upstream leaves it out of its release archives.
- **Generated files.** On every import Simple Cards rewrites `editor/layout_cache.json` and `layout_ids.gd` inside its own folder. The folder is ignored, so the worktree stays clean. Dialogue Manager adds each `.dialogue` file to `internationalization/locale/translations_pot_files` in `project.godot` on import. The entry is stable across imports, so commit it together with the `.dialogue` file. Godot writes a `.uid` file beside each new script. Commit those too.
- **Autoloads.** `project.godot` declares `CardGlobal` and `DialogueManager` and enables both plug-ins by hand, because the plug-ins register them only from the editor. The project does not load before `just setup` has fetched them.
- **Drift.** Setup records a SHA-256 of every installed add-on file in the add-on's `.dealtales-pin`, leaving out the generated files named in the manifest and import settings. `just doctor` fails when a recorded file has changed or is missing, and `just setup` restores the folder from the pinned commit.
- **Known noise.** A headless import or export of the project with the unmodified plug-ins ends with four engine messages about objects still in use at exit. `tools/dev.py` matches those exact lines and ignores them for editor runs of this project only. Script runs, the isolation project, rendered runs and the exported build are not filtered, so a leak reported there fails the recipe. Any other error or warning fails too.
- **Isolation.** `just test` also copies `addons/dealtales/` into an empty project and plays both routes and a two-hand headless match there, with no plug-in installed.
- **Fonts.** The example fonts are committed under `examples/fonts/` and recorded in the manifest with their hashes. See [provenance](provenance.md#fonts).
- **Scene tests.** `tests/examples/` runs the lesson, the host story, the full hand, the menu and the settings chooser headlessly with real key events. `just test-scenes` runs the same suites on a virtual display, where a renderer, layout and focus really exist. Pointer input is not faithful in either, so the pointer checks live in the scripted run behind `just screenshot`. A full-hand test plays from the typed `HandObservation` through `tests/support/hand_scene_driver.gd` with every wait and motion set to zero, and sets one duration to `ExampleDriver.LONG_FLIGHT` when it needs to stand inside a phase.
- **Motion and sound.** The examples animate card flights, the deal, highlights, a burst and count when the queen is taken, and a sweep to the taker. They play six CC0 clips from `examples/shared/casino/`. M mutes and V reduces motion. Effects live under `examples/shared/fx/` and report nothing to the session. Closing or restarting a lesson cancels flights without a landing report, puts each card in its slot and silences the table until it is dealt again. Focus and highlight animate a ring and a pointer mark, never the card face, so the drawn card and its click region stay the same rectangle.
- **Timing in scene tests.** A headless run may draw thousands of frames a second or very few. Tests wait on a condition with `ExampleDriver.until`, start a flight that must still be in the air with `ExampleDriver.LONG_FLIGHT` and `launch`, and stop a `TrickEffect` as it enters the tree to step it with `advance`. Do not assert that an animation of a fraction of a second is still running after a key press.
- **Rendered runs.** `just screenshot` starts the engine under `xvfb-run` on its own 1280 by 720 virtual display with Mesa llvmpipe, so nothing opens on the desktop. `tools/drive/driver.gd` sends real key and mouse events, checks the scene state at each step and saves PNG checkpoints to `build/screenshots/`. The input method is chosen apart from the club: each club is played by pointer and by keyboard, and the recipe fails unless both methods give the same queen recipient, score deltas and cue IDs. A failed check fails the recipe. `tools/drive/hand_driver.gd` tours the menu and the chooser and plays four full hands from the typed observation: one seed with every hand open by pointer and concealed by keyboard, a deal the bots shoot the moon on, and a two-hand match under changed rules. Each compares its `MatchResult` with `HeartsRunner` on the same setup and learner actions, and the recipe fails unless the open and the concealed run print the same actions, totals and cue IDs. The concealed run scans the scene tree at every turn for anything but card backs under the hidden seats and for any text naming a card nobody has seen. Output folders are emptied first, so the recipes accept only a folder inside `build/` and refuse anything else, including a symbolic link. Look at the images yourself. The checks cannot judge legibility.
- **Export.** The export templates are not part of `just setup`. `python3 tools/dev.py fetch-templates` downloads the pinned archive (about 1.3 GB), checks its SHA-512 and installs the two Linux x86_64 templates in `~/.local/share/godot/export_templates/4.7.2.stable/`. `just export-linux` builds `build/linux/DealTales.x86_64` and its `.pck` from the checked-in `export_presets.cfg`, lists the pack in `pack-contents.txt`, fails if a file from `tests/`, `tools/`, `docs/` or GdUnit4 is in it, and copies the license texts to `build/linux/licenses/`. Dialogue Manager is exported whole, because its runtime preloads its own test scene.
- **Driving the export.** An export template has no `--script` option. `just export-play` links the same binary and pack into `build/linux/drive/` beside the three driver scripts and an `override.cfg` that names a one-node scene holding the driver as the main scene. The pack is not changed. This proves the exported build plays both lesson routes, the menu and whole hands, and takes a double press, a skip, a drag and a restart in mid-flight with one commit per turn. It does not replace a person launching it.

## Proposed task interface

Run from the repository root once the recipes exist. Each check should print actionable failures and exit nonzero on failure. Keep mutating fixes separate from verification.

| Recipe | Contract |
|---|---|
| `just setup` | Install the pinned development dependencies and import the project. |
| `just doctor` | Report resolved paths, versions, export templates and display availability. Fail on missing requirements for the selected job. |
| `just format` | Apply gdformat only to project-owned GDScript. |
| `just lint` | Check formatting without edits and run gdlint on the same files. |
| `just check` | Import, load project scripts, resources and scenes, and surface native diagnostics. |
| `just test` | Run fast GdUnit4 unit, parameterized and fixture tests headlessly. Fail unless the report is consistent, at least one test ran unskipped and none failed. |
| `just test-tools` | Run the standard-library unit tests for `tools/dev.py` under `tools/tests/`. |
| `just check-typing` | V02. In a scratch project with the real warning settings, load an untyped script under a third-party add-on folder (must load), the same text under `addons/dealtales/` (must fail on the missing type), then a typed one (must load). Writes nothing in the checkout. |
| `just verify` | Run doctor, lint, check, check-typing, test-tools and test without rendering or modifying tracked files. `test` includes 300 generated hands. |
| `just test-scenes` | From v0.2. Run the suites under `tests/examples/` through GdUnit4 on a private Xvfb display with a renderer, and require a report with tests in it. `just test` runs the same suites headless. |
| `just play` | Launch the example project in a window: the menu, a full hand, the rules settings, the lesson and the host story. `just play-hand`, `just play-lesson` and `just play-host` open one scene directly. |
| `just screenshot` | Play the menu and chooser, the lesson, the host story and four full hands by script on a virtual display, check each step and capture named checkpoints. `python3 tools/dev.py screenshot DIR --only play:open` runs one of them. |
| `just export-linux` | Build the Linux desktop candidate with a checked-in export preset and inspect the pack. In CI from v0.2. Linux is the proposed first CI target. |
| `just export-play` | Play the same scripted runs in the exported build on a virtual display. |
| `just test-random [count] [start]` | From v0.2. Play 10,000 generated legal hands, or `count` of them from run `start`, and check the invariants at every step. A run number picks one of 108 policy combinations, the deal, the hand number and random or bot play. A failure prints the run, ruleset, deal and accepted actions, and `just test-random 1 N` replays run N. Arguments that are not whole numbers in range are refused, and the recipe fails unless it completed exactly the runs asked for. About three minutes. |

Document the underlying invocations in the recipes so any developer or agent can reproduce a failure directly. Keep [Godot CLI](https://docs.godotengine.org/en/4.7/tutorials/editor/command_line_tutorial.html) options aligned with the pin. For example, `godot --headless --path . --import` prepares imports. A per-script `--check-only` invocation does not exercise every scene, resource or autoload.

## Typing and analysis

Godot decides whether the project compiles. Toolkit checks style. Use one formatter. Reserve gdradon complexity reports for review of growing tactical rules. [GDQuest’s formatter](https://github.com/GDQuest/GDScript-formatter) is a fallback to evaluate if parser compatibility becomes a problem.

In [Godot warning settings](https://docs.godotengine.org/en/4.7/classes/class_projectsettings.html#class-projectsettings-property-debug-gdscript-warnings-directory-rules), explicitly **include** `res://addons/dealtales` under the broader third-party add-on exclusion. Include examples and tests. Apply the same ownership boundaries to the formatter and linter.

- Promote untyped declarations, inference from Variant, unsafe calls, casts, property and method access, and unsafe void returns to errors. Initially require explicit declarations even when inference is safe.
- Treat unused variables, unused parameters, shadowing and unreachable code as errors. Mark intentionally unused callback parameters with an underscore. Resolve diagnostics at their source. Document any narrow adapter exception and test the conversion.
- Keep project-owned signal payloads and collections typed. Validate dynamic plug-in inputs before passing them into [domain code](rules.md#type-boundary).

## Continuous integration

Use GitHub Actions with [setup-godot](https://github.com/chickensoft-games/setup-godot) for the engine and templates. Evaluate [gdunit4-action](https://github.com/godot-gdunit-labs/gdunit4-action) for test execution and reporting. Pin actions by full commit. Avoid a second engine or test framework installation if the action already provisions them. Keep local recipes and CI on the same versions, test selection and failure criteria.

1. **Fast lane** — From v0.1. Run `just verify` on code changes. Publish the GdUnit4 report, imported version information and failure logs. Require nonzero test discovery. Built as `.github/workflows/verify.yml`. It fetches the engine through the manifest instead of setup-godot, so local runs and CI read one set of pins.
2. **Rendered lane** — From v0.2. Run scene checks and capture checkpoints using a real display or a virtual display with a compatible renderer. Record resolution, renderer and frame or event ID. Headless success cannot establish legibility or input focus. Built as the `rendered` job: `just test-scenes`, then `just screenshot`, under Xvfb at 1280 by 720 with Mesa llvmpipe. It writes the resolution, renderer and adapter of every run to `display.txt` and uploads the screenshots, the scene report and the logs as `rendered-evidence`. A person still has to look at the images.
3. **Export lane** — From v0.2. Build and launch a desktop export. In v0.1 one export is launched by hand. Preserve the build and smoke-test evidence. Built as the `export` job: `fetch-templates` checks the pinned archive against the manifest, `just export-linux` builds and inspects the pack, and `just export-play` plays every scripted run in the exported binary under Xvfb. It uploads the pack listing, the play log, the screenshots and the license texts as `export-evidence`. The engine archive and the installed templates are cached under the hash of `dependencies.toml`. The engine archive is checked on every run. Cached templates carry the digest of the archive they were installed from. At MVP add seeded runs and reviewed visual baselines. Consider [godot-ci](https://github.com/abarichello/godot-ci) only if reproducible packaging needs a container.

## Observing the lesson

Provide a typed, read-only observation through the test harness. Include fixture ID, rules revision, step ID, phase, active seat, public trick, authorized legal cards and restriction IDs, speaker, highlights and input ownership. Convert to JSON only when a tool requires it. Reading the observation must not advance dialogue, consume randomness or alter focus. Apply the same visibility filter to logs and screenshots as to the audience.

At the learner turn of [the fixture](teaching.md), expect J♣ then 9♣ on the table, 5♣ and K♣ legal, and table input enabled. A screenshot answers whether those cards are legible. The observation answers whether they are actionable.

## Optional developer experiments

[Godot Tools](https://github.com/godotengine/godot-vscode-plugin) provides editor integration. A standalone [GDScript analyzer](https://github.com/reactive-ui-toolkit/gdscript-analyzer) may provide advisory feedback. Neither replaces native validation.

**MCP is optional.** No default installation, required server, CI dependency or release gate. A developer may separately evaluate [satelliteoflove/godot-mcp](https://github.com/satelliteoflove/godot-mcp) for input, stepping and screenshots, or [Coding-Solo](https://github.com/Coding-Solo/godot-mcp) for editor and debug operations. Review and pin any bridge before use. Keep it local to a trusted development checkout and out of shared autoloads and exports. Reproduce findings with the regular fixtures and tests. An agent without MCP uses the same recipes, diagnostic snapshots and rendered artifacts.
