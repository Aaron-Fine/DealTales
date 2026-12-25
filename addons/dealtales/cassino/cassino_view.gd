# SPDX-License-Identifier: MPL-2.0
class_name CassinoView
extends DuelView
## What one side sees of a Cassino table. Every captured card was taken in
## the open, so both piles are known to a side that pays attention.

var loose: Array[PlayingCard] = []
var builds: Array[CassinoBuild] = []
## The cards each side has taken, by [enum Duel.Seat].
var taken: Array[Array] = [[], []]
var sweeps: Array[int] = [0, 0]
## Who took cards last, and so gets what is left at the end.
var last_taker: Duel.Seat = Duel.Seat.LEARNER
var stock_count: int = 0
var target: int = 21
var counts_sweeps: bool = true
## True when a picture card may take every card of its rank.
var takes_all_pictures: bool = false
var tally: CassinoTally


func build(number: int) -> CassinoBuild:
	for each: CassinoBuild in builds:
		if each.number == number:
			return each
	return null


func owns_build(who: Duel.Seat) -> bool:
	for each: CassinoBuild in builds:
		if each.owner == who:
			return true
	return false


func fingerprint() -> String:
	return (
		"%s loose=[%s] builds=%s taken=[%s][%s] sweeps=%s last=%d stock=%d target=%d %s %s"
		% [
			_base_print(),
			ids(loose),
			str(builds),
			str(taken[0]),
			str(taken[1]),
			str(sweeps),
			last_taker,
			stock_count,
			target,
			counts_sweeps,
			takes_all_pictures
		]
	)
