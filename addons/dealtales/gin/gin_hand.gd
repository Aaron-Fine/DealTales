# SPDX-License-Identifier: MPL-2.0
class_name GinHand
extends RefCounted
## One hand sorted into melds and loose cards so that the loose ones cost
## as little as they can. No card is counted in two melds: every way to
## share the cards out is tried and the cheapest kept.
##
## A meld is three or four of a rank or a run of three or more in one
## suit, the ace low. Loose cards are deadwood and cost their pips.

var melds: Array[Array] = []
var loose: Array[PlayingCard] = []
var deadwood: int = 0


## The cheapest arrangement. The same cards always give the same one.
static func best(cards: Array[PlayingCard]) -> GinHand:
	var held: Array[PlayingCard] = cards.duplicate()
	held.sort_custom(PlayingCard.hand_order)
	var masks: PackedInt32Array = _meld_masks(held)
	var chosen: PackedInt32Array = PackedInt32Array()
	var search: Search = Search.new()
	search.masks = masks
	for card: PlayingCard in held:
		search.pips.append(DuelGame.pips(card))
	search.run(0, 0, 0, chosen)
	var hand: GinHand = GinHand.new()
	var used: int = 0
	for mask: int in search.best:
		used |= mask
		hand.melds.append(_picked(held, mask))
	for index: int in range(held.size()):
		if not used & (1 << index):
			hand.loose.append(held[index])
			hand.deadwood += search.pips[index]
	hand.loose = DuelGame.by_rank(hand.loose)
	return hand


## The meld a card is in, or an empty list.
func meld_of(card: PlayingCard) -> Array[PlayingCard]:
	var found: Array[PlayingCard] = []
	for meld: Array in melds:
		if meld.has(card):
			found.assign(meld)
	return found


## Every card, melds first, in the order a sorted hand is held.
func in_order() -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	for meld: Array in melds:
		cards.append_array(meld)
	cards.append_array(loose)
	return cards


static func is_run(meld: Array) -> bool:
	var first: PlayingCard = meld[0]
	var second: PlayingCard = meld[1]
	return first.rank != second.rank


static func _picked(held: Array[PlayingCard], mask: int) -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	for index: int in range(held.size()):
		if mask & (1 << index):
			cards.append(held[index])
	return DuelGame.by_rank(cards)


static func _meld_masks(held: Array[PlayingCard]) -> PackedInt32Array:
	var masks: PackedInt32Array = PackedInt32Array()
	var by_rank: Dictionary[int, PackedInt32Array] = {}
	var at: Dictionary[int, int] = {}
	for index: int in range(held.size()):
		var order: int = DuelGame.order(held[index])
		var same: PackedInt32Array = by_rank.get(order, PackedInt32Array())
		same.append(index)
		by_rank[order] = same
		at[held[index].suit * 16 + order] = index
	for order: int in by_rank:
		var same: PackedInt32Array = by_rank[order]
		if same.size() < 3:
			continue
		var whole: int = 0
		for index: int in same:
			whole |= 1 << index
		masks.append(whole)
		if same.size() == 4:
			for index: int in same:
				masks.append(whole & ~(1 << index))
	for place: int in at:
		var mask: int = 0
		var length: int = 0
		var next: int = place
		while at.has(next):
			mask |= 1 << at[next]
			length += 1
			next += 1
			if length >= 3:
				masks.append(mask)
	return masks


class Search:
	extends RefCounted
	var masks: PackedInt32Array
	var pips: PackedInt32Array = PackedInt32Array()
	var best: PackedInt32Array = PackedInt32Array()
	var saved: int = 0

	func run(from: int, used: int, worth: int, chosen: PackedInt32Array) -> void:
		if worth > saved:
			saved = worth
			best = chosen.duplicate()
		for index: int in range(from, masks.size()):
			var mask: int = masks[index]
			if used & mask:
				continue
			var more: PackedInt32Array = chosen.duplicate()
			more.append(mask)
			run(index + 1, used | mask, worth + _pips_of(mask), more)

	func _pips_of(mask: int) -> int:
		var sum: int = 0
		for index: int in range(pips.size()):
			if mask & (1 << index):
				sum += pips[index]
		return sum
