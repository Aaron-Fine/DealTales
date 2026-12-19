# Tooling and development environment

Created 2026-12-18 · Revised 2026-12-19 · Proposed setup, staged by milestone

**Staging** — The v0.0 spike uses none of this. v0.1 needs the pins, `just setup`, `just verify`, `just play` and the fast CI lane. Everything else on this page starts at v0.2.

**Current status** — The repository contains the design. The Godot project, pinned dependencies, task recipes and CI jobs are implementation work. The commands below define the interface to build. A clean checkout must eventually support the full verification path without MCP, an AI account or an editor extension.

## Bootstrap from a clean checkout

1. Start the compatibility trial with Godot 4.8 standard and matching desktop export templates, the engine the spike ran on. Simple Cards lists 4.7.2 as its minimum and Dialogue Manager needs 4.6 or later. Stay on 4.8.x only if a tagged GdUnit4 release lists it. Otherwise fall back to 4.7.2 and record the reason in the manifest. Select an exact patch only after a clean import and a hand-launched export with [Simple Cards v2](https://github.com/twdoor/simple-cards-v-2), [Dialogue Manager 4](https://github.com/nathanhoad/godot_dialogue_manager) and [GdUnit4](https://github.com/godot-gdunit-labs/gdUnit4). Both plug-ins must be enabled, and each registers one autoload. Record OS, architecture and renderer. If the trial fails, document the incompatible combination before choosing a different patch.
2. Record exact tool versions, add-on commit IDs, download locations, integrity checks and licenses in a checked-in dependency manifest. Document the bootstrap prerequisites alongside it. Install [just](https://github.com/casey/just) as the task runner. Use an isolated Python environment for pinned [GDScript Toolkit](https://github.com/Scony/godot-gdscript-toolkit). Python is a development dependency only.
3. Install the pinned components into their documented paths. Keep upstream code intact. Use the same manifest locally and in GitHub Actions. A repeated setup should leave a clean worktree. Never commit editor caches, local credentials, generated reports or build outputs.
4. Verify the [toolchain checks](verification.md#toolchain-checks) with no MCP configuration. Export only the game, required assets and runtime add-ons. Exclude tests, diagnostic bridges and developer plugins. Launch the exported binary outside the editor.

## Proposed task interface

Run from the repository root once the recipes exist. Each check should print actionable failures and exit nonzero on failure. Keep mutating fixes separate from verification.

| Recipe | Contract |
|---|---|
| `just setup` | Install the pinned development dependencies and import the project. |
| `just doctor` | Report resolved paths, versions, export templates and display availability. Fail on missing requirements for the selected job. |
| `just format` | Apply gdformat only to project-owned GDScript. |
| `just lint` | Check formatting without edits and run gdlint on the same files. |
| `just check` | Import, load project scripts, resources and scenes, and surface native diagnostics. |
| `just test` | Run fast GdUnit4 unit, parameterized and fixture tests headlessly. |
| `just verify` | Run doctor, lint, check and test without rendering or modifying tracked files. |
| `just test-scenes` | From v0.2. Exercise the teaching table through GdUnit4 Scene Runner on a display. |
| `just play` / `just screenshot` | Launch the lesson interactively or capture named rendered checkpoints. |
| `just export-linux` | From v0.2. Build the Linux desktop candidate with a checked-in export preset. Linux is the proposed first CI target. |
| `just test-random` | At MVP, run seeded full-deal invariants and report failing seeds and actions. |

Document the underlying invocations in the recipes so any developer or agent can reproduce a failure directly. Keep [Godot CLI](https://docs.godotengine.org/en/4.7/tutorials/editor/command_line_tutorial.html) options aligned with the pin. For example, `godot --headless --path . --import` prepares imports. A per-script `--check-only` invocation does not exercise every scene, resource or autoload.

## Typing and analysis

Godot decides whether the project compiles. Toolkit checks style. Use one formatter. Reserve gdradon complexity reports for review of growing tactical rules. [GDQuest’s formatter](https://github.com/GDQuest/GDScript-formatter) is a fallback to evaluate if parser compatibility becomes a problem.

In [Godot warning settings](https://docs.godotengine.org/en/4.7/classes/class_projectsettings.html#class-projectsettings-property-debug-gdscript-warnings-directory-rules), explicitly **include** `res://addons/dealtales` under the broader third-party add-on exclusion. Include examples and tests. Apply the same ownership boundaries to the formatter and linter.

- Promote untyped declarations, inference from Variant, unsafe calls, casts, property and method access, and unsafe void returns to errors. Initially require explicit declarations even when inference is safe.
- Treat unused variables, unused parameters, shadowing and unreachable code as errors. Mark intentionally unused callback parameters with an underscore. Resolve diagnostics at their source. Document any narrow adapter exception and test the conversion.
- Keep project-owned signal payloads and collections typed. Validate dynamic plug-in inputs before passing them into [domain code](rules.md#type-boundary).

## Continuous integration

Use GitHub Actions with [setup-godot](https://github.com/chickensoft-games/setup-godot) for the engine and templates. Evaluate [gdunit4-action](https://github.com/godot-gdunit-labs/gdunit4-action) for test execution and reporting. Pin actions by full commit. Avoid a second engine or test framework installation if the action already provisions them. Keep local recipes and CI on the same versions, test selection and failure criteria.

1. **Fast lane** — From v0.1. Run `just verify` on code changes. Publish the GdUnit4 report, imported version information and failure logs. Require nonzero test discovery.
2. **Rendered lane** — From v0.2. Run scene checks and capture checkpoints using a real display or a virtual display with a compatible renderer. Record resolution, renderer and frame or event ID. Headless success cannot establish legibility or input focus.
3. **Export lane** — From v0.2. Build and launch a desktop export. In v0.1 one export is launched by hand. Preserve the build and smoke-test evidence. At MVP add seeded runs and reviewed visual baselines. Consider [godot-ci](https://github.com/abarichello/godot-ci) only if reproducible packaging needs a container.

## Observing the lesson

Provide a typed, read-only observation through the test harness. Include fixture ID, rules revision, step ID, phase, active seat, public trick, authorized legal cards and restriction IDs, speaker, highlights and input ownership. Convert to JSON only when a tool requires it. Reading the observation must not advance dialogue, consume randomness or alter focus. Apply the same visibility filter to logs and screenshots as to the audience.

At the learner turn of [the fixture](teaching.md), expect J♣ then 9♣ on the table, 5♣ and K♣ legal, and table input enabled. A screenshot answers whether those cards are legible. The observation answers whether they are actionable.

## Optional developer experiments

[Godot Tools](https://github.com/godotengine/godot-vscode-plugin) provides editor integration. A standalone [GDScript analyzer](https://github.com/reactive-ui-toolkit/gdscript-analyzer) may provide advisory feedback. Neither replaces native validation.

**MCP is optional.** No default installation, required server, CI dependency or release gate. A developer may separately evaluate [satelliteoflove/godot-mcp](https://github.com/satelliteoflove/godot-mcp) for input, stepping and screenshots, or [Coding-Solo](https://github.com/Coding-Solo/godot-mcp) for editor and debug operations. Review and pin any bridge before use. Keep it local to a trusted development checkout and out of shared autoloads and exports. Reproduce findings with the regular fixtures and tests. An agent without MCP uses the same recipes, diagnostic snapshots and rendered artifacts.
