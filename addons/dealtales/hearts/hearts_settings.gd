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
const PASS_COUNT: StringName = &"pass_count"
const TIES: StringName = &"ties"
const TARGET_SCORE: StringName = &"target_score"


## Every setting in display order. A fresh list each call.
static func catalog() -> Array[HeartsSetting]:
	var points: int = HeartsPolicies.MAX_POINTS
	var settings: Array[HeartsSetting] = [
		_choice(PASS_CYCLE, Hearts.RuleId.PASSING, 1, HeartsPolicies.PassCycle),
		HeartsSetting.new(PASS_COUNT, Hearts.RuleId.PASSING, 3).ranging(0, 3),
		_choice(OPENING_LEAD, Hearts.RuleId.OPENING_LEAD, 1, HeartsPolicies.OpeningLead),
		_choice(FIRST_TRICK, Hearts.RuleId.FIRST_TRICK, 1, HeartsPolicies.FirstTrick),
		_choice(HEARTS_BREAKING, Hearts.RuleId.BREAKING_HEARTS, 1, HeartsPolicies.HeartsBreaking),
		HeartsSetting.new(HEART_POINTS, Hearts.RuleId.PENALTIES, 1).ranging(0, points),
		HeartsSetting.new(QUEEN_POINTS, Hearts.RuleId.PENALTIES, 13).ranging(0, points),
		_choice(MOON, Hearts.RuleId.SHOOTING_THE_MOON, 1, HeartsPolicies.Moon),
		HeartsSetting.new(TARGET_SCORE, Hearts.RuleId.MATCH_END, 100).ranging(
			HeartsPolicies.MIN_TARGET, HeartsPolicies.MAX_TARGET
		),
		_choice(TIES, Hearts.RuleId.TIES, 1, HeartsPolicies.Ties),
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


static func _choice(
	setting_id: StringName, rule: Hearts.RuleId, default_value: int, options: Dictionary
) -> HeartsSetting:
	return HeartsSetting.new(setting_id, rule, default_value).choosing(options)
