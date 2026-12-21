# SPDX-License-Identifier: MPL-2.0
class_name CardPicture
extends RefCounted
## A card face to look at: drawn like a card on the table, but not a card
## of any hand. It takes no input and no focus and never moves. A panel
## that shows a past trick or a rule's example is made of these. The card
## that takes a trick carries the word [constant WINS] on a gold strip.

const FULL_SIZE: Vector2 = Vector2(96.0, 134.0)
const WINS: String = "WINS"


## A still face of [param card], [param scale_by] times the size of a
## card in the learner's hand.
static func make(card: PlayingCard, scale_by: float = 1.0) -> LessonCardFace:
	var face: LessonCardFace = LessonCardFace.new()
	face.card_resource = LessonCardData.new().show_card(card)
	# Drawn at full size and scaled as a whole, so a small picture keeps
	# the proportions of a card in the hand.
	face.card_size = Vector2i(FULL_SIZE)
	face.custom_minimum_size = FULL_SIZE
	face.size = FULL_SIZE
	face.scale = Vector2.ONE * scale_by
	face.still = true
	face.calm = true
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.focus_mode = Control.FOCUS_NONE
	face.accessibility_name = HeartsRuleText.card_name(card)
	return face


## The card a face made here shows.
static func card_of(face: LessonCardFace) -> PlayingCard:
	var data: LessonCardData = face.card_resource as LessonCardData
	return data.playing_card if data != null else null
