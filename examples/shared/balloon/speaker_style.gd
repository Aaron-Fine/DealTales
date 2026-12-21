# SPDX-License-Identifier: MPL-2.0
class_name SpeakerStyle
extends RefCounted
## How each speaker is marked on a balloon's name plate: a shape and a
## colour, the same wherever that speaker talks. The shape tells the
## speakers apart without the colour, and the name is always written out.

enum Shape { NONE = 0, SQUARE = 1, CIRCLE = 2, DIAMOND = 3, TRIANGLE = 4 }

const SHAPES: Dictionary[String, Shape] = {
	"Table": Shape.SQUARE,
	"William": Shape.CIRCLE,
	"Emily": Shape.DIAMOND,
	"James": Shape.TRIANGLE,
}
## Each reads at 4.5 to 1 or better on the panel colour.
const COLORS: Dictionary[String, Color] = {
	"Table": Color("e8e2cf"),
	"William": Color("f6b26b"),
	"Emily": Color("7fd6e8"),
	"James": Color("c5e06a"),
}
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
	return SHAPES.get(speaker, Shape.NONE)


static func color(speaker: String) -> Color:
	return COLORS.get(speaker, ExampleStyle.ACCENT)
