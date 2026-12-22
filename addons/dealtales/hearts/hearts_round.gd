# SPDX-License-Identifier: MPL-2.0
class_name HeartsRound
extends RefCounted
## One hand from the deal to its score: the pass, thirteen tricks and the
## settlement. Headless. It keeps the deal and every accepted action.
##
## All four passes are held here until [method exchange] moves them in one
## step, so no seat sees an incoming card before every choice is fixed.
## A refused pass or play changes nothing.

enum Phase { PASSING = 1, PLAYING = 2, SCORED = 3 }

var phase: Phase = Phase.PLAYING:
	get:
		return _phase

## The cards as dealt. Null for a hand started from a mid-hand position.
var deal: HeartsDeal:
	get:
		return _deal

var hand_number: int:
	get:
		return _hand_number

var pass_direction: Hearts.PassDirection = Hearts.PassDirection.HOLD:
	get:
		return _direction

## The seat to act. Meaningful while the phase is PLAYING.
var turn: Hearts.Seat:
	get:
		return _state.turn

var hearts_broken: bool:
	get:
		return _state.hearts_broken

## False while seats are still passing. The opening leader is the seat
## that holds the two of clubs after the exchange, and until then nobody
## may know who that is, so nothing is worked out.
var has_leader: bool:
	get:
		return _phase != Phase.PASSING

## The completed pass, or null before it and on a hand without one.
var pass_exchange: PassExchange:
	get:
		return _exchange

## The score, or null until the last trick is settled.
var score: HandScore:
	get:
		return _score

var _totals: Array[int] = [0, 0, 0, 0]
var _goal: int = 0
var _remaining: int = 1
var _rules: HeartsRules
var _deal: HeartsDeal
var _hand_number: int = 1
var _direction: Hearts.PassDirection = Hearts.PassDirection.HOLD
var _phase: Phase = Phase.PLAYING
var _state: HeartsState
var _selections: Array[CardList] = [null, null, null, null]
var _exchange: PassExchange
var _actions: Array[HandAction] = []
var _tricks: Array[TrickResult] = []
var _score: HandScore


## A complete deal. Starts in PASSING unless nobody passes on this hand.
## The hand number is the deal's own. [param public_id] names the hand to
## an audience and is the ID of its position. It must not be the deal's
## private ID.
static func from_deal(
	rules: HeartsRules, dealt: HeartsDeal, public_id: StringName = &"hearts.hand"
) -> HeartsRound:
	var hand_round: HeartsRound = HeartsRound.new()
	hand_round._rules = rules
	hand_round._deal = dealt
	hand_round._hand_number = dealt.hand_number
	hand_round._direction = rules.pass_direction(dealt.hand_number)
	if hand_round._direction == Hearts.PassDirection.HOLD:
		hand_round._state = _opening_state(public_id, dealt.hands())
	else:
		hand_round._phase = Phase.PASSING
		hand_round._state = _passing_state(public_id, dealt.hands())
	return hand_round


## A mid-hand position, played from where it stands with no pass.
static func from_position(rules: HeartsRules, start: HeartsState, number: int) -> HeartsRound:
	var hand_round: HeartsRound = HeartsRound.new()
	hand_round._rules = rules
	hand_round._hand_number = number
	hand_round._state = start.duplicate_state()
	return hand_round


func hand(seat: Hearts.Seat) -> Array[PlayingCard]:
	return _state.hand(seat)


## A copy of the position. Changing it changes nothing here.
func position() -> HeartsState:
	return _state.duplicate_state()


## The single evaluation for one seat. See [method HeartsRules.evaluate].
func evaluate(seat: Hearts.Seat) -> Array[RuleResult]:
	return _rules.evaluate(_state, seat)


## Why the given card may be played now, from the card and the public
## state of the trick alone. See [method HeartsRules.played_reason].
func played_reason(card: PlayingCard) -> Hearts.RuleReason:
	return _rules.played_reason(
		card, _state.has_lead(), _state.led_suit(), _state.opening_trick, _state.hearts_broken
	)


func is_trick_complete() -> bool:
	return _state.is_trick_complete()


func has_passed(seat: Hearts.Seat) -> bool:
	return _selections[seat] != null


## True when every seat's pass is fixed and the exchange has not happened.
func passes_complete() -> bool:
	return _phase == Phase.PASSING and not _selections.has(null)


## Judges a pass without recording it.
func validate_pass(seat: Hearts.Seat, cards: Array[PlayingCard]) -> PassResult:
	var is_open: bool = _phase == Phase.PASSING and not has_passed(seat)
	return _rules.validate_pass(_state.hand(seat), seat, cards, is_open)


## Fixes one seat's pass. The cards stay in its hand until the exchange.
func submit_pass(seat: Hearts.Seat, cards: Array[PlayingCard]) -> PassResult:
	var result: PassResult = validate_pass(seat, cards)
	if result.allowed:
		_selections[seat] = CardList.new(cards)
		_actions.append(HandAction.new(HandAction.Kind.PASS, seat, cards))
	return result


