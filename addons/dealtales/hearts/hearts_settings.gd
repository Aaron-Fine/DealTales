# SPDX-License-Identifier: MPL-2.0
class_name HeartsSettings
extends RefCounted
## The settings of a complete Hearts convention, for a chooser.
##
## One entry per choice a host may make, with its allowed values and the
## value the shipped ruleset uses. A setting with one allowed value is still
## listed, so the active rules can be shown in full.

const HEART_POINTS: StringName = &"heart_points"
const QUEEN_POINTS: StringName = &"queen_of_spades_points"
const OPENING_LEAD: StringName = &"opening_lead"
const FIRST_TRICK: StringName = &"first_trick"
const HEARTS_BREAKING: StringName = &"hearts_breaking"
const MOON: StringName = &"moon"
const PASS_CYCLE: StringName = &"pass_cycle"
const TIES: StringName = &"ties"
const TARGET_SCORE: StringName = &"target_score"

## The allowed values of each choice under their stable IDs, in display
## order. The IDs are written out, so renaming an enum member cannot change
## a saved or logged setting.
const PASS_CYCLES: Dictionary[StringName, int] = {
	&"left_right_across_hold": HeartsPolicies.PassCycle.LEFT_RIGHT_ACROSS_HOLD,
	&"left_right_across": HeartsPolicies.PassCycle.LEFT_RIGHT_ACROSS,
	&"always_left": HeartsPolicies.PassCycle.ALWAYS_LEFT,
	&"none": HeartsPolicies.PassCycle.NONE,
}
const OPENING_LEADS: Dictionary[StringName, int] = {
	&"two_of_clubs": HeartsPolicies.OpeningLead.TWO_OF_CLUBS,
}
const FIRST_TRICKS: Dictionary[StringName, int] = {
	&"no_penalty_cards": HeartsPolicies.FirstTrick.NO_PENALTY_CARDS,
	&"any_card": HeartsPolicies.FirstTrick.ANY_CARD,
}
const HEARTS_BREAKINGS: Dictionary[StringName, int] = {
	&"heart_played": HeartsPolicies.HeartsBreaking.HEART_PLAYED,
	&"heart_or_queen_played": HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED,
	&"queen_spared": HeartsPolicies.HeartsBreaking.QUEEN_SPARED,
	&"any_time": HeartsPolicies.HeartsBreaking.ANY_TIME,
}
const MOONS: Dictionary[StringName, int] = {
	&"add_to_others": HeartsPolicies.Moon.ADD_TO_OTHERS,
	&"subtract_from_shooter": HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER,
}
const TIE_RULES: Dictionary[StringName, int] = {
	&"shared": HeartsPolicies.Ties.SHARED,
	&"play_on": HeartsPolicies.Ties.PLAY_ON,
}


## Every setting in display order. A fresh list each call. Any value a
## setting accepts may be combined with any value of the others. How many
## cards are passed is not here: it follows from the pass cycle.
static func catalog() -> Array[HeartsSetting]:
	var points: int = HeartsPolicies.MAX_POINTS
	var settings: Array[HeartsSetting] = [
		_choice(PASS_CYCLE, Hearts.RuleId.PASSING, PASS_CYCLES),
		_choice(OPENING_LEAD, Hearts.RuleId.OPENING_LEAD, OPENING_LEADS),
		_choice(FIRST_TRICK, Hearts.RuleId.FIRST_TRICK, FIRST_TRICKS),
		_choice(HEARTS_BREAKING, Hearts.RuleId.BREAKING_HEARTS, HEARTS_BREAKINGS),
		HeartsSetting.new(HEART_POINTS, Hearts.RuleId.PENALTIES, 1).ranging(0, points),
		HeartsSetting.new(QUEEN_POINTS, Hearts.RuleId.PENALTIES, 13).ranging(0, points),
		_choice(MOON, Hearts.RuleId.SHOOTING_THE_MOON, MOONS),
		HeartsSetting.new(TARGET_SCORE, Hearts.RuleId.MATCH_END, 100).ranging(
			HeartsPolicies.MIN_TARGET, HeartsPolicies.MAX_TARGET
		),
		_choice(TIES, Hearts.RuleId.TIES, TIE_RULES),
	]
	return settings


## The setting with the given ID, or null.
static func find(setting_id: StringName) -> HeartsSetting:
	for setting: HeartsSetting in catalog():
		if setting.id == setting_id:
			return setting
	return null


## A ruleset a host may edit, holding the default of every setting.
static func default_ruleset() -> HeartsRuleset:
	var ruleset: HeartsRuleset = HeartsRuleset.new()
	ruleset.ruleset_id = HeartsRuleset.STANDARD_ID
	ruleset.revision = HeartsRuleset.SUPPORTED_REVISIONS[0]
	for setting: HeartsSetting in catalog():
		setting.apply(ruleset, setting.default_value)
	return ruleset


## A choice whose default is its first option.
static func _choice(
	setting_id: StringName, rule: Hearts.RuleId, options: Dictionary[StringName, int]
) -> HeartsSetting:
	var first: int = options.values()[0]
	return HeartsSetting.new(setting_id, rule, first).choosing(options)
