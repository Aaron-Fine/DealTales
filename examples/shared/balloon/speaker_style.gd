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

## What a host calls a character, by the name used here.
static var _renamed: Dictionary[String, String] = {}


## Gives a renamed character the face, the mark and the colour of
## [param usual].
static func rename(shown: String, usual: String) -> void:
	_renamed[shown] = usual


static func usual_name(shown: String) -> String:
	return _renamed.get(shown, shown)


## The mark of a speaker, or none for a speaker with no mark of its own,
## such as a host story's narrator.
static func shape(speaker: String) -> Shape:
	return SHAPES.get(usual_name(speaker), Shape.NONE)


static func color(speaker: String) -> Color:
	return COLORS.get(usual_name(speaker), ExampleStyle.ACCENT)
