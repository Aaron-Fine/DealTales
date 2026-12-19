# Spike notes • v0.0

Created 2026-12-19 · Answers to the four [exit questions](plan.md#v00--throwaway-spike) · Two of four still open

The spike ran. One face-up trick of the [last-club fixture](teaching.md) plays from William's lead to the score, by keyboard or pointer, and restarts. No learner has seen it yet. The branch `spike/v0.0` is kept locally for that sitting. It is not pushed and is never merged. Delete it after the sitting.

## What ran

| Piece | Version that worked |
|---|---|
| Godot | 4.8-stable, standard build, `4.8.stable.official.6b1d9928d`, Linux x86_64, download checked against the published SHA-512 |
| Simple Cards v2 | 2.15, commit `d931fdc` |
| Dialogue Manager 4 | 4.3.0, commit `48d7f71` |
| Renderer | Compatibility (OpenGL 3). Screenshots under Xvfb with Mesa llvmpipe |

Both plug-ins were copied into `spike/addons/` by hand. Neither printed an error or a warning on import or at run time. The pinned commits needed no change.

```sh
git switch spike/v0.0
godot --headless --path spike --import
godot --path spike
```

A scripted run sends real key and mouse events and saves a screenshot at each step. Routes are `king` and `five`. Add `--font=serif`, `sans` or `lexend` to capture the balloon in a candidate font.

```sh
xvfb-run -a -s "-screen 0 1280x720x24" godot --path spike -- --autoplay=king --shots=/tmp/spike-shots
```

Remove `spike/.godot` before switching back to `main`. It is ignored only on the spike branch.

## 1. Could they say why the king took 13 points and why James could discard?

**NOT YET OBSERVED.** Needs a person who does not know Hearts.

## 2. Did they ask to play again or to see the next trick, unprompted?

**NOT YET OBSERVED.** The plan says to redesign the lesson before v0.1 code if the answer is no. That gate is still open. Fix William's second line first, see [question 4](#4-which-parts-of-the-plan-did-the-spike-make-wrong).

## 3. What fought in Simple Cards and Dialogue Manager?

Paths are relative to each plug-in's `addons/` folder at the pinned commit.

### Simple Cards

- **Focus is lost when the pointer leaves a card.** `Card._on_mouse_entered` grabs focus on hover and `Card._on_mouse_exited` releases it (`card/card.gd`). After a click and a pointer move off the hand, `gui_get_focus_owner()` was null and the arrow keys did nothing. The learner could not finish by keyboard. Workaround: on a `ui_*` press with no focus owner during the learner's turn, grab focus on the first card of the hand. About ten lines, ours to own.
- **Hover steals focus from everything else.** The same handler takes focus from a balloon or a button whenever the pointer crosses any card. Workaround: every hand that is not taking input gets `cards_focusable = false` and `mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED`. The learner's hand is unlocked only for their turn.
- **Keyboard navigation stops at the container.** `ContainerFocusNavigation` (`containers/internal/container_focus_navigation.gd`) sets left and right neighbours inside one `CardHand`. No wrap, no cross-container moves, no initial focus. Enough for one learner hand. We grab the first focus ourselves.
- **Pointer and keyboard do share one path.** Enter or Space on a focused card and a click both arrive as `Card.card_clicked(card)`. Both were refused the same way in the scripted run.
- **Refusal works through the target container.** `Card.move_to(target)` asks `CardContainer.can_accept_card`, which calls the overridable `_check_conditions(card)`. A `false` there makes `await card.move_to(...)` return `false` and the card never moves. The spike put the follow-suit check in a `CardHand` subclass. In v0.1 the session validates first and the adapter must not become a second validator.
- **A card draws nothing.** `Card` is a `BaseButton` with `self_modulate.a = 0`. The face, the focus ring and any highlight belong to a `CardLayout` scene. Focus arrives through `CardLayout._focus_in()` and `_focus_out()`. There is no built-in highlight or raised state. Raising used `Card.position_offset` followed by `CardContainer.arrange()`. The gold border is a flag on our own layout. Focus and teaching highlight stayed visually separate.
- **The layout registry is generated into the add-on.** `CardGlobal` (`card_global.gd`) reads `editor/layout_cache.json`. On every editor start, `--headless --import` included, `editor/layout_panel.gd` calls `LayoutCache.sync_cache()`. That rescans every `.tscn` for `metadata/is_layout`, rewrites `layout_cache.json` and regenerates `layout_ids.gd`. The upstream copy lists its own `examples/` layouts, so the first import edits two files inside the add-on. The cache also stores each scene's modification time, so a fresh checkout produces a new diff. There is no public call to register a layout at run time.
- **Dragging is on by default and has nowhere to go.** Cards drag after 10 px and `CardHand.enable_reordering` defaults to true. Only `CardSlot`, which holds one card, detects a drop. The spike set `undraggable = true` and `enable_reordering = false` and plays by click or key.
- **Layout.** `CardContainer` extends `Panel` and draws the theme's panel, so hands need a `StyleBoxEmpty` override. `LineShape` places cards in container-local coordinates and the container reports its size from the shape. `CardHand._on_card_focused` raises the focused card to `z_index` 900, which covers the index of an overlapping neighbour. The learner's hand needs spacing of at least one card width. Containers and cards built entirely in code worked.
- **Headless pointer input is not faithful.** Under `--headless` the synthetic click on 8♥ never reached the card, because hover logic reads `CardGlobal.get_cursor_position()`. Keys worked. Under Xvfb both worked. Pointer checks need a display.
- **No difference between 4.8 and 4.7.2.** The same scripted run gave the same focus trace and screenshots on both engines.

### Dialogue Manager

- **The example balloon was not usable as a start.** `example_balloon/example_balloon.gd` is a `CanvasLayer` on layer 100 with a full-screen `Balloon` control. It grabs focus, marks all unhandled input as handled, advances by keyboard only while `gui_get_focus_owner() == balloon`, and runs the whole conversation itself through `next()`. Simple Cards takes that focus on hover, and the learner's-turn line has to stay up while the cards own input. The spike wrote a balloon of about 75 lines instead. It ignores the mouse, reads input in `_input` behind a `waiting` flag, and reuses only `DialogueLabel` (`nodes/dialogue_label/dialogue_label.gd`).
- **One keyed line works as hoped.** `DialogueManager.get_next_dialogue_line(resource, cue, extra_game_states)` returns one `DialogueLine` with `character` and `text` and keeps no state between calls. Each lesson line is its own `~ cue` ending in `=> END`. This release says cue where older material says title. `{{refused_card}}` resolved from a plain object passed in `extra_game_states`.
- **Typing makes advance two presses.** `DialogueLabel.type_out()` reveals text at 0.02 s a character with a 0.3 s pause at sentence ends. By those defaults William's longest line takes about four seconds. The first press calls `skip_typing()` and the second advances. Decide in v0.1 whether lesson lines type at all.
- **Setup writes to the project.** `.dialogue` files compile only through the editor import plug-in, so the plug-in must be listed in `project.godot` for `--import`. The import adds the file to `internationalization/locale/translations_pot_files`. Both autoloads were declared by hand, since the plug-ins register them only from the editor.

## 4. Which parts of the plan did the spike make wrong?

1. **William's second line is false for this fixture.** [Step 1](teaching.md#first-lesson--one-trick-four-perspectives) says “count the clubs. We'll play all four right now. My plan won't help later”. William, Emily and the learner hold five clubs, J♣ 3♣ 9♣ 5♣ K♣. Three are played. Emily keeps 3♣ and the learner keeps one, so clubs can come round again and William's void does help. The same step says to show “all four clubs”. The spike shows the line as written with five cards raised. Rewrite the line or change the fixture before a learner sees it, since exit question 1 tests what they can explain. Resolved for v0.1 on 2026-12-19: the fixture stays and the line now points at James, who has no clubs and holds the queen. See [step 1](teaching.md#first-lesson--one-trick-four-perspectives). The later Hearts fixture in the same file calls Emily the last seat. She plays second.
2. **“Start from the add-on's example balloon”** in [ADR 007](architecture.md#adr-007--two-ports-no-plug-in-in-the-add-on). Start from `DialogueLabel` and our own input handling instead.
3. **“Keyboard focus comes from Simple Cards”** and “focus and activation need no custom input code”. Activation is native. First focus, focus recovery after the pointer leaves, and locking the other hands are ours.
4. **“Advance with one key or click.”** True only if lines do not type out.
5. **The engine rule cannot choose.** It falls back to 4.7.2 when no tagged GdUnit4 lists 4.8. No tagged GdUnit4 lists 4.7.2 either. See below.
6. **“Keep upstream code intact” and “a repeated setup should leave a clean worktree”** in [tooling](tooling.md). Simple Cards regenerates two files inside its own folder and Dialogue Manager edits `project.godot`. The manifest has to name those files as generated and say how they are committed or ignored.
7. **Drag in [ADR 005](architecture.md#adr-005--one-interaction-path).** Simple Cards has no drop target for a trick. Drag to play needs `CardSlot` nodes or custom code. Drop it from v0.1 or budget for it.
8. **“Delete the spike branch either way.”** It stays until the sitting has happened.

The two ports held up. Raise and clear highlights, lock input, animate one committed play and report completion all map onto calls that exist. `await card.move_to()` returns whether the card arrived.

Spike-only choices that are not decisions: the refusal line begins “Not the four of spades.” before the authored rule text, the result panel wording is the spike's, suits are drawn in code, and card indices use the engine's fallback font. All three dialogue font candidates fit the longest line in two lines at 24 px in a 1000 px balloon. Lexend runs widest. Picking one needs a person.

## Engine pin for v0.1

**Recommendation: pin Godot 4.7.2 with GdUnit4 v6.2.3. Move to 4.8.x when a tagged GdUnit4 release lists it.**

- Checked 2026-12-19. The newest GdUnit4 tag is v6.2.3, released 2026-11-01. Its compatibility table lists Godot 4.5 through 4.7.1. Unreleased `master`, labelled 7.0.0, lists 4.7, 4.7.1 and `4.8.dev7`. No tag lists 4.8, so the plan's condition for 4.8 fails.
- No tag lists 4.7.2 either. It is a patch on a listed minor and was released 2026-08-18, before v6.2.3. It is also the minimum Simple Cards accepts.
- The spike found no Simple Cards problem on 4.8. The condition that blocks 4.8 is GdUnit4 alone.
- Smoke run outside the repository on both engines: the spike project with GdUnit4 v6.2.3 added, three tests through `GdUnitCmdTool.gd`. Two passed, one deliberate failure was reported, exit code 100. Results were identical on `4.8.stable.official.6b1d9928d` and `4.7.2.stable.official.ed1daf0bf`. That is a smoke run. Scene Runner, mocks and the editor inspector were not exercised.
- Godot 4.8 has no patch release yet. Project files saved by a 4.8 editor may not open cleanly in 4.7.2, so author v0.1 scenes on the pinned engine from the start.

Not done: export templates are not installed. `Godot_v4.8-stable_export_templates.tpz` is 1.35 GB on the same release page as the editor. No export was launched.
