# SPDX-License-Identifier: MPL-2.0
class_name DuelResultPanel
extends PanelContainer
## How a match ended, with another one a press away: who won, by how much
## and what was worth remembering about it.

signal review_requested
signal again_pressed
signal leave_pressed
## The one way on at a table a story opened.
signal continue_pressed

const BEST_TEXTS: Dictionary[Duel.GameId, String] = {
	Duel.GameId.CASSINO: "Your best deal: %s",
	Duel.GameId.CRIBBAGE: "Your best hand: %s",
	Duel.GameId.GIN: "Your best deal: %s",
}

var result: DuelResult
var figures: Dictionary[String, int] = {}
## Something the host adds, such as a first win against somebody.
var remark: String = ""
## What the game says about the end, such as a skunk.
var closing: String = ""
## True to leave what comes next to the story.
var hosted: bool = false
var _first: Button
var _leave: Button


func _ready() -> void:
	name = "Result"
	z_index = 5
	var won: bool = result.learner_won()
	var box: StyleBoxFlat = ExampleStyle.panel_box(2)
	box.bg_color = Color(TableSkin.worn().ink_panel, 0.97)
	box.set_corner_radius_all(18)
	box.set_content_margin_all(22)
	box.border_color = TableSkin.worn().gold
	add_theme_stylebox_override("panel", box)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	add_child(columns)
	var portrait: Portrait = Portrait.new(result.opponent_name, 58.0)
	portrait.mood = CharacterArt.Mood.RUEFUL if won else CharacterArt.Mood.PLEASED
	columns.add_child(portrait)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	columns.add_child(column)
	column.add_child(ExampleStyle.title(_headline(), 38))
	column.add_child(ExampleStyle.label(_score_line(), 19))
	var facts: PackedStringArray = PackedStringArray()
	if not closing.is_empty():
		facts.append(closing.trim_suffix("."))
	if not remark.is_empty():
		facts.append(remark)
	if result.best[Duel.Seat.LEARNER] > 0:
		facts.append(BEST_TEXTS[result.game] % DuelText.points(result.best[Duel.Seat.LEARNER]))
	if not hosted:
		column.add_child(ExampleStyle.label("Next challenge   ·   " + challenge(), 16))
	if not facts.is_empty():
		var more: Label = ExampleStyle.label("   ·   ".join(facts), 17)
		more.add_theme_color_override("font_color", TableSkin.worn().gold)
		column.add_child(more)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	if hosted:
		_first = _add_button(row, "Continue", continue_pressed)
	else:
		_first = _add_button(row, "Play again", again_pressed)
		_leave = _add_button(row, "Leave the table", leave_pressed)
	_add_button(row, "Review", review_requested)
	reset_size()
	# Under the table, so that the last hands stay in sight.
	position = Vector2(maxf(232.0, 491.0 - size.x * 0.5), 702.0 - size.y)
	_first.grab_focus()


func _add_button(row: HBoxContainer, words: String, pressed: Signal) -> Button:
	var made: Button = ExampleStyle.button(words, 20)
	made.name = words.get_slice(" ", 0)
	made.pressed.connect(pressed.emit)
	row.add_child(made)
	return made


## The button that has the focus first: play again, or continue.
func first_button() -> Button:
	return _first


## Null at a hosted table.
func leave_button() -> Button:
	return _leave


func _headline() -> String:
	if result.learner_won():
		return "You win!"
	return "%s wins." % result.opponent_name


func _score_line() -> String:
	return (
		"%s: you %d, %s %d, after %s."
		% [
			Duel.GAME_NAMES[result.game],
			result.scores[0],
			result.opponent_name,
			result.scores[1],
			DuelText.count_of(result.deals, "deal")
		]
	)


## Set a small goal informed by the last deal, including a scoreless loss.
func challenge() -> String:
	if result.scores[Duel.Seat.LEARNER] == 0:
		var starters: Dictionary[Duel.GameId, String] = {
			Duel.GameId.CASSINO: "Capture an ace for your first point.",
			Duel.GameId.CRIBBAGE: "Find a pair or a fifteen in your hand.",
			Duel.GameId.GIN: "Form two melds and shed your highest deadwood.",
		}
		return starters[result.game]
	match result.game:
		Duel.GameId.CASSINO:
			if figures.get("Sweeps", 0) > 0:
				var captured: int = figures.get("Cards captured", 0)
				return (
					"Beat your haul of %d cards in one deal." % captured
					if captured >= 27 and captured < 52
					else "Take at least 27 cards in one deal."
				)
			return "Clear the table in a single capture."
		Duel.GameId.CRIBBAGE:
			if figures.get("Pegging points", 0) >= 4:
				return "Peg a run of three or more."
			return "Peg exactly 31 before the count resets."
		_:
			return (
				"Win a deal without taking a face-up card."
				if figures.get("Gins", 0) > 0
				else "Go gin with no deadwood."
			)
