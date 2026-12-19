# SPDX-License-Identifier: MPL-2.0
@tool
class_name LessonCardData
extends CardResource
## The Simple Cards resource for one face-up [PlayingCard].
##
## It only names the card. Legality, turn order and score stay in the
## session.

const FACE_LAYOUT: StringName = &"dealtales_face"

var playing_card: PlayingCard


func _init() -> void:
	front_layout_name = FACE_LAYOUT
	back_layout_name = FACE_LAYOUT


func show_card(card: PlayingCard) -> LessonCardData:
	playing_card = card
	definition_id = card.id
	return self
