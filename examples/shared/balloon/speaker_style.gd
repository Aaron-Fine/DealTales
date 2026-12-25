# SPDX-License-Identifier: MPL-2.0
class_name SpeakerStyle
extends RefCounted
## How each speaker is marked on a balloon's name plate: a shape and a
## colour, the same wherever that speaker talks. The shape tells the
## speakers apart without the colour, and the name is always written out.

enum Shape { NONE = 0, SQUARE = 1, CIRCLE = 2, DIAMOND = 3, TRIANGLE = 4 }

## The table speaks too, in a colour of its own.
const TABLE: String = "Table"
const TABLE_COLOR: Color = Color("e8e2cf")
const SHAPE_NAMES: Dictionary[Shape, String] = {
	Shape.NONE: "",
	Shape.SQUARE: "square",
	Shape.CIRCLE: "circle",
	Shape.DIAMOND: "diamond",
	Shape.TRIANGLE: "triangle",
}


## The mark of a speaker, or none for a speaker with no mark of its own,
## such as a host story's narrator.
static func shape(speaker: String) -> Shape:
	if speaker == TABLE:
		return Shape.SQUARE
	var look: CharacterSkin = TableSkin.character(speaker)
	return look.mark if look != null else Shape.NONE


static func color(speaker: String) -> Color:
	if speaker == TABLE:
		return TABLE_COLOR
	var look: CharacterSkin = TableSkin.character(speaker)
	return look.color if look != null else TableSkin.worn().accent
