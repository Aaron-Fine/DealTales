# SPDX-License-Identifier: MPL-2.0
class_name StrategyProfile
extends RefCounted
## The three named ways a seat can play. Each is an ordered list of rules
## over a [SeatObservation] and nothing else, so every profile is
## deterministic and none can see another hand.
##
## [br]- CASUAL follows simple rules. It ducks when it can and sheds the
## queen, hearts and high cards when void. It is the v0.2 bot unchanged.
## [br]- POSITIONAL plans. It passes a short suit away, leads toward a void,
## keeps low cards, drops the queen under a higher spade and wins a trick
## that costs nothing when it plays last. It notices a seat that has taken
## every point and stands in its way.
## [br]- CARD_TRACKING adds what was played: who failed to follow which
## suit, whether the queen is still out and which cards of a suit remain.
## Its memory is a [CardMemory], built from the public history alone.
##
## A profile always answers with a legal card: every rule chooses among
## [method SeatObservation.allowed_cards]. The first rule of each list is
## [ForcedPlayRule], so a forced play is reported as forced and no tactic is
## invented for it.

enum Kind { CASUAL = 1, POSITIONAL = 2, CARD_TRACKING = 3 }

const KEYS: Dictionary[Kind, StringName] = {
	Kind.CASUAL: &"casual",
	Kind.POSITIONAL: &"positional",
	Kind.CARD_TRACKING: &"card_tracking",
}


static func kinds() -> Array[Kind]:
	return [Kind.CASUAL, Kind.POSITIONAL, Kind.CARD_TRACKING]


static func is_kind(value: int) -> bool:
	return value >= Kind.CASUAL and value <= Kind.CARD_TRACKING


static func key(kind: Kind) -> StringName:
	return KEYS[kind]


## The ordered play rules of a profile.
static func strategy(kind: Kind) -> HeartsStrategy:
	match kind:
		Kind.POSITIONAL:
			return HeartsStrategy.new(_positional_rules())
		Kind.CARD_TRACKING:
			return HeartsStrategy.new(_tracking_rules())
	return HeartsStrategy.for_full_hand()


## What a seat of this profile passes. No card has been played when seats
## pass, so the card tracker has nothing to remember yet and passes as the
## positional profile does.
static func choose_pass(kind: Kind, observation: SeatObservation, count: int) -> PassDecision:
	if kind == Kind.CASUAL:
		return PassStrategy.choose(observation, count)
	return PositionalPass.choose(observation, count)


static func _positional_rules() -> Array[StrategyRule]:
	var ordered: Array[StrategyRule] = [
		ForcedPlayRule.new(),
		StopMoonRule.new(),
		DiscardQueenRule.new(),
		VoidByDiscardRule.new(),
		DiscardHeartRule.new(),
		DiscardHighRule.new(),
		UnloadQueenRule.new(),
		FreeFirstTrickRule.new(),
		LastSeatSafeRule.new(),
		SpendHighRule.new(),
		PreserveLowRule.new(),
		DuckRule.new(),
		CreateVoidRule.new(),
		ShortenSuitRule.new(),
		KeepQueenRule.new(),
		LowestLegalRule.new(),
	]
	return ordered


static func _tracking_rules() -> Array[StrategyRule]:
	var ordered: Array[StrategyRule] = [
		ForcedPlayRule.new(),
		StopMoonRule.new(),
		DiscardQueenRule.new(),
		ShedHighSpadeRule.new(),
		VoidByDiscardRule.new(),
		DiscardHeartRule.new(),
		DiscardHighRule.new(),
		UnloadQueenRule.new(),
		FreeFirstTrickRule.new(),
		LastSeatSafeRule.new(),
		SpendHighRule.new(),
		PreserveLowRule.new(),
		DuckRule.new(),
		FlushQueenRule.new(),
		SafeLowLeadRule.new(),
		AvoidShownVoidRule.new(),
		CreateVoidRule.new(),
		KeepQueenRule.new(),
		LowestLegalRule.new(),
	]
	return ordered
