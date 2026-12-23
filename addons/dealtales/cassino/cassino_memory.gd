# SPDX-License-Identifier: MPL-2.0
class_name CassinoMemory
extends RefCounted

const Observation = preload("cassino_observation.gd")

var _counts: Array[int] = []


func _init(seen: Observation) -> void:
	_counts.resize(14)
	_counts.fill(4)
	_note(seen.hand)
	_note(seen.loose)
	for pile: CassinoBuild in seen.builds:
		_note(pile.cards())
	for won: CardList in seen.taken:
		_note(won.cards())


func _note(cards: Array[PlayingCard]) -> void:
	for card: PlayingCard in cards:
		_counts[CassinoRules.value(card)] -= 1


func unseen(number: int) -> int:
	return _counts[number]
