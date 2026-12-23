# SPDX-License-Identifier: MPL-2.0
class_name ReasonCatalogue
extends RefCounted
## Every [enum Hearts.RuleReason] and [enum Hearts.StrategyReason] with the
## concept it teaches. The planner reads it to decide what is worth saying
## and [HeartsReasonText] words each strategy reason from typed evidence, so
## a table works with no authored line at all.
##
## A rule reason and a strategy reason never share an entry. Permission
## comes from the first and preference from the second.

const RULE_CONCEPTS: Dictionary[Hearts.RuleReason, StringName] = {
	Hearts.RuleReason.OPEN_LEAD: TeachingConcept.FOLLOW_SUIT,
	Hearts.RuleReason.FOLLOWS_SUIT: TeachingConcept.FOLLOW_SUIT,
	Hearts.RuleReason.MUST_FOLLOW: TeachingConcept.FOLLOW_SUIT,
	Hearts.RuleReason.VOID_IN_LED_SUIT: TeachingConcept.VOID_DISCARD,
	Hearts.RuleReason.HIGHEST_LED: TeachingConcept.TRICK_WINNER,
	Hearts.RuleReason.PENALTY_TOTAL: TeachingConcept.PENALTIES,
	Hearts.RuleReason.NOT_YOUR_TURN: TeachingConcept.TURN_ORDER,
	Hearts.RuleReason.NOT_IN_HAND: TeachingConcept.TURN_ORDER,
	Hearts.RuleReason.MUST_LEAD_TWO_OF_CLUBS: TeachingConcept.OPENING_LEAD,
	Hearts.RuleReason.LEADS_TWO_OF_CLUBS: TeachingConcept.OPENING_LEAD,
	Hearts.RuleReason.NO_PENALTY_ON_FIRST_TRICK: TeachingConcept.FIRST_TRICK,
	Hearts.RuleReason.ONLY_PENALTY_CARDS: TeachingConcept.FIRST_TRICK,
	Hearts.RuleReason.HEARTS_NOT_BROKEN: TeachingConcept.BREAKING_HEARTS,
	Hearts.RuleReason.ONLY_HEARTS_TO_LEAD: TeachingConcept.BREAKING_HEARTS,
	Hearts.RuleReason.PASS_ACCEPTED: TeachingConcept.PASSING,
	Hearts.RuleReason.PASS_WRONG_COUNT: TeachingConcept.PASSING,
	Hearts.RuleReason.PASS_REPEATS_CARD: TeachingConcept.PASSING,
	Hearts.RuleReason.PASS_NOT_OPEN: TeachingConcept.PASSING,
	Hearts.RuleReason.OPEN_LEAD_NOT_HEARTS: TeachingConcept.BREAKING_HEARTS,
	Hearts.RuleReason.HEARTS_OR_QUEEN_NOT_PLAYED: TeachingConcept.BREAKING_HEARTS,
}

static var _entries: Array[ReasonEntry] = []


## Every entry: the rule reasons in enum order, then the strategy reasons.
static func entries() -> Array[ReasonEntry]:
	if _entries.is_empty():
		_build()
	return _entries.duplicate()


static func rule(reason: Hearts.RuleReason) -> ReasonEntry:
	for entry: ReasonEntry in entries():
		if not entry.is_strategy() and entry.rule_reason == reason:
			return entry
	return null


static func strategy(reason: Hearts.StrategyReason) -> ReasonEntry:
	for entry: ReasonEntry in entries():
		if entry.is_strategy() and entry.strategy_reason == reason:
			return entry
	return null


