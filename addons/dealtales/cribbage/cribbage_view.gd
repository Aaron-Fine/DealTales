# SPDX-License-Identifier: MPL-2.0
class_name CribbageView
extends DuelView
## What one side sees of a Cribbage deal.


## One card laid in the play.
class Laid:
	extends RefCounted
	var side: Duel.Seat
	var card: PlayingCard

	func _init(who: Duel.Seat, what: PlayingCard) -> void:
		side = who
		card = what


## Null until the cut.
var starter: PlayingCard
## Every card laid in this deal, in order.
var laid: Array[Laid] = []
## Where in [member laid] the count last started again.
var count_from: int = 0
var count: int = 0
## The two cards this side laid away.
var away: Array[PlayingCard] = []
var crib_count: int = 0
## The crib, once it is turned up to be counted.
var crib: Array[PlayingCard] = []
var target: int = 121


## The cards laid since the count last started again.
func open_cards() -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	for each: Laid in laid.slice(count_from):
		cards.append(each.card)
	return cards


## What a side has laid in this deal.
func laid_by(who: Duel.Seat) -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	for each: Laid in laid:
		if each.side == who:
			cards.append(each.card)
	return cards


func fingerprint() -> String:
	var plays: PackedStringArray = PackedStringArray()
	for each: Laid in laid:
		plays.append("%d%s" % [each.side, each.card.id])
	return (
		"%s starter=%s laid=[%s]@%d count=%d away=[%s] crib=%d[%s] target=%d"
		% [
			_base_print(),
			starter.id if starter != null else &"-",
			" ".join(plays),
			count_from,
			count,
			ids(away),
			crib_count,
			ids(crib),
			target
		]
	)
