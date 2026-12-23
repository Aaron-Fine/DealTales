# SPDX-License-Identifier: MPL-2.0
class_name ExampleStyle
extends RefCounted
## Fonts and colors shared by the example scenes.
##
## The dialogue font is a provisional default. To try another candidate from
## docs/provenance.md, add its folder under examples/fonts/ and change the
## one DIALOGUE_FONT line below.

const INTERFACE_FONT: FontFile = preload(
	"res://examples/fonts/atkinson-hyperlegible-next/AtkinsonHyperlegibleNext-Regular.ttf"
)
const INTERFACE_BOLD_FONT: FontFile = preload(
	"res://examples/fonts/atkinson-hyperlegible-next/AtkinsonHyperlegibleNext-Bold.ttf"
)
const DIALOGUE_FONT: FontFile = preload(
	"res://examples/fonts/source-serif-4/SourceSerif4-Regular.ttf"
)

const FELT: Color = Color("1f5c42")
const FELT_DARK: Color = Color("17452f")
const TEXT: Color = Color("f4f1e6")
const TEXT_MUTED: Color = Color("b9cdbf")
const PANEL: Color = Color(0.05, 0.07, 0.09, 0.94)
const PANEL_BORDER: Color = Color("cdb374")
## Marks what the learner may act on now, and nothing else.
const ACCENT: Color = Color("f2b705")
## The quiet gold of rims, rings and titles.
const GOLD: Color = Color("e0bd6a")
const TITLE: Color = Color("ffe9b8")
const INK_PANEL: Color = Color("17231f")
const FOCUS: Color = Color("3fa9ff")


static func label(text: String, font_size: int, bold: bool = false) -> Label:
	var made: Label = Label.new()
	made.text = text
	made.add_theme_font_override("font", INTERFACE_BOLD_FONT if bold else INTERFACE_FONT)
	made.add_theme_font_size_override("font_size", font_size)
	made.add_theme_color_override("font_color", TEXT)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


## A title in the serif of the dialogue.
static func title(text: String, font_size: int) -> Label:
	var made: Label = label(text, font_size)
	made.add_theme_font_override("font", DIALOGUE_FONT)
	made.add_theme_color_override("font_color", TITLE)
	return made


static func panel_box(border_width: int = 2) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = PANEL
	box.set_corner_radius_all(10)
	box.set_border_width_all(border_width)
	box.border_color = PANEL_BORDER
	box.set_content_margin_all(14)
	return box


static func button(text: String, font_size: int = 20) -> Button:
	var made: Button = Button.new()
	made.text = text
	made.add_theme_font_override("font", INTERFACE_BOLD_FONT)
	made.add_theme_font_size_override("font_size", font_size)
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color("17332a")
	normal.set_corner_radius_all(8)
	normal.set_border_width_all(2)
	normal.border_color = PANEL_BORDER
	normal.set_content_margin_all(10)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color("24493d")
	hover.shadow_color = Color(ACCENT, 0.24)
	hover.shadow_size = 3
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = Color("0f231c")
	pressed.border_color = ACCENT
	var focus: StyleBoxFlat = StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_corner_radius_all(10)
	focus.set_border_width_all(4)
	focus.border_color = FOCUS
	focus.set_expand_margin_all(5)
	made.add_theme_stylebox_override("normal", normal)
	made.add_theme_stylebox_override("hover", hover)
	made.add_theme_stylebox_override("pressed", pressed)
	made.add_theme_stylebox_override("focus", focus)
	made.add_theme_color_override("font_color", TEXT)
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
	off.border_color = Color(PANEL_BORDER, 0.3)
	made.add_theme_stylebox_override("disabled", off)
	made.add_theme_color_override("font_disabled_color", Color(TEXT_MUTED, 0.6))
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
