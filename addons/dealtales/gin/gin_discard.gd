# SPDX-License-Identifier: MPL-2.0
class_name GinDiscard
extends RefCounted
## One card a side could let go from its eleven, and what that leaves.

var card: PlayingCard
## What the other ten then cost.
var deadwood: int = 0
## True when the card stands in a meld of the eleven as best arranged.
var in_meld: bool = false


## Every card that may go, the one leaving the cheapest hand first.
static func all_of(seen: GinView) -> Array[GinDiscard]:
	var eleven: GinHand = GinHand.best(seen.hand)
	var found: Array[GinDiscard] = []
	for each: PlayingCard in seen.hand:
		if each == seen.just_taken:
			continue
		var made: GinDiscard = GinDiscard.new()
		made.card = each
		made.deadwood = after(seen.hand, each).deadwood
		made.in_meld = not eleven.meld_of(each).is_empty()
		found.append(made)
	found.sort_custom(_cheaper)
	return found


static func after(hand: Array[PlayingCard], gone: PlayingCard) -> GinHand:
	var rest: Array[PlayingCard] = hand.duplicate()
	rest.erase(gone)
	return GinHand.best(rest)


func pips() -> int:
	return DuelGame.pips(card)


## Cards in the hand it could grow a meld with: the same rank, or the same
## suit one or two away.
func partners(hand: Array[PlayingCard]) -> int:
	var found: int = 0
	for each: PlayingCard in hand:
		if each != card and are_partners(each, card):
			found += 1
	return found


static func are_partners(left: PlayingCard, right: PlayingCard) -> bool:
	if left.rank == right.rank:
		return true
	return left.suit == right.suit and absi(DuelGame.order(left) - DuelGame.order(right)) <= 2


## How many of the cards the other side picked up this one goes with.
func danger(seen: GinView) -> int:
	var found: int = 0
	for each: PlayingCard in seen.other_took:
		if are_partners(each, card):
			found += 1
	return found


## The cards this side has not seen that would join a meld once this one
## is gone.
func helpers(seen: GinView) -> Array[PlayingCard]:
	var rest: Array[PlayingCard] = seen.hand.duplicate()
	rest.erase(card)
	var found: Array[PlayingCard] = []
	for each: PlayingCard in PlayingCard.deck():
		if seen.hand.has(each) or seen.discards.has(each) or seen.other_took.has(each):
			continue
		if (
			GinHand.best(DuelGame.with_card(rest, each)).deadwood
			< deadwood + (1 if deadwood == 0 else 0)
		):
			found.append(each)
	return found


static func _cheaper(left: GinDiscard, right: GinDiscard) -> bool:
	if left.in_meld != right.in_meld and left.deadwood == right.deadwood:
		return not left.in_meld
	if left.deadwood != right.deadwood:
		return left.deadwood < right.deadwood
	return PlayingCard.hand_order(left.card, right.card)
