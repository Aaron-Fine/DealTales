# SPDX-License-Identifier: MPL-2.0
class_name KeyList
extends PanelContainer
## The keys of a table, for whoever asks with "?". It covers no card the
## learner holds, takes no press and stops nothing.

var _words: Label = ExampleStyle.label("", 15)


func _init(at: Vector2) -> void:
	name = "KeyList"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ExampleStyle.panel_box(1))
	position = at
	custom_minimum_size = Vector2(300.0, 0.0)
	z_index = 160
	_words.add_theme_constant_override("line_spacing", 5)
	# Without a stop a tab takes no room, and the key runs into its words.
	_words.tab_stops = PackedFloat32Array([110.0])
	add_child(_words)
	hide()


## One "key, what it does" per line.
func write(lines: PackedStringArray) -> void:
	_words.text = "\n".join(lines)


func toggle() -> void:
	visible = not visible


func text() -> String:
	return _words.text