## Moves all four passes at once and starts play. Returns null and changes
## nothing unless every seat's pass is fixed.
func exchange() -> PassExchange:
	if not passes_complete():
		return null
	_exchange = PassExchange.new(_direction, _selections)
	var piles: Array[CardList] = []
	for seat: Hearts.Seat in Hearts.seats():
		var cards: Array[PlayingCard] = []
		for card: PlayingCard in _state.hand(seat):
			if not _selections[seat].has(card):
				cards.append(card)
		cards.append_array(_exchange.received(seat))
		cards.sort_custom(PlayingCard.hand_order)
		piles.append(CardList.new(cards))
	_state = _opening_state(_state.fixture_id, piles)
	_phase = Phase.PLAYING
	return _exchange


## What the rules say about one play, without making it.
func validate_play(seat: Hearts.Seat, card: PlayingCard) -> RuleResult:
	if _phase != Phase.PLAYING:
		var none: Array[PlayingCard] = []
		return RuleResult.new(
			card, seat, false, Hearts.RuleId.TURN_ORDER, Hearts.RuleReason.NOT_YOUR_TURN, none
		)
	return _rules.validate_play(_state, seat, card)


## Plays a card when the rules allow it. A refused play changes nothing.
func play(seat: Hearts.Seat, card: PlayingCard) -> RuleResult:
	var result: RuleResult = validate_play(seat, card)
	if result.allowed:
		_rules.commit_play(_state, seat, card)
		var played: Array[PlayingCard] = [card]
		_actions.append(HandAction.new(HandAction.Kind.PLAY, seat, played))
	return result


## Settles the complete trick. After the last one the hand is scored.
## Returns null and changes nothing while the trick is incomplete.
func capture() -> TrickResult:
	if _phase != Phase.PLAYING:
		return null
	var trick: TrickResult = _rules.capture_trick(_state)
	if trick == null:
		return null
	_tricks.append(trick)
	if _state.cards_in_hands() == 0:
		_score = _rules.score_hand(_state)
		_phase = Phase.SCORED
	return trick


## The accepted passes and plays, oldest first.
func actions() -> Array[HandAction]:
	return _actions.duplicate()


## The settled tricks, oldest first.
func tricks() -> Array[TrickResult]:
	return _tricks.duplicate()


func set_match(scores: Array[int], length: MatchLength, completed: int) -> void:
	_totals = scores.duplicate()
	_goal = (
		_rules.snapshot.policies.target_score if length.kind == MatchLength.Kind.TO_TARGET else 0
	)
	_remaining = 0 if _goal else length.hand_count - completed


## Everything one seat may know: its own cards, the open trick, the rules'
## verdict on each of its cards, the public course of the hand and its own
## side of the pass. No other seat's cards are in it.
func observation(seat: Hearts.Seat) -> SeatObservation:
	var knowledge: HandKnowledge = HandKnowledge.new(
		_hand_number, _direction, _phase == Phase.PASSING
	)
	knowledge.with_public(_state, _tricks)
	if _deal == null:
		knowledge.with_partial_history()
	if _exchange != null:
		knowledge.with_pass(_exchange.given(seat), _exchange.received(seat))
	var options: Array[RuleResult] = []
	if _phase == Phase.PLAYING:
		options = _rules.evaluate(_state, seat)
	return (
		SeatObservation
		. new(seat, _state.hand(seat), _state.trick(), options, _rules.snapshot)
		. with_knowledge(knowledge)
		. with_match(_totals, _goal, _remaining)
	)


## Every field of the hand as one line, pending passes included.
func fingerprint() -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("phase=%d hand=%d pass=%d" % [_phase, _hand_number, _direction])
	parts.append(_state.fingerprint())
	for seat: Hearts.Seat in Hearts.seats():
		parts.append("selected=[%s]" % (_selections[seat].ids() if has_passed(seat) else "-"))
	var accepted: PackedStringArray = PackedStringArray()
	for action: HandAction in _actions:
		accepted.append(str(action))
	parts.append("actions=[%s]" % "; ".join(accepted))
	return " | ".join(parts)


## The position while seats pass. It names no real leader: the first seat
## stands in, and [member has_leader] is false.
static func _passing_state(id: StringName, piles: Array[CardList]) -> HeartsState:
	return HeartsState.new(id, piles, Hearts.Seat.WILLIAM, false, true)


static func _opening_state(id: StringName, piles: Array[CardList]) -> HeartsState:
	var leader: Hearts.Seat = Hearts.Seat.WILLIAM
	var two: PlayingCard = PlayingCard.of(PlayingCard.Suit.CLUBS, PlayingCard.Rank.TWO)
	for seat: Hearts.Seat in Hearts.seats():
		if piles[seat].has(two):
			leader = seat
	return HeartsState.new(id, piles, leader, false, true)
