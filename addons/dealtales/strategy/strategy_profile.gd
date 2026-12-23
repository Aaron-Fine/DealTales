# SPDX-License-Identifier: MPL-2.0
class_name StrategyProfile
extends RefCounted
## The four named ways a seat can play. Each is an ordered list of rules
## over a [SeatObservation] and nothing else, so every profile is
## deterministic and none can see another hand.
##
## [br]- CASUAL follows simple rules. It ducks when it can and sheds the
## queen, hearts and high cards when void. It is the v0.2 bot unchanged.
## [br]- POSITIONAL plans. It passes a short suit away, leads toward a void,
## keeps low cards, drops the queen under a higher spade and wins a trick
## that costs nothing when it plays last.
## [br]- CARD_TRACKING adds what was played: who failed to follow which
## suit, whether the queen is still out and which cards of a suit remain.
## Its memory is a [CardMemory], built from public history alone.
## [br]- STRATEGIST adds shooting and moon defence to card tracking.
##
## A profile always answers with a legal card: every rule chooses among
## [method SeatObservation.allowed_cards]. The first rule of each list is
## [ForcedPlayRule], so a forced play is reported as forced and no tactic is
## invented for it.

enum Kind { CASUAL = 1, POSITIONAL = 2, CARD_TRACKING = 3, STRATEGIST = 4 }

const KEYS: Dictionary[Kind, StringName] = {
	Kind.CASUAL: &"casual",
	Kind.POSITIONAL: &"positional",
	Kind.CARD_TRACKING: &"card_tracking",
	Kind.STRATEGIST: &"strategist",
}


static func kinds() -> Array[Kind]:
	return [Kind.CASUAL, Kind.POSITIONAL, Kind.CARD_TRACKING, Kind.STRATEGIST]


static func is_kind(value: int) -> bool:
	return value >= Kind.CASUAL and value <= Kind.STRATEGIST


static func key(kind: Kind) -> StringName:
	return KEYS[kind]


## The ordered play rules of a profile.
static func strategy(kind: Kind) -> HeartsStrategy:
	if kind == Kind.CASUAL:
		return HeartsStrategy.for_full_hand()
	if kind == Kind.STRATEGIST:
		return HeartsStrategy.new(strategist_rules())
	return HeartsStrategy.new(_teacher_rules(kind == Kind.CARD_TRACKING))


## Each teacher uses its own test for spade protection.
static func choose_pass(kind: Kind, observation: SeatObservation, count: int) -> PassDecision:
	if kind == Kind.CASUAL:
		return PassStrategy.choose(observation, count)
	if kind == Kind.POSITIONAL:
		return PositionalPass.choose_by_length(observation, count)
	if kind == Kind.STRATEGIST:
		var attack: PassDecision = MoonPlan.evaluate(observation).exchange(observation, count)
		if attack != null:
			return attack
	return PositionalPass.choose(observation, count)


# Forced plays, then prevent completion before any discard or unload.
# Take a payable trick before saving a stopper, then fall back to tracking.
static func strategist_rules() -> Array[StrategyRule]:
	var rules: Array[StrategyRule] = _teacher_rules(true)
	var ordered: Array[StrategyRule] = [
		rules.pop_front(), BlockMoonRule.new(), PayToStopRule.new(), KeepStopperRule.new()
	]
	ordered.append_array(rules)
	ordered.insert(1, ShootMoonRule.new(HeartsStrategy.new(ordered)))
	return ordered


static func _teacher_rules(tracking: bool) -> Array[StrategyRule]:
	var ordered: Array[StrategyRule] = [ForcedPlayRule.new(), DiscardQueenRule.new()]
	if tracking:
		ordered.append(ShedHighSpadeRule.new())
	(
		ordered
		. append_array(
			[
				VoidByDiscardRule.new(),
				DiscardHeartRule.new(),
				DiscardHighRule.new(),
				UnloadQueenRule.new(),
				OpeningClub.new(),
				CostlyWin.new(),
				LastSeatSafeRule.new(),
				PreserveLowRule.new(),
				DuckRule.new(),
				AvoidHighSpade.new(HeartsStrategy.new(lead_rules(tracking))),
			]
		)
	)
	return ordered


