# Use DealTales in your own game

Added 2026-12-23 · v0.4

The add-on is rules, opponents and teaching with no picture of its own. You bring the table. The tables in `examples/` are yours to copy or to replace.

## What to copy

| You want | Copy |
|---|---|
| The rules, the opponents and what they say, with your own table | `addons/dealtales/` alone. It needs no other add-on. `tools/isolation_smoke.gd` plays all four games in a project that holds nothing else. |
| The two-player tables too | Also `examples/duel/`, `examples/shared/` and `examples/front/`, with Simple Cards and Dialogue Manager at the commits in [the manifest](../dependencies.toml). |
| The Hearts table and its stories | Also `examples/play/`, `examples/lesson/` and `examples/host/`. |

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

## Change who sits at the table

- **Two-player games.** Set `DuelSetup.opponent_name`. The way of playing stays that of the character chosen in `opponent`.
- **Hearts.** Names are in `HandText.SEAT_NAMES`, and in `SPEAKER_NAMES` of the balloon that shows the lines.
- **What they say.** The lines are in `duel_lines.dialogue`, `character_lines.dialogue`, `table_talk.dialogue` and `lesson_lines.dialogue`. A key with no line falls back to a plain sentence from the add-on, so you can fill them in one at a time.
- **How they look.** `CharacterArt` draws the three faces from shapes.

Everything is written in English. The dialogue lines have keys and can be translated. The sentences the add-on puts together itself, such as reasons and rules, are English code and have no translation yet.

## Add to it

**A rule option for a two-player game.**

1. Add a `DuelOption` to the rules of the game. Its first value is the default. The lobby builds its row from it.
2. Read it in the game's `check` and `commit`.
3. Say it in `DuelRulesReference` and add a row to [the conventions](duel-games.md#conventions).
4. Test both values. `just test-duels` then plays generated matches with it.

A stored match that lacks the new option takes the default.

**A fifth game for two.**

1. Write a `DuelGame`, a `DuelView` that cannot name a hidden card, a `DuelStrategy` and a `DuelJudge`. The smallest example is `addons/dealtales/cassino/`.
2. Name it in `Duel.GameId` and make its four parts in `DuelKit`.
3. Add its lessons to `DuelLessons` and its pages to `DuelRulesReference`.
4. Extend `DuelStage` for its table and add it to the front door.
5. Add it to `tools/duel_runs.gd`, and a scripted run to `tools/dev.py`.

**A rule for Hearts.** Follow [the rules contract](rules.md). A policy is one entry in `HeartsSettings.catalog()`, and the settings page and the rules page are built from it.
