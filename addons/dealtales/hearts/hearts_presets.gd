# SPDX-License-Identifier: MPL-2.0
class_name HeartsPresets
extends RefCounted
## Named sets of rules for a chooser. A preset is nothing but values for
## [HeartsSettings], so what it does can be read setting by setting and
## changed from there. The names are this project's, not a convention's.

const STANDARD: StringName = &"standard"
const SHORT: StringName = &"short"
const NO_PASSING: StringName = &"no_passing"
const LOOSE: StringName = &"loose"
const LABELS: Dictionary[StringName, String] = {
	STANDARD: "Standard rules",
	SHORT: "Short match, to 50",
	NO_PASSING: "No passing",
	LOOSE: "Hearts any time",
}


static func ids() -> Array[StringName]:
	return LABELS.keys()


## Every setting with the value the preset gives it. Empty for an unknown
## preset.
static func values(preset: StringName) -> Dictionary[StringName, int]:
	var chosen: Dictionary[StringName, int] = {}
	if not LABELS.has(preset):
		return chosen
	for setting: HeartsSetting in HeartsSettings.catalog():
		chosen[setting.id] = setting.default_value
	match preset:
		SHORT:
			chosen[HeartsSettings.TARGET_SCORE] = 50
		NO_PASSING:
			chosen[HeartsSettings.PASS_CYCLE] = HeartsPolicies.PassCycle.NONE
		LOOSE:
			chosen[HeartsSettings.FIRST_TRICK] = HeartsPolicies.FirstTrick.ANY_CARD
			chosen[HeartsSettings.HEARTS_BREAKING] = HeartsPolicies.HeartsBreaking.ANY_TIME
	return chosen
