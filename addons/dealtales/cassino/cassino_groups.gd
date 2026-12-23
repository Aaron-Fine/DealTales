# SPDX-License-Identifier: MPL-2.0
class_name CassinoGroups
extends RefCounted
## A bit names a loose card by position. Even the whole deck fits in one int.

var _cards: Array[PlayingCard]
var _values: Array[int] = []


func _init(loose: Array[PlayingCard]) -> void:
	_cards = loose
	for card: PlayingCard in loose:
		_values.append(CassinoRules.value(card))


func cards(mask: int) -> Array[PlayingCard]:
	var selected: Array[PlayingCard] = []
	for index: int in _cards.size():
		if mask & (1 << index):
			selected.append(_cards[index])
	return selected


## Start by completing the group containing the hand card, then add any
## number of disjoint whole groups. Different partitions give one play.
func selections(target: int, first: int = 0) -> Array[int]:
	var whole: Array[int] = []
	_collect(target, 0, 0, whole)
	var masks: Array[int] = []
	_collect(first, 0, 0, masks)
	var seen: Dictionary[int, bool] = {}
	for group: int in whole:
		for index: int in masks.size():
			var prior: int = masks[index]
			var combined: int = prior | group
			if (prior & group) == 0 and not seen.has(combined):
				seen[combined] = true
				masks.append(combined)
	return masks


func _collect(left: int, start: int, mask: int, found: Array[int]) -> void:
	if left == 0:
		found.append(mask)
		return
	for index: int in range(start, _values.size()):
		if _values[index] <= left:
			_collect(left - _values[index], index + 1, mask | (1 << index), found)


## For a submitted selection find just one witness. Anchor each next
## group on the first remaining card and memoize impossible remainders.
func split(target: int, parts: Array[CardList]) -> bool:
	var total: int = 0
	for number: int in _values:
		if number > target:
			return false
		total += number
	if total % target != 0:
		return false
	var whole: Array[int] = []
	_collect(target, 0, 0, whole)
	var failed: Dictionary[int, bool] = {}
	return _partition((1 << _cards.size()) - 1, whole, failed, parts)


func _partition(
	rest: int, whole: Array[int], failed: Dictionary[int, bool], parts: Array[CardList]
) -> bool:
	if rest == 0:
		return true
	if failed.has(rest):
		return false
	var anchor: int = rest & -rest
	for group: int in whole:
		if (group & anchor) != 0 and (group & rest) == group:
			if _partition(rest ^ group, whole, failed, parts):
				parts.append(CardList.new(cards(group)))
				return true
	failed[rest] = true
	return false
