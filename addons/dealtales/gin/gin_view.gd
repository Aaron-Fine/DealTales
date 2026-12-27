# SPDX-License-Identifier: MPL-2.0
class_name GinView
extends DuelView
## What one side sees of a Gin Rummy deal.

## The discard pile from the bottom up. Every card in it was seen.
var discards: Array[PlayingCard] = []
var stock_count: int = 0
## Cards the other side took from the pile and has not let go since.
var other_took: Array[PlayingCard] = []
## Cards the other side let go, the first one first.
var other_let_go: Array[PlayingCard] = []
## Cards this side took the same way: what the other side knows.
var known_mine: Array[PlayingCard] = []
## The card just taken from the pile, which may not go straight back.
var just_taken: PlayingCard
## True when the first card was refused by both and only the stock is left.
var stock_only: bool = false
var limit: int = 10
var target: int = 100
## How the deal ended, once it has.
var ending: GinEnding


func top() -> PlayingCard:
	return discards[-1] if not discards.is_empty() else null


func fingerprint() -> String:
	return (
		(
			"%s discards=[%s] stock=%d took=[%s] let=[%s] mine=[%s] "
			+ "taken=%s only=%s limit=%d target=%d end=%s"
		)
		% [
			_base_print(),
			ids(discards),
			stock_count,
			ids(other_took),
			ids(other_let_go),
			ids(known_mine),
			just_taken.id if just_taken != null else &"-",
			stock_only,
			limit,
			target,
			ending != null
		]
	)
