# SPDX-License-Identifier: MPL-2.0
class_name HeartsSettingsText
extends RefCounted
## Factual wording for the settings of [HeartsSettings] and for the rules a
## session plays under. Adapters and tests share these strings. Like
## [HeartsRuleText], nothing here is character dialogue.

const LABELS: Dictionary[StringName, String] = {
	HeartsSettings.PASS_CYCLE: "Passing",
	HeartsSettings.OPENING_LEAD: "Opening lead",
	HeartsSettings.FIRST_TRICK: "First trick",
	HeartsSettings.HEARTS_BREAKING: "Leading hearts",
	HeartsSettings.HEART_POINTS: "Points for a heart",
	HeartsSettings.QUEEN_POINTS: "Points for the queen of spades",
	HeartsSettings.MOON: "Shooting the moon",
	HeartsSettings.TARGET_SCORE: "Target score",
	HeartsSettings.TIES: "Ties",
}

const DESCRIPTIONS: Dictionary[StringName, String] = {
	HeartsSettings.PASS_CYCLE: "Who each seat passes cards to before play.",
	HeartsSettings.OPENING_LEAD: "Which card starts the hand.",
	HeartsSettings.FIRST_TRICK:
	"Whether hearts and the queen of spades may fall on the first trick.",
	HeartsSettings.HEARTS_BREAKING: "When a heart may be led.",
	HeartsSettings.HEART_POINTS: "What each heart costs the seat that takes it.",
	HeartsSettings.QUEEN_POINTS: "What the queen of spades costs the seat that takes her.",
	HeartsSettings.MOON: "What happens when one seat takes every heart and the queen of spades.",
	HeartsSettings.TARGET_SCORE: "A match played to a target ends once a seat reaches it.",
	HeartsSettings.TIES: "What happens when seats finish level on the lowest score.",
}

## Keyed by setting ID, a slash and the option ID.
const OPTION_LABELS: Dictionary[String, String] = {
	"pass_cycle/left_right_across_hold": "Left, right, across, then no pass",
	"pass_cycle/left_right_across": "Left, right, across, and again",
	"pass_cycle/always_left": "Always to the left",
	"pass_cycle/none": "No passing",
	"opening_lead/two_of_clubs": "The two of clubs leads",
	"first_trick/no_penalty_cards": "No hearts or queen of spades, unless nothing else is held",
	"first_trick/any_card": "Any card may be played",
	"hearts_breaking/heart_played": "After a heart has been played",
	"hearts_breaking/heart_or_queen_played": "After a heart or the queen of spades has been played",
	"hearts_breaking/queen_spared": "After a heart, or with only hearts and the queen of spades",
	"hearts_breaking/any_time": "At any time",
	"moon/add_to_others": "Every other seat scores the hand's total",
	"moon/subtract_from_shooter": "The shooter's score drops by the hand's total",
	"ties/shared": "Seats level on the lowest score share the result",
	"ties/play_on": "A match to a target plays on until one seat is lowest",
}

const ERROR_TEXTS: Dictionary[Hearts.SetupError, String] = {
	Hearts.SetupError.POLICY_UNSET: "%s has no value.",
	Hearts.SetupError.POLICY_UNKNOWN: "%s has a value this version does not know.",
	Hearts.SetupError.SETTING_OUT_OF_RANGE: "%s is outside its allowed range.",
	Hearts.SetupError.NEGATIVE_POINTS: "%s may not be negative.",
	Hearts.SetupError.ENDLESS_MATCH:
	"%s can never be reached while hearts and the queen of spades cost nothing. Change %s.",
}


static func label(setting: HeartsSetting) -> String:
	return LABELS[setting.id]


static func description(setting: HeartsSetting) -> String:
	return DESCRIPTIONS[setting.id]


## The label of one allowed value of a CHOICE setting.
static func option_label(setting: HeartsSetting, value: int) -> String:
	var key: String = "%s/%s" % [setting.id, setting.option_id(value)]
	return OPTION_LABELS[key] if OPTION_LABELS.has(key) else ""


## The value in words: an option label, or the number.
static func value_text(setting: HeartsSetting, value: int) -> String:
	return option_label(setting, value) if setting.is_choice() else str(value)


## One line per setting, in catalog order: "Passing: Left, right, across,
## then no pass". Built from the session's snapshot, never from an asset.
static func summary(rules: HeartsRulesSnapshot) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for setting: HeartsSetting in HeartsSettings.catalog():
		var value: int = value_in_snapshot(setting, rules)
		lines.append("%s: %s" % [label(setting), value_text(setting, value)])
	return lines


## The summary as stable keys: "pass_cycle=left_right_across_hold". For
## logs, tests and a later saved snapshot.
static func summary_keys(rules: HeartsRulesSnapshot) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for setting: HeartsSetting in HeartsSettings.catalog():
		var value: int = value_in_snapshot(setting, rules)
		var shown: String = String(setting.option_id(value)) if setting.is_choice() else str(value)
		lines.append("%s=%s" % [setting.id, shown])
	return lines


static func value_in_snapshot(setting: HeartsSetting, rules: HeartsRulesSnapshot) -> int:
	if setting.id == HeartsSettings.HEART_POINTS:
		return rules.heart_points
	if setting.id == HeartsSettings.QUEEN_POINTS:
		return rules.queen_of_spades_points
	var value: int = rules.policies.get(setting.id)
	return value


## Why a setup was refused, naming the settings involved.
static func issue_text(issue: SetupIssue) -> String:
	if not ERROR_TEXTS.has(issue.error) or issue.setting == &"":
		return "Setup refused: %s." % str(Hearts.SetupError.find_key(issue.error)).to_lower()
	var named: Array[String] = [_setting_name(issue.setting)]
	if issue.is_conflict():
		named.append(_setting_name(issue.conflicts_with).to_lower())
	return ERROR_TEXTS[issue.error] % named


static func _setting_name(setting_id: StringName) -> String:
	return LABELS[setting_id] if LABELS.has(setting_id) else String(setting_id)
