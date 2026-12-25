# SPDX-License-Identifier: MPL-2.0
class_name GinEnding
extends DuelEvent
## How a deal of Gin Rummy ended: both hands face up, what was laid off
## and what it scored.

var knocker: Duel.Seat = Duel.Seat.LEARNER
var is_gin: bool = false
var is_undercut: bool = false
## The knocker's melds, with any cards the other side laid off on them.
var knocker_melds: Array[Array] = []
var knocker_hand: GinHand
var other_hand: GinHand
var laid_off: Array[PlayingCard] = []
var bonus: int = 0


## The same ending with no view. A view holds one of these, and an ending
## that held that view in turn would never be freed.
func plain() -> GinEnding:
	var same: GinEnding = GinEnding.new()
	same.kind = kind
	same.side = side
	same.cards = cards
	same.points = points
	same.text = text
	same.knocker = knocker
	same.is_gin = is_gin
	same.is_undercut = is_undercut
	same.knocker_melds = knocker_melds
	same.knocker_hand = knocker_hand
	same.other_hand = other_hand
	same.laid_off = laid_off
	same.bonus = bonus
	return same


func deadwood_of(who: Duel.Seat) -> int:
	return knocker_hand.deadwood if who == knocker else other_hand.deadwood


func melds_of(who: Duel.Seat) -> Array[Array]:
	return knocker_melds if who == knocker else other_hand.melds


func loose_of(who: Duel.Seat) -> Array[PlayingCard]:
	return knocker_hand.loose if who == knocker else other_hand.loose
