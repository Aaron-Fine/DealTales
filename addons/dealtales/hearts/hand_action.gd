# SPDX-License-Identifier: MPL-2.0
class_name HandAction
extends RefCounted
## One accepted action of a hand, in the order it was accepted. Read-only.
##
## The deal and its actions together replay a hand.

enum Kind { PASS = 1, PLAY = 2 }

var kind: Kind = Kind.PLAY:
	get:
		return _kind

var seat: Hearts.Seat:
	get:
		return _seat

## Three cards for a pass, one for a play.
var cards: Array[PlayingCard]:
	get:
		return _cards.duplicate()

var _kind: Kind = Kind.PLAY
var _seat: Hearts.Seat
var _cards: Array[PlayingCard] = []


func _init(action_kind: Kind, action_seat: Hearts.Seat, action_cards: Array[PlayingCard]) -> void:
	_kind = action_kind
	_seat = action_seat
	_cards = action_cards.duplicate()


func _to_string() -> String:
	var ids: PackedStringArray = PackedStringArray()
	for card: PlayingCard in _cards:
		ids.append(String(card.id))
	var verb: String = "pass" if _kind == Kind.PASS else "play"
	return "%s %s %s" % [verb, Hearts.seat_key(_seat), ",".join(ids)]
