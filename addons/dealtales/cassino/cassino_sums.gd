# SPDX-License-Identifier: MPL-2.0
class_name CassinoSums
extends RefCounted
## Which cards add up to what. Picture cards have no number and never
## take part in a sum.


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
## first.
static func unions(groups: Array[Array]) -> Array[Array]:
	var found: Array[Array] = [[]]
	var seen: Dictionary[String, bool] = {}
	_join(groups, 0, [], found, seen)
	return found


static func _join(
	groups: Array[Array],
	from: int,
	taken: Array,
	found: Array[Array],
	seen: Dictionary[String, bool]
) -> void:
	for index: int in range(from, groups.size()):
		var free: bool = true
		for card: PlayingCard in groups[index]:
			free = free and not taken.has(card)
		if not free:
			continue
		var more: Array[PlayingCard] = []
		more.assign(taken + groups[index])
		more.sort_custom(PlayingCard.hand_order)
		var key: String = DuelView.ids(more)
		if not seen.has(key):
			seen[key] = true
			found.append(more)
		_join(groups, index + 1, more, found, seen)
