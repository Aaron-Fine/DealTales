# SPDX-License-Identifier: MPL-2.0
class_name CassinoSums
extends RefCounted
## Which cards add up to what. Picture cards have no number and never
## take part in a sum.
## The most sets of groups looked at for one card. See [method unions].
const MOST_UNIONS: int = 400


static func has_number(card: PlayingCard) -> bool:
	return DuelGame.order(card) <= 10


static func total(cards: Array[PlayingCard]) -> int:
	var sum: int = 0
	for card: PlayingCard in cards:
		sum += DuelGame.order(card)
	return sum


## Splits all the cards into groups of [param value]. Empty when it cannot
## be done, or when there are no cards.
static func split(cards: Array[PlayingCard], value: int) -> Array[Array]:
	var none: Array[Array] = []
	if cards.is_empty() or value <= 0 or total(cards) % value != 0:
		return none
	for card: PlayingCard in cards:
		if not has_number(card):
			return none
	var made: Array[Array] = []
	return made if _split_into(cards, value, made) else none


static func _split_into(rest: Array[PlayingCard], value: int, made: Array[Array]) -> bool:
	if rest.is_empty():
		return true
	# The first card is in some group. Try every group that holds it.
	var others: Array[PlayingCard] = rest.slice(1)
	for mask: int in range(1 << others.size()):
		var group: Array[PlayingCard] = [rest[0]]
		var left: Array[PlayingCard] = []
		for index: int in range(others.size()):
			if mask & (1 << index):
				group.append(others[index])
			else:
				left.append(others[index])
		if total(group) != value:
			continue
		made.append(group)
		if _split_into(left, value, made):
			return true
		made.pop_back()
	return false


## Every group of the cards that adds up to [param value].
static func groups_of(cards: Array[PlayingCard], value: int) -> Array[Array]:
	var numbered: Array[PlayingCard] = []
	for card: PlayingCard in cards:
		if has_number(card) and DuelGame.order(card) <= value:
			numbered.append(card)
	var found: Array[Array] = []
	var chosen: Array[PlayingCard] = []
	_grow(numbered, 0, value, chosen, found)
	return found


static func _grow(
	cards: Array[PlayingCard], from: int, left: int, chosen: Array[PlayingCard], found: Array[Array]
) -> void:
	for index: int in range(from, cards.size()):
		var order: int = DuelGame.order(cards[index])
		if order > left:
			continue
		chosen.append(cards[index])
		if order == left:
			found.append(chosen.duplicate())
		else:
			_grow(cards, index + 1, left - order, chosen, found)
		chosen.pop_back()


## Every set of cards made of groups that share no card, the empty set
## first. Each set is made once however many ways it splits into groups, or
## a table full of small cards would keep a player waiting for seconds.
##
## A crowded table allows tens of thousands of them. No more than [param most]
## are made then, and one that takes as much as it can is always among them.
static func unions(groups: Array[Array], most: int = MOST_UNIONS) -> Array[Array]:
	var bits: Dictionary[PlayingCard, int] = {}
	var cards: Array[PlayingCard] = []
	var masks: Array[int] = []
	var made: Dictionary[int, bool] = {0: true}
	for group: Array in groups:
		var mask: int = 0
		for card: PlayingCard in group:
			if not bits.has(card):
				bits[card] = 1 << cards.size()
				cards.append(card)
			mask |= bits[card]
		masks.append(mask)
		if made.size() >= most:
			continue
		for earlier: int in made.keys():
			if earlier & mask == 0:
				made[earlier | mask] = true
			if made.size() >= most:
				break
	if made.size() >= most:
		var greedy: int = 0
		for mask: int in masks:
			if greedy & mask == 0:
				greedy |= mask
		made[greedy] = true
	var found: Array[Array] = []
	for mask: int in made:
		var together: Array[PlayingCard] = []
		for index: int in range(cards.size()):
			if mask & (1 << index):
				together.append(cards[index])
		together.sort_custom(PlayingCard.hand_order)
		found.append(together)
	return found
