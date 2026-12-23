# SPDX-License-Identifier: MPL-2.0
class_name DuelMove
extends RefCounted
## One thing a side may do at its turn. Read-only by convention.
##
## A game names its own kinds. [member cards] are the other cards the move
## touches: the ones captured, built on or laid away. [member builds] are
## the numbers of builds on a Cassino table. [member amount] is the value
## of a new build or the points a learner counted.

var kind: StringName = &""
var card: PlayingCard
var cards: Array[PlayingCard] = []
var builds: Array[int] = []
var amount: int = 0


static func of(
	move_kind: StringName, move_card: PlayingCard = null, other_cards: Array[PlayingCard] = []
) -> DuelMove:
	var move: DuelMove = DuelMove.new()
	move.kind = move_kind
	move.card = move_card
	move.cards = other_cards.duplicate()
	return move


## Two moves that would do the same thing have the same fingerprint, in
## whatever order their cards were chosen.
func fingerprint() -> String:
	var ids: PackedStringArray = PackedStringArray()
	for each: PlayingCard in cards:
		ids.append(String(each.id))
	ids.sort()
	var numbers: Array[int] = builds.duplicate()
	numbers.sort()
	return (
		"%s %s [%s] %s %d"
		% [kind, card.id if card != null else &"-", " ".join(ids), str(numbers), amount]
	)
