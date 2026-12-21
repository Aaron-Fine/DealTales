# SPDX-License-Identifier: MPL-2.0
class_name TrickView
extends RefCounted
## The last settled trick of the current hand, for looking back at:
## who played what in order, who took it, what it cost and why each card
## was legal. Read-only. Reading it changes nothing.
##
## Everything in it was seen by the whole table: four cards played face
## up. The rule reason of a play is [method HeartsRules.played_reason]: it
## is worked out from the card, the suit led, whether the trick is the
## hand's first and whether hearts were open, and from no hand. Two deals
## that differ only in unseen cards give the same view. A bot's own reason
## for its card rests on its hand, so [member decisions] is filled only
## when every hand is face up.

## The trick's number in its hand, from 1.
var number: int:
	get:
		return _number

var hand_id: StringName:
	get:
		return _hand_id

var result: TrickResult:
	get:
		return _result

## The four plays in the order they were made.
var plays: Array[TrickPlay]:
	get:
		return _result.plays

var winner: Hearts.Seat:
	get:
		return _result.winner

var winning_card: PlayingCard:
	get:
		return _result.winning_card

var led_suit: PlayingCard.Suit:
	get:
		return _result.led_suit

var penalty_cards: Array[PlayingCard]:
	get:
		return _result.penalty_cards

## What the trick cost its winner.
var points: int:
	get:
		return _result.points

## Why each play was legal, in play order.
var rule_reasons: Array[Hearts.RuleReason]:
	get:
		return _rule_reasons.duplicate()

## What each bot said it was doing, in play order, with null for the
## learner. Empty when the hands are concealed.
var decisions: Array[PlayDecision]:
	get:
		return _decisions.duplicate()

## "James wins the trick with the ace of clubs. ..." as the table said it.
var summary: String:
	get:
		return HeartsRuleText.trick_summary(_result)

var _number: int
var _hand_id: StringName
var _result: TrickResult
var _rule_reasons: Array[Hearts.RuleReason] = []
var _decisions: Array[PlayDecision] = []


func _init(
	trick_hand: StringName,
	trick_number: int,
	settled: TrickResult,
	reasons: Array[Hearts.RuleReason],
	bot_decisions: Array[PlayDecision]
) -> void:
	_hand_id = trick_hand
	_number = trick_number
	_result = settled
	_rule_reasons = reasons.duplicate()
	_decisions = bot_decisions.duplicate()


## Every field as one line, for comparing two views.
func fingerprint() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for index: int in range(_result.plays.size()):
		var play: TrickPlay = _result.plays[index]
		var why: String = String(Hearts.rule_reason_key(_rule_reasons[index]))
		var said: String = ""
		if index < _decisions.size() and _decisions[index] != null:
			said = String(Hearts.strategy_reason_key(_decisions[index].reason))
		parts.append("%d:%s:%s:%s" % [play.seat, play.card.id, why, said])
	return (
		"%s/trick%d %s winner=%d points=%d"
		% [_hand_id, _number, " ".join(parts), _result.winner, _result.points]
	)
