# SPDX-License-Identifier: MPL-2.0
class_name GinLayOff
extends RefCounted
## The cheapest way out for the side that did not knock: which of its
## cards go onto the knocker's melds and how the rest is arranged. Every
## set of cards that can be laid off together is tried, since a card may
## be worth more in a meld of its own.

## The knocker's melds with the laid-off cards added.
var melds: Array[Array] = []
var laid_off: Array[PlayingCard] = []
## What the other side still holds, arranged.
var hand: GinHand


static func best(cards: Array[PlayingCard], knocker_melds: Array[Array]) -> GinLayOff:
	var takers: Array[PlayingCard] = _attach(cards, knocker_melds).laid_off
	var found: GinLayOff = null
	for mask: int in range(1 << takers.size()):
		var offered: Array[PlayingCard] = []
		for index: int in range(takers.size()):
			if mask & (1 << index):
				offered.append(takers[index])
		var made: GinLayOff = _attach(offered, knocker_melds)
		if made.laid_off.size() != offered.size():
			continue
		var kept: Array[PlayingCard] = []
		for card: PlayingCard in cards:
			if not offered.has(card):
				kept.append(card)
		made.hand = GinHand.best(kept)
		if found == null or made.hand.deadwood < found.hand.deadwood:
			found = made
	return found


## Lays off every one of [param cards] that fits, one after another, so a
## card may follow another onto a run.
static func _attach(cards: Array[PlayingCard], knocker_melds: Array[Array]) -> GinLayOff:
	var made: GinLayOff = GinLayOff.new()
	for meld: Array in knocker_melds:
		made.melds.append(meld.duplicate())
	# Runs first, for as long as anything follows: a card put on a run may
	# let the next one on, and a card put on a set never does.
	while made._place(cards, true) or made._place(cards, false):
		pass
	return made


## Puts one more card on a run, or on a set. False when none fits.
func _place(cards: Array[PlayingCard], on_run: bool) -> bool:
	for card: PlayingCard in cards:
		if laid_off.has(card):
			continue
		for meld: Array in melds:
			if GinHand.is_run(meld) == on_run and _fits(card, meld):
				meld.append(card)
				meld.sort_custom(DuelGame.ace_low)
				laid_off.append(card)
				return true
	return false


static func _fits(card: PlayingCard, meld: Array) -> bool:
	var first: PlayingCard = meld[0]
	var last: PlayingCard = meld[-1]
	if not GinHand.is_run(meld):
		return card.rank == first.rank and meld.size() < 4
	if card.suit != first.suit:
		return false
	var order: int = DuelGame.order(card)
	return order == DuelGame.order(first) - 1 or order == DuelGame.order(last) + 1