static func lead_rules(tracking: bool) -> Array[StrategyRule]:
	var leads: Array[StrategyRule] = []
	if tracking:
		leads.append_array([FlushQueenRule.new(), SafeLowLeadRule.new(), AvoidShownVoidRule.new()])
	leads.append(CreateVoidRule.new())
	if not tracking:
		leads.append(ShortenSuitRule.new())
	leads.append_array([KeepQueenRule.new(), LowestLegalRule.new()])
	return leads


class OpeningClub:
	extends StrategyRule

	func decide(seen: SeatObservation) -> PlayDecision:
		if (
			not seen.has_lead()
			or seen.led_suit() != PlayingCard.Suit.CLUBS
			or seen.is_void_in_led_suit()
		):
			return null
		if (
			seen.knowledge == null
			or not seen.knowledge.opening_trick
			or seen.rule_snapshot == null
			or seen.rule_snapshot.policies.first_trick != HeartsPolicies.FirstTrick.NO_PENALTY_CARDS
		):
			return null
		var card: PlayingCard = highest(seen.allowed_cards())
		return PlayDecision.new(seen.seat, card, Hearts.StrategyReason.OPENING_CLUB, [card])


class CostlyWin:
	extends StrategyRule

	func decide(seen: SeatObservation) -> PlayDecision:
		if (
			seen.trick.size() != Hearts.SEAT_COUNT - 1
			or seen.is_void_in_led_suit()
			or seen.rule_snapshot == null
		):
			return null
		var points: int = 0
		for play: TrickPlay in seen.trick:
			points += seen.rule_snapshot.penalty_for(play.card)
		if points <= 0:
			return null
		var winner: PlayingCard = seen.current_winner().card
		var candidates: Array[PlayingCard] = []
		for card: PlayingCard in seen.allowed_cards():
			if card.rank < winner.rank:
				return null
			if not card.is_queen_of_spades():
				candidates.append(card)
		if candidates.is_empty():
			return null
		var chosen: PlayingCard = highest(candidates)
		return PlayDecision.new(
			seen.seat, chosen, Hearts.StrategyReason.COSTLY_WIN, [winner, chosen]
		)


class AvoidHighSpade:
	extends StrategyRule

	var _fallback: HeartsStrategy

	func _init(fallback: HeartsStrategy) -> void:
		_fallback = fallback

	func decide(seen: SeatObservation) -> PlayDecision:
		var plan: PlayDecision = _fallback.choose(seen)
		var high: PlayingCard = plan.card
		if (
			seen.has_lead()
			or high.suit != PlayingCard.Suit.SPADES
			or high.rank <= PlayingCard.Rank.QUEEN
			or seen.count_in_suit(high.suit) != 1
			or seen.rule_snapshot == null
			or seen.rule_snapshot.queen_of_spades_points <= 0
			or not CardMemory.from_observation(seen).queen_is_out()
		):
			return plan
		var options: Array[RuleResult] = seen.options
		for option: RuleResult in options:
			if option.card == high:
				options.erase(option)
				break
		var remaining: SeatObservation = (
			SeatObservation
			. new(seen.seat, seen.hand, seen.trick, options, seen.rule_snapshot)
			. with_knowledge(seen.knowledge)
			. with_match(seen.totals, seen.target, seen.hands_remaining)
		)
		var alternative: PlayDecision = _fallback.choose(remaining)
		if alternative.reason != Hearts.StrategyReason.LOWEST_LEGAL:
			return alternative
		return PlayDecision.new(
			seen.seat,
			alternative.card,
			Hearts.StrategyReason.AVOID_HIGH_SPADE,
			[high, alternative.card]
		)
