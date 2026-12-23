# SPDX-License-Identifier: MPL-2.0
class_name Portrait
extends Control
## A character's face in a round gold frame, for a name plate, a balloon
## and the end of a match.

const RIM: Color = Color("e7c983")
const BEHIND: Color = Color("3a2c33")

var who: String = "":
	set(value):
		who = value
		visible = CharacterArt.has_face(value)
		queue_redraw()

var mood: CharacterArt.Mood = CharacterArt.Mood.CALM:
	set(value):
		mood = value
		queue_redraw()

var _radius: float


func _init(speaker: String, radius: float) -> void:
	_radius = radius
	who = speaker
	name = "Portrait"
	custom_minimum_size = Vector2.ONE * (radius * 2.0 + 4.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * _radius / 32.0)
	draw_circle(Vector2.ZERO, 32.0, RIM, true, -1.0, true)
	draw_circle(Vector2.ZERO, 29.5, BEHIND, true, -1.0, true)
	CharacterArt.draw(self, SpeakerStyle.usual_name(who), mood, Vector2.ZERO, true)
