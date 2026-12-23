# SPDX-License-Identifier: MPL-2.0
class_name CassinoGroups
extends RefCounted
## A bit names a loose card by position. Even the whole deck fits in one int.

const MAX_SINGLES: int = 24
const MAX_STARTS: int = 4

var _eligible: Array[int] = []
var _indices: Dictionary[int,int] = {}
var _cache: Dictionary[int, Array] = {}
var _cards: Array[PlayingCard]
var _values: Array[int] = []


func _init(loose: Array[PlayingCard]) -> void:
	_cards = loose
	for i: int in loose.size():
		_indices[1 << i] = i
	for card: PlayingCard in loose:
		_values.append(CassinoRules.value(card))


func cards(mask: int) -> Array[PlayingCard]:
	var selected: Array[PlayingCard] = []
	while mask:
		var bit: int = mask & -mask
		selected.append(_cards[_indices[bit]])
		mask ^= bit
	return selected


func _groups(target: int) -> Array[int]:
	if _eligible.is_empty():
		_eligible.resize(11)
		for i: int in _values.size():
			for n: int in range(_values[i], 11):
				_eligible[n] |= 1 << i
	if not _cache.has(target):
		var found: Array[int] = []
		_collect(target, -1, 0, found, MAX_SINGLES)
		_cache[target] = found
	return _cache[target]


func selections(target: int, first: int = 0) -> Array[int]:
	var whole: Array[int] = _groups(target)
	var starts: Array[int] = whole if first == 0 else _groups(first)
	var masks: Array[int] = starts.duplicate()
	if first == 0:
		masks.push_front(0)
	for i: int in mini(MAX_STARTS, starts.size()):
		var combined: int = _extend(target, starts[i], whole)
		if not masks.has(combined):
			masks.append(combined)
	return masks


func _extend(target: int, combined: int, whole: Array[int]) -> int:
	for group: int in whole:
		if not combined & group:
			combined |= group
	if whole.size() == MAX_SINGLES:
		var next: Array[int] = []
		while true:
			_collect(target, ~combined, 0, next, 1)
			if next.is_empty():
				break
			combined |= next[0]
			next.clear()
	return combined


func _collect(left: int, available: int, mask: int, found: Array[int], limit: int) -> void:
	if left == 0:
		found.append(mask)
		return
	available &= _eligible[left]
	while available and found.size() < limit:
		var bit: int = available & -available
		var index: int = _indices[bit]
		available ^= bit
		_collect(left - _values[index], available, mask | bit, found, limit)


## Largest first. Equal ranks are interchangeable, so each rank count
## has just one remaining mask. Complete one group before starting another.
func split(target: int, parts: Array[CardList]) -> bool:
	var total: int = 0
	for number: int in _values:
		total += number
	_cards = _cards.duplicate()
	_cards.sort_custom(_descending)
	_values.sort()
	_values.reverse()
	return total % target == 0 and _partition((1 << _cards.size()) - 1, target, {}, parts)


static func _descending(a: PlayingCard, b: PlayingCard) -> bool:
	return CassinoRules.value(a) > CassinoRules.value(b)


func _partition(
	rest: int, target: int, failed: Dictionary[int,bool], parts: Array[CardList]
) -> bool:
	if rest == 0:
		return true
	if failed.has(rest):
		return false
	if _fill(rest, target, target, 0, failed, parts):
		return true
	failed[rest] = true
	return false


func _fill(
	rest: int,
	target: int,
	left: int,
	start: int,
	failed: Dictionary[int,bool],
	parts: Array[CardList]
) -> bool:
	var previous: int = -1
	for i: int in range(start, _values.size()):
		var bit: int = 1 << i
		var n: int = _values[i]
		if not rest & bit or n == previous:
			continue
		previous = n
		if n == left and _partition(rest ^ bit, target, failed, parts):
			parts.append(CardList.new([_cards[i]]))
			return true
		if n < left and _fill(rest ^ bit, target, left - n, i + 1, failed, parts):
			parts[-1].add(_cards[i])
			return true
		if start == 0:
			break
	return false


## Show a concrete remainder after setting aside complete groups.
func remainder(target: int) -> Array[PlayingCard]:
	# A single surplus rank is determined by the total. Prefer this proof
	# when a greedy group could strand several otherwise compatible cards.
	var total: int = 0
	for n: int in _values:
		total += n
	var surplus: int = total % target
	var index: int = _values.find(surplus)
	if index >= 0:
		var others: Array[PlayingCard] = _cards.duplicate()
		others.remove_at(index)
		if CassinoGroups.new(others).split(target, []):
			return [_cards[index]]
	var rest: int = (1 << _cards.size()) - 1
	return cards(rest ^ _extend(target, 0, _groups(target)))
