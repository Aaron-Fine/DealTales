# Use DealTales in your own game

Added 2026-12-23 · v0.4

The add-on is rules, opponents and teaching with no picture of its own. You bring the table. The tables in `examples/` are yours to copy or to replace.

For all four games in a visual novel, start with [a reusable encounter](visual-novel.md). It connects the existing tables to your chapter controller and save slots. The examples below show the lower-level APIs.

## What to copy

| You want | Copy |
|---|---|
| The rules, the opponents and what they say, with your own table | `addons/dealtales/` alone. It needs no other add-on. `tools/isolation_smoke.gd` plays all four games in a project that holds nothing else. |
| Any supplied table, including a story encounter | Copy the full `examples/` tree alongside `addons/dealtales/`, including fonts, sounds, skins and menus. Install Simple Cards and Dialogue Manager at the commits in [the manifest](../dependencies.toml). |

Use the [host kit instructions](visual-novel.md#move-the-tables-into-another-project) to prepare a ZIP without the standalone project settings.

Keep the license headers and notices. See [CONTRIBUTING](../CONTRIBUTING.md) and [the sources](provenance.md).

## A two-player match in a few lines

The scene asks for one thing at a time, shows it, and asks again.

```gdscript
var session: DuelSession = DuelSession.new(DuelSetup.of(Duel.GameId.CASSINO, 7))


func _go_on() -> void:
	var beat: DuelBeat = session.next()
	while beat != null:
		if beat.line != null:
			print(beat.line.text)
		beat = session.next()
	if session.is_match_over():
		finished.emit(session.result())
	elif session.is_deal_over():
		session.deal_next()
		_go_on()


## Call this with what the player chose.
func _on_move_chosen(move: DuelMove) -> void:
	var answer: DuelCheck = session.offer(move)
	if answer.allowed:
		_go_on()
	else:
		print(answer.text)
```

`session.view()` is all the player may know, to draw the table from. `DuelResult` holds the scores and the cues of the match, for your story to react to. `session.to_resume()` gives a `DuelSetup` whose `to_data()` you store. `DuelSetup.from_data()` reads it back, or returns null when it is damaged.

## A hand of Hearts in a story

`examples/host/host_hand.gd` is the whole of it: start a hand, wait for the result, choose the next line from the cues, store the `HandBoundary` and go on another day. The table is a `TableView` and the voice a `LinePresenter`, [two small classes](architecture.md#adr-007--two-ports-no-plug-in-in-the-add-on) you extend.

## A two-player match in a story

`examples/host/host_duel.gd` puts a match of Cribbage into a snowed-in evening. William talks between the deals, and what he says follows the score, the best moment of the deal and whose deal is next. `just play-story` opens it, and so does the Cribbage lobby.

1. Make the table with `DuelTables.make(setup)` and set `hosted` before you add it. “Next deal”, “Play again” and “Leave the table” then become one “Continue”.
2. Connect `continue_requested`. It comes after every deal and once more after the match. You may free the table at once.
3. Read what happened: `session.scores()`, `session.cues` and, at the end, `session.result()`.
4. Store `session.to_resume().to_data()`. For the next deal, or on another evening, make a new table from `DuelSetup.from_data()`. It returns null for damaged data, so have a line ready.
5. Connect `exit_requested` too. That is Leave in the pause that Esc opens, and `to_resume()` then goes back to the start of that deal, with the same cards. When you keep the match, set `stage.leave_note = DuelTables.kept_note.bind(stage)`, and the pause says so. On a `HandStage`, `leave_note` is the text itself.

The stored data holds the seed. Keep it in your save and off the screen.

For another game or character change `make_setup()`, `_is_ours()`, `MOMENTS` and the dialogue file. The cues each game gives are in `DuelReactions.KEYS`. The skunk and the pegging board are Cribbage's own.

## Give it your own look

One `TableSkin` resource holds the cards, the characters, the room, the fonts and the colours of every table in `examples/`. A new one is the look you see now, so you change only what should differ.

1. In the editor make a new `TableSkin` resource and save it, or copy `examples/skins/daylight/daylight.tres`. That one renames everybody and brings pictures of its own.
2. Fill in what you have.
3. Name the file in the project setting `dealtales/table_skin`, or call `TableSkin.wear(load("res://my_skin.tres"))` before a table is built. A table that is up keeps its look. `TableSkin.wear(null)` goes back to the usual one.

| You have | Put it in |
|---|---|
| A card back | `back`, 96 by 134 or a multiple. Without a picture `back_color` and `back_mark` colour the drawn one. |
| A whole deck of faces | `face_folder`, with files named for the cards: `QS.png`, `TH.png`. Some cards only: `faces`. The rest are drawn. |
| Your own courts | `middles`, 50 by 108 or a multiple. The corner is still printed. |
| A two-colour or a four-colour deck | `clubs`, `diamonds`, `spades` and `hearts` |
| Characters | `characters`, one `CharacterSkin` each: the name on screen, a colour, a mark, a face, and a figure to sit behind the table. The faces for pleased and rueful are optional. |
| Their own words | `hand_lines`, `trick_lines`, `duel_lines` and `table_talk`, each a dialogue file like the usual one. The table says a missing line of the first three in plain words. |
| A background | `backdrop`, a picture behind the table. `backdrop_shade` darkens it so that text can be read. With `open_room` there is no wall, and your own scene shows behind the table. |
| A user interface | The fonts, the panel and button colours, `accent` and `focus` |

A character keeps its key, `william`, `emily` or `james`, whatever the name. The key decides how it plays and which lines it says, and saved matches name it. `CastNames` holds the names, so the rules page and the add-on's sentences use them too. If you copied only the add-on, call `CastNames.rename(&"william", "Theo")`.

The lines in `lesson_lines.dialogue` and the three host stories are the example's own. Copy them for your story and change them. The names in them are replaced as well.

For one two-player match alone, `DuelSetup.opponent_name` changes the name. A name no skin knows has no face.

Everything is written in English. The dialogue lines have keys and can be translated. The sentences the add-on puts together itself, such as reasons and rules, are English code and have no translation yet.

## Decide how much the table helps

A table reads a `TableAids` and follows every change to it at once. Pick a level before you add the table, for a lesson or for a scene that should stay quiet:

```gdscript
stage.aids = TableAids.of(TableAids.Level.CLEAN)
stage.aids.switch(TableAids.MELDS, false)
```

`GUIDED` is what you get when you set nothing. `HandStage`, every `DuelStage` and the two stories that play whole hands or matches take one. Keep `to_data()` in your save and give it back to `read()`. The player can change it with O, and the page they see is `TableSettings`, which you can also open from a menu of your own. The aids say nothing about commentary: that is `commentary` in the setup of a match.

## Add to it

**A rule option for a two-player game.**

1. Add a `DuelOption` to the rules of the game. Its first value is the default. The lobby builds its row from it.
2. Read it in the game's `check` and `commit`.
3. Say it in `DuelRulesReference` and add a row to [the conventions](duel-games.md#conventions).
4. Test both values. `just test-duels` then plays generated matches with it.

A stored match that lacks the new option takes the default.

**A way of playing for a two-player game.** A character is a `DuelProfile`: a list of `DuelTechnique`s with weights. The planner adds up what each technique thinks of every legal move, so they layer, and one you add works beside the others.

1. Extend `DuelTechnique`. `value()` says what a move is worth in points of the game. `matters()` may turn it up or down with the score or the stage of the deal. `explain()` gives the reason when it decides.
2. Put it into a profile: `CassinoTechniques.profile(Duel.Character.EMILY).with_technique(MyTechnique.new(), 1.0)`. `without(&"build")` leaves one out.
3. Hand the profile to `DuelSetup.opponent_profile`, or change the character for good in the game's `techniques` file.
4. Measure it. `just bench-techniques cassino emily 50` plays the character against itself with one technique less.

A technique sees a `DuelOutlook`, which is built from what its own side may know.

**A fifth game for two.**

1. Write a `DuelGame`, a `DuelView` that cannot name a hidden card, a `DuelOutlook` with its techniques and profiles, and a `DuelJudge`. The smallest example is `addons/dealtales/cassino/`.
2. Name it in `Duel.GameId` and make its four parts in `DuelKit`.
3. Add its lessons to `DuelLessons` and its pages to `DuelRulesReference`.
4. Extend `DuelStage` for its table and add it to the front door.
5. Add it to `tools/duel_runs.gd`, and a scripted run to `tools/dev.py`.

**A rule for Hearts.** Follow [the rules contract](rules.md). A policy is one entry in `HeartsSettings.catalog()`, and the settings page and the rules page are built from it.
