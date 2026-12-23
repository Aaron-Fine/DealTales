# SPDX-License-Identifier: MPL-2.0
class_name DuelResultPanel
extends PanelContainer
## How a match ended, with another one a press away.

signal again_pressed
signal leave_pressed

var result: DuelResult
var _again: Button
var _leave: Button


func _ready() -> void:
	name = "Result"
	z_index = 5
	var box: StyleBoxFlat = ExampleStyle.panel_box(2)
	box.set_content_margin_all(26)
	box.border_color = ExampleStyle.ACCENT if result.learner_won() else ExampleStyle.PANEL_BORDER
	add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	var other: String = Duel.character_name(result.opponent)
	column.add_child(
		ExampleStyle.label("You win!" if result.learner_won() else "%s wins." % other, 40, true)
	)
	column.add_child(
		ExampleStyle.label(
			(
				"%s: you %d, %s %d. %s dealt."
				% [
					Duel.GAME_NAMES[result.game],
					result.scores[0],
					other,
					result.scores[1],
					DuelText.capital(DuelText.count_of(result.deals, "hand"))
				]
			),
			20
		)
	)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	_again = ExampleStyle.button("Play again", 20)
	_again.name = "Again"
	_again.pressed.connect(again_pressed.emit)
	row.add_child(_again)
	_leave = ExampleStyle.button("Leave the table", 20)
	_leave.name = "Leave"
	_leave.pressed.connect(leave_pressed.emit)
	row.add_child(_leave)
	reset_size()
	# Under the table, so that the last hands stay in sight.
	position = Vector2(491.0 - size.x * 0.5, 500.0)
	_again.grab_focus()


func leave_button() -> Button:
	return _leave
