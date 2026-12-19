# SPDX-License-Identifier: MPL-2.0
class_name HeartsRules
extends RefCounted
## Legality, commit validation and trick settlement for one session.
##
## [method evaluate] is the single evaluation. Strategies, the table and the
## commit check all read its results. It changes nothing. Only
## [method commit_play] and [method capture_trick] change a state.

var snapshot: HeartsRulesSnapshot:
	get:
		return _snapshot

var _snapshot: HeartsRulesSnapshot


func _init(rules_snapshot: HeartsRulesSnapshot) -> void:
	_snapshot = rules_snapshot


## One result per card the seat holds, in hand order.
func evaluate(state: HeartsState, seat: Hearts.Seat) -> Array[RuleResult]:
	var results: Array[RuleResult] = []
	var held: Array[PlayingCard] = state.hand(seat)
	var no_evidence: Array[PlayingCard] = []
	if not state.has_lead():
		for card: PlayingCard in held:
			results.append(_result(card, seat, true, Hearts.RuleReason.OPEN_LEAD, no_evidence))
		return results
	var led: PlayingCard.Suit = state.led_suit()
	var matches: Array[PlayingCard] = []
	for card: PlayingCard in held:
		if card.suit == led:
			matches.append(card)
	for card: PlayingCard in held:
		var result: RuleResult
		if matches.is_empty():
			result = _result(card, seat, true, Hearts.RuleReason.VOID_IN_LED_SUIT, no_evidence)
		elif card.suit == led:
			result = _result(card, seat, true, Hearts.RuleReason.FOLLOWS_SUIT, no_evidence)
		else:
			result = _result(card, seat, false, Hearts.RuleReason.MUST_FOLLOW, matches)
		results.append(result.with_led_suit(led))
	return results


## The cards [method evaluate] allows, in hand order.
func legal_cards(state: HeartsState, seat: Hearts.Seat) -> Array[PlayingCard]:
	var legal: Array[PlayingCard] = []
	for result: RuleResult in evaluate(state, seat):
		if result.allowed:
			legal.append(result.card)
	return legal


## Checks turn, ownership and legality without changing the state.
## [param card] may be null when an adapter sent an unknown ID.
func validate_play(state: HeartsState, seat: Hearts.Seat, card: PlayingCard) -> RuleResult:
	var no_evidence: Array[PlayingCard] = []
	if state.is_trick_complete() or seat != state.turn:
		return RuleResult.new(
			card,
			seat,
			false,
			Hearts.RuleId.TURN_ORDER,
			Hearts.RuleReason.NOT_YOUR_TURN,
			no_evidence
		)
	if card != null:
		for result: RuleResult in evaluate(state, seat):
			if result.card == card:
				return result
	return RuleResult.new(
		card, seat, false, Hearts.RuleId.TURN_ORDER, Hearts.RuleReason.NOT_IN_HAND, no_evidence
	)


## Validates, then plays the card when it is allowed. A rejected play
## leaves the state exactly as it was.
func commit_play(state: HeartsState, seat: Hearts.Seat, card: PlayingCard) -> RuleResult:
	var result: RuleResult = validate_play(state, seat, card)
	if result.allowed:
		state.place(seat, card)
	return result


## Settles four plays. Ranks compare only inside the led suit. Returns null
## unless exactly one play per seat is given.
func settle_trick(plays: Array[TrickPlay]) -> TrickResult:
	if plays.size() != Hearts.SEAT_COUNT:
		return null
	var winning: TrickPlay = plays[0]
	var penalty_cards: Array[PlayingCard] = []
	var penalty_values: Array[int] = []
	for play: TrickPlay in plays:
		if play.card.suit == winning.card.suit and play.card.rank > winning.card.rank:
			winning = play
		var value: int = _snapshot.penalty_for(play.card)
		if play.card.is_penalty_card():
			penalty_cards.append(play.card)
			penalty_values.append(value)
	return TrickResult.new(winning.seat, winning.card, plays, penalty_cards, penalty_values)


## Settles the complete trick on the table and gives it to the winner.
## Returns null and changes nothing while the trick is incomplete.
func capture_trick(state: HeartsState) -> TrickResult:
	if not state.is_trick_complete():
		return null
	var result: TrickResult = settle_trick(state.trick())
	state.capture(result)
	return result


func _result(
	card: PlayingCard,
	seat: Hearts.Seat,
	allowed: bool,
	reason: Hearts.RuleReason,
	relevant: Array[PlayingCard]
) -> RuleResult:
	return RuleResult.new(card, seat, allowed, Hearts.RuleId.FOLLOW_SUIT, reason, relevant)
