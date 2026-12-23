# SPDX-License-Identifier: MPL-2.0
class_name ExampleStyle
extends RefCounted
## Fonts and colors shared by the example scenes.
##
## The dialogue font is a provisional default. To try another candidate from
## docs/provenance.md, add its folder under examples/fonts/ and change the
## one TableSkin.worn().dialogue_font line below.


static func label(text: String, font_size: int, bold: bool = false) -> Label:
	var made: Label = Label.new()
	made.text = text
	made.add_theme_font_override(
		"font", TableSkin.worn().interface_bold_font if bold else TableSkin.worn().interface_font
	)
	made.add_theme_font_size_override("font_size", font_size)
	made.add_theme_color_override("font_color", TableSkin.worn().text)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


## A title in the serif of the dialogue.
static func title(text: String, font_size: int) -> Label:
	var made: Label = label(text, font_size)
	made.add_theme_font_override("font", TableSkin.worn().dialogue_font)
	made.add_theme_color_override("font_color", TableSkin.worn().title)
	return made


static func panel_box(border_width: int = 2) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = TableSkin.worn().panel
	box.set_corner_radius_all(10)
	box.set_border_width_all(border_width)
	box.border_color = TableSkin.worn().panel_border
	box.set_content_margin_all(14)
	return box


static func button(text: String, font_size: int = 20) -> Button:
	var made: Button = Button.new()
	made.text = text
	made.add_theme_font_override("font", TableSkin.worn().interface_bold_font)
	made.add_theme_font_size_override("font_size", font_size)
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = TableSkin.worn().button
	normal.set_corner_radius_all(8)
	normal.set_border_width_all(2)
	normal.border_color = TableSkin.worn().panel_border
	normal.set_content_margin_all(10)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = TableSkin.worn().button_hover
	hover.shadow_color = Color(TableSkin.worn().accent, 0.24)
	hover.shadow_size = 3
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = TableSkin.worn().button_pressed
	pressed.border_color = TableSkin.worn().accent
	var focus: StyleBoxFlat = StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_corner_radius_all(10)
	focus.set_border_width_all(4)
	focus.border_color = TableSkin.worn().focus
	focus.set_expand_margin_all(5)
	made.add_theme_stylebox_override("normal", normal)
	made.add_theme_stylebox_override("hover", hover)
	made.add_theme_stylebox_override("pressed", pressed)
	made.add_theme_stylebox_override("focus", focus)
	made.add_theme_color_override("font_color", TableSkin.worn().text)
	return made


## A low button for a row of tools along an edge.
static func small_button(text: String) -> Button:
	var made: Button = button(text, 14)
	for state: String in ["normal", "hover", "pressed"]:
		var box: StyleBoxFlat = made.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		box.set_content_margin_all(4)
		box.content_margin_left = 9
		box.content_margin_right = 9
		box.set_border_width_all(1)
		box.set_corner_radius_all(14)
		made.add_theme_stylebox_override(state, box)
	var off: StyleBoxFlat = made.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	off.bg_color = Color(0.08, 0.12, 0.1, 0.5)
	off.border_color = Color(TableSkin.worn().panel_border, 0.3)
	made.add_theme_stylebox_override("disabled", off)
	made.add_theme_color_override("font_disabled_color", Color(TableSkin.worn().text_muted, 0.6))
	return made


static func dress(surface: ColorRect) -> void:
	var felt: ShaderMaterial = ShaderMaterial.new()
	felt.shader = preload("res://examples/shared/fx/felt.gdshader")
	surface.material = felt


static func controls(muted: bool, reduced: bool) -> String:
	return (
		"M  %s     ·     V  %s"
		% ["Unmute" if muted else "Mute", "Full motion" if reduced else "Reduce motion"]
	)
