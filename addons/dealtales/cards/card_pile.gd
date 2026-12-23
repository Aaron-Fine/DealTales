# SPDX-License-Identifier: MPL-2.0
class_name CardList
extends RefCounted
## An ordered, typed list of cards owned by one state object.

var _cards: Array[PlayingCard] = []


func _init(initial_cards: Array[PlayingCard] = []) -> void:
	_cards = initial_cards.duplicate()


func cards() -> Array[PlayingCard]:
	return _cards.duplicate()


func size() -> int:
	return _cards.size()


func has(card: PlayingCard) -> bool:
	return _cards.has(card)


func add(card: PlayingCard) -> void:
	_cards.append(card)


func remove(card: PlayingCard) -> void:
	_cards.erase(card)


func copy() -> CardList:
	return CardList.new(_cards)


func ids() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for card: PlayingCard in _cards:
		parts.append(String(card.id))
	return " ".join(parts)
