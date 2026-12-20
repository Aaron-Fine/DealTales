# Working on DealTales

Read [the plan](docs/plan.md) and the relevant [acceptance criteria](docs/requirements.md) before editing. v0.1 is one face-up Hearts trick started by a host scene. v0.2 adds a complete hand and match. Keep commentary, saves, strategy profiles and simulation out until their milestone unless specifically requested.

## Current checkout

The Godot project, the pinned [manifest](dependencies.toml), the `justfile` and v0.1 are in place. Rules, strategies, the two ports and the session live under `addons/dealtales/`. The Simple Cards table adapter, the balloon presenter, the lesson scene and the host scene live under `examples/`. GdUnit4 tests for both are under `tests/`. The headless half of v0.2 is in place too: the complete convention as toggleable policies in `addons/dealtales/hearts/`, full-hand bots in `strategy/`, and `HandSession`, `HeartsGame` and `HeartsRunner` in `addons/dealtales/play/`. No example scene plays a full hand yet. `just test-random` runs the long invariant sweep. `just play` and `just play-host` open a window. `just screenshot`, `just export-linux` and `just export-play` exist and run locally, not in CI. Third-party add-ons are not committed. `just setup` fetches them at the pinned commits. For documentation changes verify relative links, requirement IDs, fixture arithmetic and consistency with the plan. Report which checks actually ran.

## Implementation conventions

- Follow [CONTRIBUTING.md](CONTRIBUTING.md) for licensing and notices. Preserve upstream add-ons. Keep project code under `addons/dealtales/`, examples under `examples/` and tests under `tests/`.
- Use typed GDScript and the pinned engine’s documentation. Declare parameter, return, field, local, collection and signal types. Validate dynamic data at adapters. Never weaken project warnings to clear a failure.
- Keep rule evaluation headless and side-effect free. Follow [the rules contract](docs/rules.md). Legal actions, card feedback and AI share one evaluation. Keep reasons for legality separate from strategic preferences.
- The session commits actions. A `TableView` displays them and a `LinePresenter` voices authored lines. Code under `addons/dealtales/` must not reference Simple Cards, Dialogue Manager or any other plug-in. Adapters live under `examples/`. Both plug-ins changed recently, so read the pinned source instead of recalling an API. Preserve ordinary player knowledge before adding face-up commentary. Never expose concealed cards through hints, diagnostics or delayed reactions.
- Reuse `hearts.last_club` for lesson scenes and tests, and seeded deals for full hands. Put expected results in assertions. Add a failing fixture for a reproduced defect when practical.

## Verification once the toolchain exists

1. On a fresh checkout run `just setup`, then `just doctor`. Use `just --list` to check available recipes. If setup fails, identify the missing dependency or version mismatch.
2. Run focused tests, then `just verify`. Review diagnostic output and test counts. A zero-test run is a failure.
3. For presentation or interaction changes run `just screenshot` and look at every image in `build/screenshots/`. It needs `xvfb-run` and opens no window on the desktop. Play the example by hand when a display is yours to use. Test both legal clubs, illegal off-suit selection and restart. For packaging changes run `just export-linux`, then `just export-play`. `just test-scenes` arrives with v0.2.
4. Record failures with version, fixture or seed, action sequence, expected result and observed result. Report skipped checks and why. Keep local logs and generated outputs out of commits.

MCP is optional. Do not require it for development, verification, CI or export. Use the CLI and rendered test artifacts when no bridge is available.
