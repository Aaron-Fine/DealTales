# SPDX-License-Identifier: MPL-2.0
class_name NumberStepper
extends HBoxContainer
## A number between a minus and a plus button. The buttons take no keyboard
## focus: whoever shows the number also listens for Left and Right.

## A button was pressed: change the number by [param amount].
signal stepped(amount: int)

var number: int = 0:
	set(value):
		number = value
		_label.text = str(value)

var _label: Label = ExampleStyle.label("0", 34, true)


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 14)
	_label.custom_minimum_size = Vector2(70.0, 0.0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_button("–", -1))
	add_child(_label)
	add_child(_button("+", 1))


func _button(words: String, amount: int) -> Button:
	var made: Button = ExampleStyle.button(words, 24)
	made.custom_minimum_size = Vector2(56.0, 0.0)
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(stepped.emit.bind(amount))
	return made
