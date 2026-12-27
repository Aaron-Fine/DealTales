# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Named rule sets: each names every setting, can be played, and differs
## from the standard only where it says.


func test_every_preset_can_be_played_and_changes_what_it_names() -> void:
	var changed: Dictionary[StringName, Array] = {}
	for preset: StringName in HeartsPresets.ids():
		var values: Dictionary[StringName, int] = HeartsPresets.values(preset)
		var rules: HeartsRuleset = HeartsSettings.default_ruleset()
		var differs: Array[StringName] = []
		for setting: HeartsSetting in HeartsSettings.catalog():
			assert_bool(setting.accepts(values[setting.id])).is_true()
			setting.apply(rules, values[setting.id])
			if values[setting.id] != setting.default_value:
				differs.append(setting.id)
		var length: MatchLength = MatchLength.to_target()
		var setup: HandSetup = HandSetup.seeded(rules, 3, Hearts.Visibility.OPEN, length)
		assert_bool(setup.validate().is_ok()).is_true()
		changed[preset] = differs
	(
		assert_dict(changed)
		. is_equal(
			{
				&"standard": [],
				&"short": [&"target_score"],
				&"no_passing": [&"pass_cycle"],
				&"loose": [&"first_trick", &"hearts_breaking"],
			}
		)
	)
	assert_dict(HeartsPresets.values(&"nobody")).is_empty()
