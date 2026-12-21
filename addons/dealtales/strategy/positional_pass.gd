# SPDX-License-Identifier: MPL-2.0
class_name PositionalPass
extends RefCounted
## A pass that plans the hand from the seat's own cards.
##
## In order: with three spades or fewer, the queen, king and ace of spades
## go, because too few low spades are left to play under them. Then the
## shorter of clubs and diamonds is passed whole when it fits, which leaves
## the seat void in it. The rest is filled as [PassStrategy] would, except
## that with four spades or more the high spades are kept: the length
## protects them. The reason is PASS_SHORT_SUIT when a suit was emptied and
## PASS_DANGER otherwise.

const GUARDED_LENGTH: int = 4
const SIDE_SUITS: Array[PlayingCard.Suit] = [PlayingCard.Suit.CLUBS, PlayingCard.Suit.DIAMONDS]


static func choose(observation: SeatObservation, count: int) -> PassDecision:
	var hand: Array[PlayingCard] = observation.hand
	var guarded: bool = observation.count_in_suit(PlayingCard.Suit.SPADES) >= GUARDED_LENGTH
	var chosen: Array[PlayingCard] = []
	if not guarded:
		var high: Array[PlayingCard] = _high_spades(hand)
		high.reverse()
		chosen = high.slice(0, count)
	var short: Array[PlayingCard] = _short_suit(hand, count - chosen.size())
	short.reverse()
	chosen.append_array(short)
	var rest: Array[PlayingCard] = []
	for card: PlayingCard in hand:
		var kept_back: bool = guarded and _is_high_spade(card)
		if not chosen.has(card) and not kept_back:
			rest.append(card)
	rest.sort_custom(_passes_before)
	chosen.append_array(rest.slice(0, count - chosen.size()))
	if short.is_empty():
		return PassDecision.new(observation.seat, chosen, Hearts.StrategyReason.PASS_DANGER)
	return (
		PassDecision
		. new(observation.seat, chosen, Hearts.StrategyReason.PASS_SHORT_SUIT)
		. supported_by(short)
		. about_suit(short[0].suit)
	)


static func _is_high_spade(card: PlayingCard) -> bool:
	return card.suit == PlayingCard.Suit.SPADES and card.rank >= PlayingCard.Rank.QUEEN


## In hand order, so from the queen up.
static func _high_spades(hand: Array[PlayingCard]) -> Array[PlayingCard]:
	var high: Array[PlayingCard] = []
	for card: PlayingCard in hand:
		if _is_high_spade(card):
			high.append(card)
	return high


## Every card of the shorter side suit that fits in [param room], low to
## high. Empty when neither fits or room is zero.
static func _short_suit(hand: Array[PlayingCard], room: int) -> Array[PlayingCard]:
	var best: Array[PlayingCard] = []
	for suit: PlayingCard.Suit in SIDE_SUITS:
		var held: Array[PlayingCard] = []
		for card: PlayingCard in hand:
			if card.suit == suit:
				held.append(card)
		if held.is_empty() or held.size() > room:
			continue
		if best.is_empty() or held.size() < best.size():
			best = held
	return best


static func _passes_before(left: PlayingCard, right: PlayingCard) -> bool:
	if PassStrategy.danger(left) != PassStrategy.danger(right):
		return PassStrategy.danger(left) > PassStrategy.danger(right)
	return left.suit < right.suit
