# SPDX-License-Identifier: MPL-2.0
class_name TableTools
extends HBoxContainer
## The small buttons along the top of the full-hand table, each
## with its key: advice, the last trick, the rules, the settings, how much
## the table says, skip and the list of keys. Where the learner wants a clean
## table they fold into the last one. They take clicks and never keyboard
## focus, which stays with the cards. The stage decides what each press does.

signal hint_pressed
signal notes_pressed
signal pause_pressed
signal advice_pressed
signal trick_pressed
signal rules_pressed
signal settings_pressed
signal talk_pressed
signal skip_pressed
signal keys_pressed

## The row is out, not folded into one button.
var _row: bool = true
var _advice: bool = true
var _unfolded: bool = false
var _buttons: Dictionary[StringName, Button] = {}


func _init() -> void:
	name = "TableTools"
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 4)
	_add(&"advice", "AdviceTool", "A  Advice", advice_pressed)
	_add(&"hint", "HintTool", "G  Hint", hint_pressed)
	_add(&"notes", "NotesTool", "N  Notes", notes_pressed)
	_add(&"trick", "TrickTool", "T  Last trick", trick_pressed)
	_add(&"rules", "RulesTool", "H  Rules", rules_pressed)
	_add(&"settings", "SettingsTool", "O  Settings", settings_pressed)
	_add(&"talk", "TalkTool", "C  Commentary: off", talk_pressed)
	_add(&"skip", "SkipTool", "S  Skip", skip_pressed)
	_add(&"pause", "PauseTool", "Esc  Pause", pause_pressed)
	_add(&"keys", "KeysTool", "?  Keys", keys_pressed)
	_buttons[&"trick"].disabled = true


## What the buttons say and whether there is a trick to look back at.
## [param talk] is the commentary level in words. [param tricks] is how
## many tricks can be looked at: more than one once the hand is scored.
func update(talk: String, tricks: int) -> void:
	_buttons[&"talk"].text = "C  Commentary: %s" % talk
	_buttons[&"trick"].text = "T  All tricks" if tricks > 1 else "T  Last trick"
	_buttons[&"trick"].disabled = tricks == 0


## Which buttons are on the table: all, all but the advice, or one that
## opens the rest.
func follow(aids: TableAids) -> void:
	_row = aids.shows(TableAids.BUTTONS)
	_advice = aids.shows(TableAids.ADVICE)
	_arrange()


## Opens or folds a folded row. A row that is out stays.
func unfold(out: bool) -> void:
	_unfolded = out
	_arrange()


func _arrange() -> void:
	for made: Button in _buttons.values():
		made.visible = _row or _unfolded
	_buttons[&"advice"].visible = _advice and (_row or _unfolded)
	_buttons[&"hint"].visible = _buttons[&"advice"].visible
	_buttons[&"keys"].visible = true
	_buttons[&"keys"].text = "?  Keys" if _row else ("?  Close" if _unfolded else "?  Menu")


## Takes the buttons away for good: the session is closed and nothing
## they ask for can be given.
func shut() -> void:
	hide()
	for made: Button in _buttons.values():
		made.disabled = true


## One button: advice, trick, rules, settings, talk, skip or keys.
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
