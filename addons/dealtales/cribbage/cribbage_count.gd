# SPDX-License-Identifier: MPL-2.0
class_name CribbageCount
extends RefCounted
## What four cards and the starter are worth, one combination at a time,
## in the order they are counted aloud: fifteens, runs, pairs, a flush and
## the jack of the starter's suit.


class Item:
	extends RefCounted
	var key: StringName
	var points: int
	var cards: Array[PlayingCard] = []


var items: Array[Item] = []
var total: int = 0


## Counts a hand. In a crib a flush needs the starter as well.
static func of(cards: Array[PlayingCard], starter: PlayingCard, is_crib: bool) -> CribbageCount:
	var count: CribbageCount = CribbageCount.new()
	var all: Array[PlayingCard] = DuelGame.by_rank(cards)
	if starter != null:
		all.append(starter)
		all = DuelGame.by_rank(all)
	count._add_fifteens(all)
	count._add_runs(all)
	count._add_pairs(all)
	count._add_flush(cards, starter, is_crib)
	for card: PlayingCard in cards:
		if starter != null and card.rank == PlayingCard.Rank.JACK and card.suit == starter.suit:
			count._add(&"nobs", 1, [card, starter])
	return count


## The same number as [method of] without the list, for a strategy that
## asks hundreds of times.
static func points_of(cards: Array[PlayingCard], starter: PlayingCard, is_crib: bool) -> int:
	var orders: PackedInt32Array = PackedInt32Array()
	for card: PlayingCard in cards:
		orders.append(DuelGame.order(card))
	if starter != null:
		orders.append(DuelGame.order(starter))
	var found: int = rank_points(orders)
	if _is_flush(cards):
		if starter != null and starter.suit == cards[0].suit:
			found += cards.size() + 1
		elif not is_crib:
			found += cards.size()
	if starter != null:
		for card: PlayingCard in cards:
			if card.rank == PlayingCard.Rank.JACK and card.suit == starter.suit:
				found += 1
	return found


## Fifteens, pairs and runs, which depend on the ranks alone.
static func rank_points(orders: PackedInt32Array) -> int:
	var found: int = 0
	var sums: PackedInt32Array = PackedInt32Array([0])
	var held: PackedInt32Array = PackedInt32Array()
	held.resize(15)
	for value: int in orders:
		var pip: int = mini(value, 10)
		for index: int in range(sums.size()):
			var sum: int = sums[index] + pip
			if sum == 15:
				found += 2
			elif sum < 15:
				sums.append(sum)
		found += 2 * held[value]
		held[value] += 1
	var length: int = 0
	var ways: int = 1
	for value: int in range(1, 15):
		if held[value] > 0:
			length += 1
			ways *= held[value]
			continue
		if length >= 3:
			found += length * ways
		length = 0
		ways = 1
	return found


## How the count is said: "Fifteen 2, fifteen 4, and a pair is 6."
func spoken() -> String:
	if items.is_empty():
		return "Nothing at all."
	var said: PackedStringArray = PackedStringArray()
	var running: int = 0
	for index: int in range(items.size()):
		running += items[index].points
		var last: bool = index == items.size() - 1 and index > 0
		var words: String = name_of(items[index])
		if index > 0 and items[index].key == &"pair" and items[index - 1].key == &"pair":
			words = "another pair makes"
		said.append("%s%s %d" % ["and " if last else "", words, running])
	return DuelText.capital(", ".join(said)) + "."


static func name_of(item: Item) -> String:
	match item.key:
		&"fifteen":
			return "fifteen"
		&"run":
			return "a run of %s makes" % DuelText.number(item.cards.size())
		&"pair":
			return "a pair makes"
		&"flush":
			return "a flush makes"
	return "one for his nob, the jack of the starter’s suit, makes"


## One group on its own: "A run of three, 3 points".
static func line_of(item: Item) -> String:
	var words: String = name_of(item).trim_suffix(" makes")
	return "%s, %s" % [DuelText.capital(words), DuelText.count_of(item.points, "point")]


func _add(key: StringName, points: int, cards: Array[PlayingCard]) -> void:
	var item: Item = Item.new()
	item.key = key
	item.points = points
	item.cards = cards
	items.append(item)
	total += points


func _add_fifteens(all: Array[PlayingCard]) -> void:
	for mask: int in range(1, 1 << all.size()):
		var sum: int = 0
		var chosen: Array[PlayingCard] = []
		for index: int in range(all.size()):
			if mask & (1 << index):
				sum += DuelGame.pips(all[index])
				chosen.append(all[index])
		if sum == 15:
			_add(&"fifteen", 2, chosen)


func _add_pairs(all: Array[PlayingCard]) -> void:
	for first: int in range(all.size()):
		for second: int in range(first + 1, all.size()):
			if all[first].rank == all[second].rank:
				_add(&"pair", 2, [all[first], all[second]])


func _add_runs(all: Array[PlayingCard]) -> void:
	var by_order: Dictionary[int, Array] = {}
	for card: PlayingCard in all:
		var held: Array = by_order.get_or_add(DuelGame.order(card), [])
		held.append(card)
	var start: int = 1
	while start <= 13:
		if not by_order.has(start):
			start += 1
			continue
		var end: int = start
		var runs: Array[Array] = [[]]
		while by_order.has(end):
			var longer: Array[Array] = []
			for run: Array in runs:
				for card: PlayingCard in by_order[end]:
					longer.append(run + [card])
			runs = longer
			end += 1
		if end - start >= 3:
			for run: Array in runs:
				var cards: Array[PlayingCard] = []
				cards.assign(run)
				_add(&"run", cards.size(), cards)
		start = end


func _add_flush(cards: Array[PlayingCard], starter: PlayingCard, is_crib: bool) -> void:
	if not _is_flush(cards):
		return
	var chosen: Array[PlayingCard] = DuelGame.by_rank(cards)
	if starter != null and starter.suit == cards[0].suit:
		chosen.append(starter)
	elif is_crib:
		return
	_add(&"flush", chosen.size(), chosen)


static func _is_flush(cards: Array[PlayingCard]) -> bool:
	if cards.size() < 4:
		return false
	for card: PlayingCard in cards:
		if card.suit != cards[0].suit:
			return false
	return true
