# SPDX-License-Identifier: MPL-2.0
class_name PositionalPass
extends RefCounted
## A pass that plans the hand from the seat's own cards.
## Positional judges protection by length. The tracker counts lower spades.
## Spend high spades if exposed, then try to empty a side suit.

const SIDE_SUITS: Array[PlayingCard.Suit] = [PlayingCard.Suit.CLUBS, PlayingCard.Suit.DIAMONDS]


static func choose_by_length(observation: SeatObservation, count: int) -> PassDecision:
	var high: Array[PlayingCard] = high_spades(observation.hand)
	var protected: Array[PlayingCard] = []
	if observation.count_in_suit(PlayingCard.Suit.SPADES) >= 4:
		protected = high.duplicate()
		if not high.is_empty() and high[0].is_queen_of_spades():
			for card: PlayingCard in observation.hand:
				if card.suit == PlayingCard.Suit.SPADES and card.rank < PlayingCard.Rank.QUEEN:
					protected.append(card)
	return _plan(observation, count, high, protected)


static func choose(observation: SeatObservation, count: int) -> PassDecision:
	var protected: Array[PlayingCard] = []
	var high: Array[PlayingCard] = high_spades(observation.hand)
	for card: PlayingCard in observation.hand:
		if card.suit == PlayingCard.Suit.SPADES and not high.has(card):
			protected.append(card)
	if protected.size() >= 3:
		protected.append_array(high)
	return _plan(observation, count, high, protected)


static func _plan(
	observation: SeatObservation,
	count: int,
	high: Array[PlayingCard],
	protected: Array[PlayingCard]
) -> PassDecision:
	var hand: Array[PlayingCard] = observation.hand
	var chosen: Array[PlayingCard] = []
	if not high.is_empty() and not protected.has(high[0]):
		high.reverse()
		chosen = high.slice(0, count)
	var short: Array[PlayingCard] = short_suit(hand, count - chosen.size())
	short.reverse()
	chosen.append_array(short)
	var rest: Array[PlayingCard] = []
	for card: PlayingCard in hand:
		if not chosen.has(card) and not protected.has(card):
			rest.append(card)
	rest.sort_custom(passes_before)
	chosen.append_array(rest.slice(0, count - chosen.size()))
	# In a spade-heavy hand a legal pass can require some protected cards.
	if chosen.size() < count:
		for card: PlayingCard in high:
			if chosen.size() < count and not chosen.has(card) and not card.is_queen_of_spades():
				chosen.append(card)
		hand.reverse()
		for card: PlayingCard in hand:
			if chosen.size() < count and not chosen.has(card) and not card.is_queen_of_spades():
				chosen.append(card)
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
static func high_spades(hand: Array[PlayingCard]) -> Array[PlayingCard]:
	var high: Array[PlayingCard] = []
	for card: PlayingCard in hand:
		if _is_high_spade(card):
			high.append(card)
	return high


## Every card of the shorter side suit that fits in [param room], low to
## high. Empty when neither fits or room is zero.
static func short_suit(hand: Array[PlayingCard], room: int) -> Array[PlayingCard]:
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


static func passes_before(left: PlayingCard, right: PlayingCard) -> bool:
	if _danger(left) != _danger(right):
		return _danger(left) > _danger(right)
	return left.suit < right.suit


static func _danger(card: PlayingCard) -> int:
	if card.is_heart() and card.rank < PlayingCard.Rank.TEN:
		return card.rank
	return PassStrategy.danger(card)
