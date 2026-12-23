# SPDX-License-Identifier: MPL-2.0
class_name TableTools
extends HBoxContainer
## The six small buttons along the top of the full-hand table, each
## with its key: advice, the last trick, the rules, how much the table says, skip
## and the list of keys. They take clicks and never keyboard focus, which stays with the
## cards. The stage decides what each press does.

signal advice_pressed
signal trick_pressed
signal rules_pressed
signal talk_pressed
signal skip_pressed
signal keys_pressed

var _buttons: Dictionary[StringName, Button] = {}


func _init() -> void:
	name = "TableTools"
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 8)
	_add(&"advice", "AdviceTool", "A  Advice", advice_pressed)
	_add(&"trick", "TrickTool", "T  Last trick", trick_pressed)
	_add(&"rules", "RulesTool", "H  Rules", rules_pressed)
	_add(&"talk", "TalkTool", "C  Commentary: off", talk_pressed)
	_add(&"skip", "SkipTool", "S  Skip to my turn", skip_pressed)
	_add(&"keys", "KeysTool", "?  Keys", keys_pressed)
	_buttons[&"trick"].disabled = true


## What the buttons say and whether there is a trick to look back at.
## [param talk] is the commentary level in words. [param tricks] is how
## many tricks can be looked at: more than one once the hand is scored.
func update(talk: String, tricks: int) -> void:
	_buttons[&"talk"].text = "C  Commentary: %s" % talk
	_buttons[&"trick"].text = "T  All tricks" if tricks > 1 else "T  Last trick"
	_buttons[&"trick"].disabled = tricks == 0


## Takes the buttons away for good: the session is closed and nothing
## they ask for can be given.
func shut() -> void:
	hide()
	for made: Button in _buttons.values():
		made.disabled = true


## One button: trick, rules, talk or skip.
func button(key: StringName) -> Button:
	return _buttons[key]


## The buttons, for whoever must leave their clicks alone.
func controls() -> Array[Control]:
	var found: Array[Control] = []
	found.assign(_buttons.values())
	return found


func text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for made: Button in _buttons.values():
		parts.append(made.text)
	return "  |  ".join(parts)


func _add(key: StringName, node_name: String, words: String, pressed: Signal) -> void:
	var made: Button = ExampleStyle.small_button(words)
	made.name = node_name
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(pressed.emit)
	add_child(made)
	_buttons[key] = made
