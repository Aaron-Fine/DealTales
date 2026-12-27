# Put a card game in a visual novel

A ticket clerk offers a shortcut if you beat him at Cribbage. You want to write the two conversations that follow and return to your own dialogue scene between deals. The [sample encounter](../examples/host/station_game.tres) supplies the game and the names of the branches. The novel supplies the words.

## Move the tables into another project

From a DealTales Git checkout, run `python3 tools/dev.py host-kit ../dealtales.zip` with Python 3.11 or later. The command packages the working copies of tracked rules, tables, assets and notices. It needs no engine or development plug-ins. Choose a new archive name each time. Untracked files, tests, editor caches, the standalone project settings and third-party plug-ins stay out.

1. Unpack into a staging folder. Compare the paths with your project first. Godot class names are global. Resolve collisions before copying files.
2. Copy `addons/dealtales/` and the full `examples/` tree to those same paths under your project root. The supplied scenes use absolute `res://` paths. Keep the bundled notices in `DealTales-notes/` and the asset licenses. The novel keeps its own main scene, input map and window settings.
3. Install the Simple Cards and Dialogue Manager versions marked `runtime = true` in `DealTales-notes/dependencies.toml`. Enable both editor plug-ins. Check that the project has exactly one autoload named `CardGlobal` pointing to `res://addons/simple_cards/card_global.gd` and one named `DialogueManager` pointing to `res://addons/dialogue_manager/dialogue_manager.gd`. Let Godot finish importing the dialogue and assets.
4. Try the sample encounter before writing a chapter. Use the pinned Godot 4.7.2 build for parity. For a custom UI, copying only `addons/dealtales/` gives you the rules and opponents without either plug-in.

## Fit the table to the novel

Give the table a parent Control with the space you want to use. It centers a 1280×720 layout inside that rectangle at a uniform scale and follows resizes. Place the parent's edges inside any device safe area. Wide or tall panels leave unused margins. Text and buttons shrink along with the cards, so use a landscape panel as large as practical. This layout does not reflow for phones.

The table captures pointer input within its panel while mounted. Hiding the wrapper disables processing for the table. On exit the wrapper restores focus if the previous control is still available. Keep the novel's own dialogue shortcuts suspended during play, especially handlers in `_input` that run before Godot routes keys to controls.

## Add an encounter

1. Use the Godot project with its example tables and pinned plug-ins. Add a [StoryTable](../examples/host/story_table.gd) as a full-rect child of your novel's UI. Keep the chapter controller alive and suspend its own advance and skip inputs during play.
2. Duplicate the sample resource in Godot. Give each encounter a stable, unique ID such as `station.ticket_office`. Save it alongside that chapter. Set the game, target, opponent and destinations in the Inspector. Assign the resource to the chapter's exported field.
3. Call `play` when the dialogue reaches the table. Connect the signals once. Keep one save entry per encounter ID per novel save slot. Return the same entry on the next call, including when resuming after a chapter break.
4. On completion clear the entry and dispatch the chosen destination to your dialogue engine. A loss can advance the plot. A retry is the author's decision.

For Hearts, set the number of hands. All three characters sit at the table. For a duel, choose one character and a legal target. Zero uses the usual target. Cassino accepts 21, 11 or 1, Cribbage accepts 121, 61 or 31, and Gin Rummy accepts 100, 50 or 1. A target of 1 selects the one-deal option. A fixed positive seed makes a rehearsal repeatable. Zero requests a fresh deal.

## Chapter controller

This example uses signals so the chapter can choose its own dialogue engine. Connect `branch_requested` to that engine. Store `slots` with the novel's other variables, restore it before calling `play_cards`, and save whenever `save_changed` fires.

```gdscript
extends Control

signal branch_requested(label: StringName)
signal save_changed

@export var encounter: CardEncounter
@onready var cards: StoryTable = $StoryTable
var slots: Dictionary = {}


func _ready() -> void:
    cards.checkpoint.connect(_keep)
    cards.between.connect(_between)
    cards.left.connect(_left)
    cards.ended.connect(_ended)


func play_cards() -> void:
    var saved: Variant = slots.get(String(encounter.encounter_id), {})
    if saved is Dictionary:
        var data: Dictionary = saved
        if encounter.play(cards, data):
            return
    branch_requested.emit(&"offer_restart")


func _keep(data: Dictionary) -> void:
    slots[String(encounter.encounter_id)] = data
    save_changed.emit()


func _between(scores: Array[int], data: Dictionary) -> void:
    _keep(data)
    var ahead: bool = scores[0] > scores[1]
    if encounter.game == CardEncounter.Game.HEARTS:
        ahead = scores[Hearts.Seat.LEARNER] == scores.min()
    branch_requested.emit(&"confident" if ahead else &"regroup")


func _left(data: Dictionary) -> void:
    _keep(data)
    branch_requested.emit(&"put_away")


func _ended(result: StoryTable.Outcome, _scores: Array[int]) -> void:
    slots.erase(String(encounter.encounter_id))
    save_changed.emit()
    branch_requested.emit(encounter.destination(result))
```

The between-deal branches should call `play_cards()` again when the player chooses to continue. The example treats a share of the Hearts lead as a reason for confidence. Its duel branch groups ties with trailing scores.

## What the host may observe

| Signal | When it fires | What to do |
|---|---|---|
| `moment(key)` | A public reaction at a duel table or a fresh Hearts cue | Record a flag or change an expression. Queue longer dialogue for the next break. |
| `checkpoint(data)` | A duel deals, finishes a non-final deal or is put away | Update the private save slot while the table remains mounted. |
| `between(scores, data)` | A completed hand or deal returns control before the match ends | Branch on public scores. The table has been removed. |
| `left(data)` | The player leaves unfinished play | Keep the slot. Empty data means the first Hearts hand must start again. |
| `ended(outcome, scores)` | The player acknowledges the final score or leaves a finished match | Clear the slot and choose a destination. A tied win in Hearts has its own outcome. |

Duel scores are learner first. For Hearts use the seat enum. Save data is private and may include a seed and random generator state. Never interpolate it into dialogue. The wrapper packs large integers for JSON. Keep the dictionary intact. Duel saves replay the current deal from its beginning, Hearts saves start at the next hand boundary. A fresh first Hearts hand can be reproduced with a fixed seed. The host can remember which reactions it has already used if a deal repeats.

A wrong encounter ID, mismatched game, invalid setup or occupied table can cause `play` to return false. Offer recovery and preserve the slot until the player accepts a restart. Keep IDs versioned if a revised chapter must reject older matches. A saved game carries its original rules and opponent.

## Going beyond the resource

[CardEncounter](../examples/host/card_encounter.gd) is a small optional adapter. Call `start_hearts` with a typed `HandSetup` or `start_duel` with a `DuelSetup` for custom rules, names or strategies. Reattach custom duel profiles through the third argument of `resume`. Code and scene nodes are never serialized. Use the host's `aids`, `fast`, `muted` and `reduced_motion` before play. The wrapper does no file I/O and never updates the standalone game's records.

For a short dialogue puzzle, call `CardExercise.make(CardExercise.Topic.PEG, 22)`. Present its goal, question and options, then show `feedback(index)`. The two hints can be offered independently. This path requires only the rules add-on.

See [the integration tests](../tests/examples/story_table_test.gd) for actual save round trips and [the lower-level examples](using-it.md) for fully custom presentation.
