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
		made.deadwood = GinHand.cost_of(_without(seen.hand, each))
		made.in_meld = not eleven.meld_of(each).is_empty()
		found.append(made)
	found.sort_custom(_cheaper)
	return found


static func after(hand: Array[PlayingCard], gone: PlayingCard) -> GinHand:
	return GinHand.best(_without(hand, gone))


static func _without(hand: Array[PlayingCard], gone: PlayingCard) -> Array[PlayingCard]:
	var rest: Array[PlayingCard] = hand.duplicate()
	rest.erase(gone)
	return rest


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


## Whether the other side has let a card of this rank go, and picked up
## nothing that goes with this one since.
func is_echo(seen: GinView) -> bool:
	for each: PlayingCard in seen.other_let_go:
		if each.rank == card.rank:
			return danger(seen) == 0
	return false


## How many melds of three the other side could still make with this card
## out of cards this side has not seen or saw it pick up.
func uses_for_other(seen: GinView) -> int:
	var gone: Array[PlayingCard] = seen.hand + seen.discards
	var mates: int = 0
	for suit: PlayingCard.Suit in PlayingCard.Suit.values():
		var mate: PlayingCard = PlayingCard.of(suit, card.rank)
		if mate != card and not gone.has(mate):
			mates += 1
	# Two of three mates make three different sets, two make one.
	var uses: int = 3 if mates == 3 else (1 if mates == 2 else 0)
	var order: int = DuelGame.order(card)
	var free: Array[bool] = []
	for step: int in range(-2, 3):
		free.append(step == 0 or _is_free(order + step, gone))
	for from: int in range(3):
		if free[from] and free[from + 1] and free[from + 2]:
			uses += 1
	return uses


func _is_free(order: int, gone: Array[PlayingCard]) -> bool:
	if order < 1 or order > 13:
		return false
	# The ace counts one here and stands last in the deck's own order.
	var rank: int = PlayingCard.Rank.ACE if order == 1 else order
	return not gone.has(PlayingCard.of(card.suit, rank as PlayingCard.Rank))


## The cards this side has not seen that would join a meld once this one
## is gone, a meld already made included: that frees a loose card to go.
func helpers(seen: GinView) -> Array[PlayingCard]:
	var held: PackedInt32Array = GinHand.bits_of(_without(seen.hand, card))
	var melded: int = GinHand.melded_in(held)
	var found: Array[PlayingCard] = []
	for each: PlayingCard in _candidates(seen, held):
		var with_it: PackedInt32Array = held.duplicate()
		with_it[each.suit] |= 1 << DuelGame.order(each)
		if GinHand.melded_in(with_it) > melded:
			found.append(each)
	return found


## The cards this side has not seen that would leave nothing loose: gin with
## the next draw.
func finishers(seen: GinView) -> Array[PlayingCard]:
	var rest: Array[PlayingCard] = _without(seen.hand, card)
	var found: Array[PlayingCard] = []
	var held: PackedInt32Array = GinHand.bits_of(rest)
	for each: PlayingCard in _candidates(seen, held):
		if GinHand.can_discard_for_gin(DuelGame.with_card(rest, each)):
			found.append(each)
	return found


## A finisher must join a meld, but the best eleven-card arrangement need
## not use that meld. Filter only by public knowledge and possible partners.
static func _candidates(seen: GinView, held: PackedInt32Array) -> Array[PlayingCard]:
	var known: PackedInt32Array = GinHand.bits_of(seen.hand + seen.discards + seen.other_took)
	var found: Array[PlayingCard] = []
	for each: PlayingCard in PlayingCard.deck():
		var order: int = DuelGame.order(each)
		if not (known[each.suit] & (1 << order)) and _could_join(held, each.suit, order):
			found.append(each)
	return found


## Whether two cards here would make a meld with this one: a quick look
## that spares most cards the search for the best arrangement.
static func _could_join(held: PackedInt32Array, suit: int, order: int) -> bool:
	var same: int = 0
	for word: int in held:
		same += (word >> order) & 1
	# Bits 0, 1, 3 and 4 are two below, one below, one above and two above.
	var near: int = ((held[suit] << 2) >> order) & 31
	return same >= 2 or near & 3 == 3 or near & 10 == 10 or near & 24 == 24


static func _cheaper(left: GinDiscard, right: GinDiscard) -> bool:
	if left.in_meld != right.in_meld and left.deadwood == right.deadwood:
		return not left.in_meld
	if left.deadwood != right.deadwood:
		return left.deadwood < right.deadwood
	return PlayingCard.hand_order(left.card, right.card)
