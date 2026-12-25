# Working on DealTales

Read [the plan](docs/plan.md) and the relevant [acceptance criteria](docs/requirements.md) before editing. v0.1 is one face-up Hearts trick started by a host scene. v0.2 adds a complete hand and match. v0.3 adds the teaching: profiles, commentary, praise, the rules page and a host story around a whole hand. v0.4 adds Cassino, Cribbage and Gin Rummy, a front door and advice. Keep Hearts mid-hand saves and simulation out unless specifically requested.

## Current checkout

The Godot project, the pinned [manifest](dependencies.toml), the `justfile` and v0.1 to v0.4 are in place. No person has yet been watched playing it.

- `addons/dealtales/` holds the rules as toggleable policies (`hearts/`), the bots (`strategy/`), the v0.1 lesson session and the two ports (`lesson/`), the full hand and match: `HandSession`, `HeartsGame` and `HeartsRunner` (`play/`), and the reason catalogue and teaching planner (`teaching/`). The three two-player games sit in `duel/` (what they share), `cassino/`, `cribbage/` and `gin/`. See [their page](docs/duel-games.md). [Using it](docs/using-it.md) says how a host starts a match and how to add a rule or a game. Strategy profiles, cues, the hand-boundary snapshot and the rules reference sit beside the code they extend.
- `examples/` holds the Simple Cards and Dialogue Manager adapters, the front door that is the main scene, its lobbies and the only code that writes a file (`front/`), the two-player tables (`duel/`), the Hearts menu, whose first entry plays a normal hand with the other hands face down and whose second shows every hand face up, and the settings chooser (`menu/`), the full-hand table with its commentary balloon, last-trick panel and authored character lines (`play/`), the rules page (`shared/rules/`), the settings all games share and the helpers they switch (`shared/settings/`), the look of everything in one resource (`shared/skin/`) with a second look in `skins/daylight/`, the teaching trick (`lesson/`) and the three host stories (`host/`): one around a trick, one around a whole hand that stores a `HandBoundary` and resumes from it, and one around a match of Cribbage, on a `DuelStage` with `hosted` set.
- The example project's own settings start at full commentary with the teaching bots. `PlaySettings.plain()` is the quiet v0.2 table, and most scene tests and scripted runs use it. A `HandSetup` nobody touches is still silent with three casual bots.
- `tests/` holds the GdUnit4 suites. Those under `tests/examples/` drive the scenes. `tools/drive/` holds the scripted rendered runs.
- Third-party add-ons are not committed. `just setup` fetches them at the pinned commits.

Recipes that exist today: `just setup`, `just doctor`, `just verify` (doctor, lint, check, check-typing, test-tools and the headless tests, 300 generated hands included), `just test-scenes` (the scene suites on a private Xvfb display), `just screenshot` (scripted runs with named checkpoints), `just baselines` (compares some of those checkpoints with the images under `tests/baselines/`), `just export-linux`, `just export-play` (the same runs in the exported build), `just test-random` (10,000 generated hands, about nine minutes), `just test-duels` (generated matches of the other three games), `just bench-techniques` (what each technique of a character is worth), `just sample-standout` (how often the standout judge fires over 1,600 hands, for the content bill) and `just check-typing`. `just play`, `just play-hand`, `just play-lesson`, `just play-host` and `just play-story` open a window, so do not use them on a shared desktop. `python3 tools/dev.py` deals the suites and the scripted runs out over several engines, each with a user folder of its own. CI runs three lanes: fast (`just verify` and 200 generated matches), rendered (`just test-scenes` and `just screenshot`) and export.

Two rules for anything an audience is given, in either visibility mode: it names a hand by the public ID (`hearts.match/hand1`), never by the seed or the deal's ID, and it names no leader while seats pass. See ADR 002 in [the architecture](docs/architecture.md).

For documentation changes verify relative links, requirement IDs, fixture arithmetic and consistency with the plan. Report which checks actually ran.

## Implementation conventions

- Follow [CONTRIBUTING.md](CONTRIBUTING.md) for licensing and notices. Preserve upstream add-ons. Keep project code under `addons/dealtales/`, examples under `examples/` and tests under `tests/`.
- Use typed GDScript and the pinned engine’s documentation. Declare parameter, return, field, local, collection and signal types. Validate dynamic data at adapters. Never weaken project warnings to clear a failure.
- Keep rule evaluation headless and side-effect free. Follow [the rules contract](docs/rules.md). Legal actions, card feedback and AI share one evaluation. Keep reasons for legality separate from strategic preferences.
- The session commits actions. A `TableView` displays them and a `LinePresenter` voices authored lines. Code under `addons/dealtales/` must not reference Simple Cards, Dialogue Manager or any other plug-in. Adapters live under `examples/`. Both plug-ins changed recently, so read the pinned source instead of recalling an API. Preserve ordinary player knowledge before adding face-up commentary. Never expose concealed cards through hints, diagnostics or delayed reactions.
- The lesson deals a random trick (`LessonDeals`). Tests and scripted runs set `trick` to `hearts.last_club`, and full hands use seeded deals.
- Take every colour, font, face and character name from `TableSkin` and `CastNames`, never from a constant or a literal name. Put expected results in assertions. Add a failing fixture for a reproduced defect when practical.

## Verification

1. On a fresh checkout run `just setup`, then `just doctor`. Use `just --list` to check available recipes. If setup fails, identify the missing dependency or version mismatch.
2. Run focused tests, then `just verify`. Review diagnostic output and test counts. A zero-test run is a failure.
3. For presentation or interaction changes run `just test-scenes` and `just screenshot`, and look at every image in `build/screenshots/`. It needs `xvfb-run` and opens no window on the desktop. Play the example by hand when a display is yours to use. Test both legal clubs, illegal off-suit selection and restart. For packaging changes run `just export-linux`, then `just export-play`.
4. Record failures with version, fixture or seed, action sequence, expected result and observed result. Report skipped checks and why. Keep local logs and generated outputs out of commits.

MCP is optional. Do not require it for development, verification, CI or export. Use the CLI and rendered test artifacts when no bridge is available.
