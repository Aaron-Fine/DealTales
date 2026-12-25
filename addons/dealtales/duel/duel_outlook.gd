# SPDX-License-Identifier: MPL-2.0
@abstract class_name DuelOutlook
extends RefCounted
## One decision as the techniques see it: the view of the side to move, the
## moves it may choose from, and whatever is costly to work out and wanted
## more than once. It is made from the view alone, so nothing hidden can
## reach a technique through it.

var moves: Array[DuelMove] = []


## The answer when there is nothing to decide, else null.
func settled() -> DuelChoice:
	return null


## The cards a reason for this move is about, when it names none itself.
func cards_of(move: DuelMove) -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	if move.card != null:
		cards.append(move.card)
	return cards


## How likely a hand of [param held] cards is to hold one of
## [param wanted] cards, out of [param unseen] that are all equally likely.
## It is certain when the hand is all there is.
static func odds(wanted: int, unseen: int, held: int) -> float:
	var none: float = 1.0
	for drawn: int in range(mini(held, unseen)):
		none *= maxf(0.0, float(unseen - drawn - wanted) / (unseen - drawn))
	return 1.0 - none if wanted > 0 else 0.0
