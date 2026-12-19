# Working on DealTales

Read [the plan](docs/plan.md) and the relevant [acceptance criteria](docs/requirements.md) before editing. The first milestone is a throwaway spike, then one face-up Hearts trick started by a host scene. Keep later match, variant and simulation features out of the POC unless specifically requested.

## Current checkout

The Godot project, the pinned [manifest](dependencies.toml), the `justfile` and the headless v0.1 core are in place. Rules, strategies, the two ports and the session live under `addons/dealtales/` with GdUnit4 tests under `tests/`. The example adapters, scenes and export under `examples/` may not be present yet, so check before relying on `just play`. Third-party add-ons are not committed. `just setup` fetches them at the pinned commits. For documentation changes verify relative links, requirement IDs, fixture arithmetic and consistency with the plan. Report which checks actually ran.

## Implementation conventions

- Follow [CONTRIBUTING.md](CONTRIBUTING.md) for licensing and notices. Preserve upstream add-ons. Keep project code under `addons/dealtales/`, examples under `examples/` and tests under `tests/`.
- Use typed GDScript and the pinned engine’s documentation. Declare parameter, return, field, local, collection and signal types. Validate dynamic data at adapters. Never weaken project warnings to clear a failure.
- Keep rule evaluation headless and side-effect free. Follow [the rules contract](docs/rules.md). Legal actions, card feedback and AI share one evaluation. Keep reasons for legality separate from strategic preferences.
- The session commits actions. A `TableView` displays them and a `LinePresenter` voices authored lines. Code under `addons/dealtales/` must not reference Simple Cards, Dialogue Manager or any other plug-in. Adapters live under `examples/`. Both plug-ins changed recently, so read the pinned source instead of recalling an API. Preserve ordinary player knowledge before adding face-up commentary. Never expose concealed cards through hints, diagnostics or delayed reactions.
- Reuse `hearts.last_club` for scenes and tests. Put expected results in assertions. Add a failing fixture for a reproduced defect when practical.

## Verification once the toolchain exists

1. On a fresh checkout run `just setup`, then `just doctor`. Use `just --list` to check available recipes. If setup fails, identify the missing dependency or version mismatch.
2. Run focused tests, then `just verify`. Review diagnostic output and test counts. A zero-test run is a failure.
3. From v0.2, for presentation or interaction changes run `just test-scenes` and inspect `just screenshot` output. Before then, play the example by hand. Test both legal clubs, illegal off-suit selection and restart. For packaging changes launch the export.
4. Record failures with version, fixture or seed, action sequence, expected result and observed result. Report skipped checks and why. Keep local logs and generated outputs out of commits.

MCP is optional. Do not require it for development, verification, CI or export. Use the CLI and rendered test artifacts when no bridge is available.
