# SPDX-License-Identifier: MPL-2.0
class_name HeartsStrategy
extends RefCounted
## An ordered list of rules. The first rule that applies supplies the card
## and the reason together.
##
## The order is fixed: a forced play, then the seat's tactic, then the
## lowest legal card.

var _rules: Array[StrategyRule] = []


func _init(ordered_rules: Array[StrategyRule]) -> void:
	_rules = ordered_rules.duplicate()


static func for_seat(seat: Hearts.Seat) -> HeartsStrategy:
	var ordered: Array[StrategyRule] = [ForcedPlayRule.new()]
	match seat:
		Hearts.Seat.WILLIAM:
			ordered.append(CreateVoidRule.new())
		Hearts.Seat.EMILY:
			ordered.append(PreserveLowRule.new())
		Hearts.Seat.JAMES:
			ordered.append(DiscardQueenRule.new())
	ordered.append(LowestLegalRule.new())
	return HeartsStrategy.new(ordered)


## The one strategy every bot plays in a full hand: a forced play, shed the
## queen and then hearts and then high cards when void, duck when
## following, take a harmless trick when last, keep the queen back, else
## the lowest legal card.
static func for_full_hand() -> HeartsStrategy:
	var ordered: Array[StrategyRule] = [
		ForcedPlayRule.new(),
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
