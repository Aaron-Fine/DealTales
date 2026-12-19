# SPDX-License-Identifier: MPL-2.0
class_name TableSeatView
extends RefCounted
## What the audience may see of one seat's hand. Read-only.

var seat: Hearts.Seat:
	get:
		return _seat

## False for a concealed hand. Then [member cards] is empty and only
## [member card_count] card backs may be drawn.
var face_up: bool:
	get:
		return _face_up

var cards: Array[PlayingCard]:
	get:
		return _cards.duplicate()

var card_count: int:
	get:
		return _card_count

var _seat: Hearts.Seat
var _face_up: bool
var _cards: Array[PlayingCard] = []
var _card_count: int


func _init(view_seat: Hearts.Seat, view_face_up: bool, held: Array[PlayingCard]) -> void:
	_seat = view_seat
	_face_up = view_face_up
	_card_count = held.size()
	if view_face_up:
		_cards = held.duplicate()
