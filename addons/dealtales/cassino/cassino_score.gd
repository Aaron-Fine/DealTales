# SPDX-License-Identifier: MPL-2.0
class_name CassinoScore
extends RefCounted

var cards: Array[int] = [0, 0]
var spades: Array[int] = [0, 0]
var base: Array[int] = [0, 0]
var points: Array[int] = [0, 0]


func _init(state: CassinoState) -> void:
	for seat: int in 2:
		cards[seat] = state.taken[seat].size()
		for card: PlayingCard in state.taken[seat].cards():
			if card.suit == PlayingCard.Suit.SPADES:
				spades[seat] += 1
			if card.rank == PlayingCard.Rank.ACE or card.id == &"2S":
				base[seat] += 1
			if card.id == &"TD":
				base[seat] += 2
	for seat: int in 2:
		if cards[seat] > cards[1 - seat]:
			base[seat] += 3
		if spades[seat] > spades[1 - seat]:
			base[seat] += 1
		points[seat] = base[seat] + (state.sweeps[seat] if state.rules.sweeps else 0)