static func _build() -> void:
	for reason: Hearts.RuleReason in RULE_CONCEPTS:
		_entries.append(ReasonEntry.for_rule(reason, RULE_CONCEPTS[reason]))
	var ruled: ReasonEntry.Ground = ReasonEntry.Ground.RULE
	var seen: ReasonEntry.Ground = ReasonEntry.Ground.OBSERVATION
	var deduced: ReasonEntry.Ground = ReasonEntry.Ground.DEDUCTION
	var wanted: ReasonEntry.Ground = ReasonEntry.Ground.PREFERENCE
	var silent: ReasonEntry.Voice = ReasonEntry.Voice.SILENT
	var routine: ReasonEntry.Voice = ReasonEntry.Voice.ROUTINE
	var notable: ReasonEntry.Voice = ReasonEntry.Voice.NOTABLE
	var reasons: Dictionary[Hearts.StrategyReason, ReasonEntry] = {}
	_add(reasons, Hearts.StrategyReason.FORCED_PLAY, TeachingConcept.FORCED_PLAY, silent, [ruled])
	_add(
		reasons,
		Hearts.StrategyReason.CREATE_VOID,
		TeachingConcept.VOID_PLAN,
		notable,
		[seen, ruled, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.PRESERVE_LOW,
		TeachingConcept.PRESERVE_LOW,
		routine,
		[seen, ruled, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.DISCARD_QUEEN,
		TeachingConcept.QUEEN_PROTECTION,
		notable,
		[seen, ruled, wanted]
	)
	_add(reasons, Hearts.StrategyReason.LOWEST_LEGAL, TeachingConcept.DUCKING, silent, [seen])
	_add(
		reasons,
		Hearts.StrategyReason.DISCARD_HEART,
		TeachingConcept.VOID_DISCARD,
		routine,
		[seen, ruled, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.DISCARD_HIGH,
		TeachingConcept.VOID_DISCARD,
		routine,
		[seen, ruled, wanted]
	)
	_add(reasons, Hearts.StrategyReason.DUCK_UNDER, TeachingConcept.DUCKING, routine, [seen, ruled])
	_add(
		reasons,
		Hearts.StrategyReason.TAKE_SAFE_TRICK,
		TeachingConcept.SAFE_TRICK,
		routine,
		[seen, ruled]
	)
	_add(
		reasons,
		Hearts.StrategyReason.KEEP_QUEEN,
		TeachingConcept.QUEEN_PROTECTION,
		routine,
		[seen, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.PASS_DANGER,
		TeachingConcept.PASS_DANGER,
		routine,
		[seen, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.PASS_SHORT_SUIT,
		TeachingConcept.VOID_PLAN,
		notable,
		[seen, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.UNLOAD_QUEEN,
		TeachingConcept.QUEEN_PROTECTION,
		notable,
		[seen, ruled]
	)
	_add(
		reasons,
		Hearts.StrategyReason.SHORTEN_SUIT,
		TeachingConcept.VOID_PLAN,
		notable,
		[seen, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.FLUSH_QUEEN,
		TeachingConcept.QUEEN_PROTECTION,
		notable,
		[deduced, seen, ruled]
	)
	_add(
		reasons,
		Hearts.StrategyReason.SHED_HIGH_SPADE,
		TeachingConcept.QUEEN_PROTECTION,
		notable,
		[deduced, seen, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.AVOID_SHOWN_VOID,
		TeachingConcept.CARD_TRACKING,
		notable,
		[deduced, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.SAFE_LOW_LEAD,
		TeachingConcept.CARD_TRACKING,
		notable,
		[deduced, ruled]
	)
	_add(
		reasons,
		Hearts.StrategyReason.OPENING_CLUB,
		TeachingConcept.FIRST_TRICK,
		routine,
		[seen, ruled, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.COSTLY_WIN,
		TeachingConcept.PRESERVE_LOW,
		notable,
		[seen, ruled, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.AVOID_HIGH_SPADE,
		TeachingConcept.QUEEN_PROTECTION,
		routine,
		[seen, deduced, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.BLOCK_MOON,
		TeachingConcept.MOON,
		notable,
		[seen, deduced, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.PAY_TO_STOP,
		TeachingConcept.MOON,
		notable,
		[seen, deduced, wanted]
	)
	_add(
		reasons,
		Hearts.StrategyReason.KEEP_STOPPER,
		TeachingConcept.MOON,
		notable,
		[seen, deduced, wanted]
	)
	for attack: Hearts.StrategyReason in [
		Hearts.StrategyReason.TRY_MOON,
		Hearts.StrategyReason.KEEP_CONTROL,
		Hearts.StrategyReason.ABANDON_MOON,
	]:
		_add(reasons, attack, TeachingConcept.MOON, notable, [seen, deduced, wanted])
	for reason: Hearts.StrategyReason in Hearts.STRATEGY_REASON_KEYS:
		if reasons.has(reason):
			_entries.append(reasons[reason])


static func _add(
	reasons: Dictionary[Hearts.StrategyReason, ReasonEntry],
	reason: Hearts.StrategyReason,
	concept: StringName,
	voice: ReasonEntry.Voice,
	bases: Array[ReasonEntry.Ground]
) -> void:
	reasons[reason] = ReasonEntry.for_strategy(reason, concept, voice, bases)
