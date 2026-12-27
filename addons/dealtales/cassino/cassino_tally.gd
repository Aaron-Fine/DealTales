# SPDX-License-Identifier: MPL-2.0
class_name CassinoTally
extends DuelEvent
## The score of a finished deal, line by line, for both sides.


class Line:
	extends RefCounted
	var label: String
	## What each side has of it, and the points it earned.
	var held: Array[int] = [0, 0]
	var points: Array[int] = [0, 0]


var lines: Array[Line] = []
var totals: Array[int] = [0, 0]


static func of(taken: Array[Array], sweeps: Array[int], counts_sweeps: bool) -> CassinoTally:
	var tally: CassinoTally = CassinoTally.new()
	tally.kind = &"tally"
	var sizes: Array[int] = [taken[0].size(), taken[1].size()]
	tally._most("Most cards", sizes, 3)
	tally._most("Most spades", _count(taken, _is_spade), 1)
	tally._each("Big Cassino, the ten of diamonds", _count(taken, _is_big), 2)
	tally._each("Little Cassino, the two of spades", _count(taken, _is_little), 1)
	tally._each("Aces", _count(taken, _is_ace), 1)
	if counts_sweeps:
		tally._each("Sweeps", sweeps.duplicate(), 1)
	return tally


static func _is_spade(card: PlayingCard) -> bool:
	return card.suit == PlayingCard.Suit.SPADES


static func _is_big(card: PlayingCard) -> bool:
	return card.id == &"TD"


static func _is_little(card: PlayingCard) -> bool:
	return card.id == &"2S"


static func _is_ace(card: PlayingCard) -> bool:
	return card.rank == PlayingCard.Rank.ACE


static func _count(taken: Array[Array], wanted: Callable) -> Array[int]:
	var held: Array[int] = [0, 0]
	for each: Duel.Seat in Duel.sides():
		held[each] = taken[each].filter(wanted).size()
	return held


func _most(label: String, held: Array[int], worth: int) -> void:
	var points_of: Array[int] = [0, 0]
	if held[0] != held[1]:
		points_of[0 if held[0] > held[1] else 1] = worth
	_line(label, held, points_of)


func _each(label: String, held: Array[int], worth: int) -> void:
	_line(label, held, [held[0] * worth, held[1] * worth])


func _line(label: String, held: Array[int], points_of: Array[int]) -> void:
	var line: Line = Line.new()
	line.label = label
	line.held = held
	line.points = points_of
	lines.append(line)
	totals[0] += points_of[0]
	totals[1] += points_of[1]
