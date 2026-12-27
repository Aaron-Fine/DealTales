# SPDX-License-Identifier: MPL-2.0
@abstract class_name DuelView
extends RefCounted
## What one side may know about the table, and nothing else. A bot decides
## from its own view, the coach from the learner's, and the scene draws
## the learner's. There is no field for a card the side has not seen.
##
## [member shown] is filled only for an audience at a table played with
## the hands face up. A bot's view and the coach's never fill it.

var side: Duel.Seat = Duel.Seat.LEARNER
var phase: StringName = &""
var to_act: Duel.Seat = Duel.Seat.LEARNER
var dealer: Duel.Seat = Duel.Seat.LEARNER
## Counted from 1.
var deal_number: int = 1
## The side's own cards, in the order they are held.
var hand: Array[PlayingCard] = []
var other_count: int = 0
var shown: Array[PlayingCard] = []
var scores: Array[int] = [0, 0]

## Everything the view holds as text. Two positions the side cannot tell
## apart have the same fingerprint.
@abstract func fingerprint() -> String


static func ids(cards: Array[PlayingCard]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for card: PlayingCard in cards:
		parts.append(String(card.id))
	return " ".join(parts)


func _base_print() -> String:
	return (
		"side=%d phase=%s act=%d dealer=%d deal=%d hand=[%s] other=%d shown=[%s] scores=%s"
		% [
			side,
			phase,
			to_act,
			dealer,
			deal_number,
			ids(hand),
			other_count,
			ids(shown),
			str(scores)
		]
	)
