# SPDX-License-Identifier: MPL-2.0
class_name HandAdvice
extends RefCounted
## What the card tracker, Emily's way of playing, would do with the
## learner's own cards. It is worked out from the learner's ordinary
## observation in both visibility modes, so it can never tell of a card the
## learner could not know about. It is a preference with its reason, not
## the best play.

var cards: Array[PlayingCard]:
	get:
		return _cards.duplicate()

## The reason in words, addressed to the learner.
var text: String:
	get:
		return _text

var _cards: Array[PlayingCard] = []
var _text: String


func _init(chosen: Array[PlayingCard], why: String) -> void:
	_cards = chosen.duplicate()
	_text = why


static func for_play(seen: SeatObservation) -> HandAdvice:
	var kind: StrategyProfile.Kind = StrategyProfile.Kind.CARD_TRACKING
	var decision: PlayDecision = StrategyProfile.strategy(kind).choose(seen)
	var chosen: Array[PlayingCard] = [decision.card]
	return HandAdvice.new(chosen, HeartsReasonText.play_text(decision, seen))


static func for_pass(
	seen: SeatObservation, direction: Hearts.PassDirection, count: int
) -> HandAdvice:
	var kind: StrategyProfile.Kind = StrategyProfile.Kind.CARD_TRACKING
	var decision: PassDecision = StrategyProfile.choose_pass(kind, seen, count)
	var target: Hearts.Seat = Hearts.pass_target(decision.seat, direction)
	return HandAdvice.new(decision.cards, HeartsReasonText.pass_text(decision, target))
