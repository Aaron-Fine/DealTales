# SPDX-License-Identifier: MPL-2.0
class_name TrickPlay
extends RefCounted
## One accepted play. Read-only.

var seat: Hearts.Seat:
	get:
		return _seat

var card: PlayingCard:
	get:
		return _card

var _seat: Hearts.Seat
var _card: PlayingCard


func _init(play_seat: Hearts.Seat, play_card: PlayingCard) -> void:
	_seat = play_seat
	_card = play_card


func _to_string() -> String:
	return "%s:%s" % [Hearts.seat_key(_seat), _card.id]
