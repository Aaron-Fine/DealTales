# SPDX-License-Identifier: MPL-2.0
class_name MatchStanding
extends RefCounted
## What the score cues remember between hands: who last led alone and how
## far behind each seat has been. Read from displayed totals only.
##
## Progress in Hearts is the negative score. A seat's margin is its
## progress minus the best other seat's: positive when it leads alone,
## zero when it shares the lead, negative when it trails.

const NOBODY: int = -1

## The last seat that led alone, kept through ties, or [constant NOBODY].
var last_sole_leader: int = NOBODY
## The lowest margin each seat has had at a hand boundary. Never above 0.
var deepest: Array[int] = [0, 0, 0, 0]


## The standing of a match that starts from the given totals.
static func starting(totals: Array[int]) -> MatchStanding:
	return MatchStanding.new().after(totals)


## The seat's margin over the best other seat.
static func margin(totals: Array[int], seat: Hearts.Seat) -> int:
	var best_other: int = 0
	var found: bool = false
	for other: Hearts.Seat in Hearts.seats():
		if other != seat and (not found or totals[other] < best_other):
			best_other = totals[other]
			found = true
	return best_other - totals[seat]


## The seats on the lowest total.
static func leaders(totals: Array[int]) -> Array[Hearts.Seat]:
	var lowest: int = totals.min()
	var leading: Array[Hearts.Seat] = []
	for seat: Hearts.Seat in Hearts.seats():
		if totals[seat] == lowest:
			leading.append(seat)
	return leading


## The standing once the given totals are on the board. This one is left
## as it was.
func after(totals: Array[int]) -> MatchStanding:
	var next: MatchStanding = MatchStanding.new()
	next.last_sole_leader = last_sole_leader
	var leading: Array[Hearts.Seat] = leaders(totals)
	if leading.size() == 1:
		next.last_sole_leader = leading[0]
	for seat: Hearts.Seat in Hearts.seats():
		next.deepest[seat] = mini(deepest[seat], margin(totals, seat))
	return next


func fingerprint() -> String:
	return "%d %s" % [last_sole_leader, deepest]
