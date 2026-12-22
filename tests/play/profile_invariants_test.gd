# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite


## T01: 108 policy combinations, each played once by four seats of every
## profile and checked step by step against the independent account.
func test_every_profile_stays_legal_under_every_policy_combination() -> void:
	var failures: Array[String] = []
	var settings_seen: Dictionary[String, bool] = {}
	for combination: int in range(108):
		for kind: StrategyProfile.Kind in StrategyProfile.kinds():
			var run: HeartsInvariants = HeartsInvariants.new()
			run.index = 108 + combination
			run.profiles_override = ProfileAssignment.uniform(kind)
			run.play()
			assert_bool(run.uses_bots).is_true()
			settings_seen[",".join(HeartsSettingsText.summary_keys(run.game.rules.snapshot))] = true
			if run.report() != "":
				failures.append(run.report())
	assert_array(failures).is_empty()
	assert_int(settings_seen.size()).is_equal(108)
