# SPDX-License-Identifier: MPL-2.0
class_name SeatObservation
extends RefCounted
## What one seat may know when it decides: its own hand, the public trick
## and the rules' verdict on each card it holds. Read-only.
##
## No other hand is reachable from here, so a strategy cannot peek.

var rule_snapshot: HeartsRulesSnapshot:
	get:
		return _rules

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

## The public course of the hand and this seat's side of the pass. Null in
## the one-trick lesson, which has no history.
var knowledge: HandKnowledge:
	get:
		return _knowledge

## Match scores before this hand, in seat order.
var totals: Array[int]:
	get:
		return _totals.duplicate()

## Zero for a fixed length.
var target: int:
	get:
		return _target

## Includes this hand. Zero for a target match.
var hands_remaining: int:
	get:
		return _remaining

var _totals: Array[int] = [0, 0, 0, 0]
var _target: int = 0
var _remaining: int = 1
var _rules: HeartsRulesSnapshot
var _knowledge: HandKnowledge
var _seat: Hearts.Seat
var _hand: Array[PlayingCard] = []
var _trick: Array[TrickPlay] = []
var _options: Array[RuleResult] = []


func _init(
	observed_seat: Hearts.Seat,
	observed_hand: Array[PlayingCard],
	observed_trick: Array[TrickPlay],
	observed_options: Array[RuleResult],
	snapshot: HeartsRulesSnapshot = null
) -> void:
	_rules = snapshot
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
		rules.evaluate(state, observed_seat),
		rules.snapshot
	)


func with_match(scores: Array[int], goal: int, remaining: int) -> SeatObservation:
	_totals = scores.duplicate()
	_target = goal
	_remaining = remaining
	return self


func with_knowledge(seat_knowledge: HandKnowledge) -> SeatObservation:
	_knowledge = seat_knowledge
	return self


## Everything this seat may know, as one line. Two observations with equal
## fingerprints must lead to the same decision.
func fingerprint() -> String:
	var plays: PackedStringArray = PackedStringArray()
	for play: TrickPlay in _trick:
		plays.append(str(play))
	var verdicts: PackedStringArray = PackedStringArray()
	for option: RuleResult in _options:
		verdicts.append("%s:%s:%d" % [option.card.id, option.allowed, option.reason])
	return (
		"match=%s/%d/%d policy=%s seat=%d hand=[%s] trick=[%s] options=[%s] %s"
		% [
			_totals,
			_target,
			_remaining,
			(
				[_rules.policies.fingerprint(), _rules.heart_points, _rules.queen_of_spades_points]
				if _rules != null
				else []
			),
			_seat,
			CardList.new(_hand).ids(),
			" ".join(plays),
			" ".join(verdicts),
			_knowledge.fingerprint() if _knowledge != null else "",
		]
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
	return HeartsRules.current_winner(_trick)


func allowed_cards() -> Array[PlayingCard]:
	var allowed: Array[PlayingCard] = []
	for option: RuleResult in _options:
		if option.allowed:
			allowed.append(option.card)
	return allowed


## True when a card was led and the seat holds no card of that suit.
func is_void_in_led_suit() -> bool:
	return has_lead() and not _hand.is_empty() and count_in_suit(led_suit()) == 0


func count_in_suit(suit: PlayingCard.Suit) -> int:
	var count: int = 0
	for card: PlayingCard in _hand:
		if card.suit == suit:
			count += 1
	return count
