# SPDX-License-Identifier: MPL-2.0
class_name CassinoEnding
extends RefCounted
## The last few cards of a Cassino deal, played out in thought. Once the
## deck is out, every card a side has not seen is in the other hand, so
## nothing is left to guess and each move has an exact result.

## Cards left in both hands together that are thought through.
const MOST_CARDS: int = 4
## Where the search gives up. A side with no answer goes by its other ideas.
const MOST_TABLES: int = 500

var _tables: int = 0


## What each move brings in the end, as points of the deal for the side to
## move less those of the other, both sides playing as well as they can.
## Empty when the end is not near enough or takes too long to think through.
static func margins(
	seen: CassinoView, moves: Array[DuelMove], other_hand: Array[PlayingCard]
) -> Dictionary[DuelMove, int]:
	var found: Dictionary[DuelMove, int] = {}
	if seen.stock_count > 0 or seen.hand.size() + other_hand.size() > MOST_CARDS:
		return found
	if other_hand.size() != seen.other_count:
		return found
	var search: CassinoEnding = CassinoEnding.new()
	for move: DuelMove in moves:
		found[move] = search._after(seen, move, other_hand, -1000, 1000)
		if search._tables > MOST_TABLES:
			found.clear()
			return found
	return found


func _after(
	seen: CassinoView, move: DuelMove, other_hand: Array[PlayingCard], low: int, high: int
) -> int:
	_tables += 1
	if _tables > MOST_TABLES:
		return 0
	var table: CassinoView = CassinoMoves.after(seen, move)
	if other_hand.is_empty() and table.hand.is_empty():
		return _count(table)
	var mine: Array[PlayingCard] = table.hand
	table.side = Duel.other(seen.side)
	table.hand = other_hand
	table.other_count = mine.size()
	if other_hand.is_empty():
		table.side = seen.side
		table.hand = mine
		return _best(table, other_hand, low, high)
	return -_best(table, mine, -high, -low)


func _best(seen: CassinoView, other_hand: Array[PlayingCard], low: int, high: int) -> int:
	var most: int = -1000
	for move: DuelMove in CassinoMoves.of(seen):
		most = maxi(most, _after(seen, move, other_hand, maxi(low, most), high))
		if most >= high or _tables > MOST_TABLES:
			break
	return most


static func _count(table: CassinoView) -> int:
	var piles: Array[Array] = [table.taken[0].duplicate(), table.taken[1].duplicate()]
	piles[table.last_taker].append_array(table.loose)
	for each: CassinoBuild in table.builds:
		piles[table.last_taker].append_array(each.cards())
	var tally: CassinoTally = CassinoTally.of(piles, table.sweeps, table.counts_sweeps)
	return tally.totals[table.side] - tally.totals[Duel.other(table.side)]
