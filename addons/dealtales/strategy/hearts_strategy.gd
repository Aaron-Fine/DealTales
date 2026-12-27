# SPDX-License-Identifier: MPL-2.0
class_name HeartsStrategy
extends RefCounted
## An ordered list of rules. The first rule that applies supplies the card
## and the reason together.

var _rules: Array[StrategyRule] = []


func _init(ordered_rules: Array[StrategyRule]) -> void:
	_rules = ordered_rules.duplicate()


## How the other three play the first lesson, whoever sits where: a forced
## play, a singleton to lead, the queen and then a heart to discard, a card
## that loses with a lower one kept, else the lowest.
static func for_lesson() -> HeartsStrategy:
	var ordered: Array[StrategyRule] = [
		ForcedPlayRule.new(),
		CreateVoidRule.new(),
		DiscardQueenRule.new(),
		DiscardHeartRule.new(),
		DiscardHighRule.new(),
		PreserveLowRule.new(),
		DuckRule.new(),
		KeepQueenRule.new(),
		LowestLegalRule.new(),
	]
	return HeartsStrategy.new(ordered)


## The one strategy every bot plays in a full hand: a forced play, shed the
## queen and then hearts and then high cards when void, duck when
## following, take a harmless trick when last, keep the queen back, else
## the lowest legal card.
static func for_full_hand() -> HeartsStrategy:
	var ordered: Array[StrategyRule] = [
		ForcedPlayRule.new(),
		ChaseMoonRule.new(),
		DiscardQueenRule.new(),
		DiscardHeartRule.new(),
		DiscardHighRule.new(),
		DuckRule.new(),
		TakeSafeTrickRule.new(),
		KeepQueenRule.new(),
		LowestLegalRule.new(),
	]
	return HeartsStrategy.new(ordered)


## Returns null only when the seat has no legal card, which a valid
## position never produces.
func choose(observation: SeatObservation) -> PlayDecision:
	for rule: StrategyRule in _rules:
		var decision: PlayDecision = rule.decide(observation)
		if decision != null:
			return decision
	return null
