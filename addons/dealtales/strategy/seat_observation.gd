# SPDX-License-Identifier: MPL-2.0
class_name SeatObservation
extends RefCounted
## What one seat may know when it decides: its own hand, the public trick
## and the rules' verdict on each card it holds. Read-only.
##
## No other hand is reachable from here, so a strategy cannot peek.

var seat: Hearts.Seat:
	get:
		return _seat

var hand: Array[PlayingCard]:
	get:
		return _hand.duplicate()

var trick: Array[TrickPlay]:
	get:
		return _trick.duplicate()

## One result per held card, from [method HeartsRules.evaluate].
var options: Array[RuleResult]:
	get:
		return _options.duplicate()

var _seat: Hearts.Seat
var _hand: Array[PlayingCard] = []
var _trick: Array[TrickPlay] = []
var _options: Array[RuleResult] = []


func _init(
	observed_seat: Hearts.Seat,
	observed_hand: Array[PlayingCard],
	observed_trick: Array[TrickPlay],
	observed_options: Array[RuleResult]
) -> void:
	_seat = observed_seat
	_hand = observed_hand.duplicate()
	_trick = observed_trick.duplicate()
	_options = observed_options.duplicate()


static func from_state(
	state: HeartsState, observed_seat: Hearts.Seat, rules: HeartsRules
) -> SeatObservation:
	return SeatObservation.new(
		observed_seat,
		state.hand(observed_seat),
		state.trick(),
		rules.evaluate(state, observed_seat)
	)


func has_lead() -> bool:
	return not _trick.is_empty()


## Meaningful only when [method has_lead] is true.
func led_suit() -> PlayingCard.Suit:
	if _trick.is_empty():
		return PlayingCard.Suit.CLUBS
	return _trick[0].card.suit


## The play currently winning the trick, or null before the lead.
func current_winner() -> TrickPlay:
	if _trick.is_empty():
		return null
	var winning: TrickPlay = _trick[0]
	for play: TrickPlay in _trick:
		if play.card.suit == winning.card.suit and play.card.rank > winning.card.rank:
			winning = play
	return winning


func allowed_cards() -> Array[PlayingCard]:
	var allowed: Array[PlayingCard] = []
	for option: RuleResult in _options:
		if option.allowed:
			allowed.append(option.card)
	return allowed


## True when the seat holds no card of the led suit.
func is_void_in_led_suit() -> bool:
	if _options.is_empty():
		return false
	for option: RuleResult in _options:
		if option.reason != Hearts.RuleReason.VOID_IN_LED_SUIT:
			return false
	return true


func count_in_suit(suit: PlayingCard.Suit) -> int:
	var count: int = 0
	for card: PlayingCard in _hand:
		if card.suit == suit:
			count += 1
	return count
