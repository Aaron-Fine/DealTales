# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## K11 at the ruleset level: named policies are explicit, known and fit
## together before anything is dealt. Also the settings catalog a chooser
## reads.

const CHOICES: Array[String] = [
	"opening_lead", "first_trick", "hearts_breaking", "moon", "pass_cycle", "ties"
]


func _report(ruleset: HeartsRuleset) -> SetupReport:
	var report: SetupReport = SetupReport.new()
	HeartsSetup.check_ruleset(ruleset, report)
	return report


func _errors(ruleset: HeartsRuleset) -> Array[Hearts.SetupError]:
	return _report(ruleset).errors


func test_shipped_standard_ruleset_names_every_policy() -> void:
	var ruleset: HeartsRuleset = load(HeartsRuleset.STANDARD_PATH)
	assert_array(_errors(ruleset)).is_empty()
	assert_str(String(ruleset.ruleset_id)).is_equal("hearts.standard")
	assert_int(ruleset.revision).is_equal(1)
	var snapshot: HeartsRulesSnapshot = HeartsSetup.snapshot_of(ruleset)
	var policies: HeartsPolicies = snapshot.policies
	assert_int(policies.opening_lead).is_equal(HeartsPolicies.OpeningLead.TWO_OF_CLUBS)
	assert_int(policies.first_trick).is_equal(HeartsPolicies.FirstTrick.NO_PENALTY_CARDS)
	assert_int(policies.hearts_breaking).is_equal(HeartsPolicies.HeartsBreaking.HEART_PLAYED)
	assert_int(policies.moon).is_equal(HeartsPolicies.Moon.ADD_TO_OTHERS)
	assert_int(policies.pass_cycle).is_equal(HeartsPolicies.PassCycle.LEFT_RIGHT_ACROSS_HOLD)
	assert_int(policies.pass_count).is_equal(3)
	assert_int(policies.ties).is_equal(HeartsPolicies.Ties.SHARED)
	assert_int(policies.target_score).is_equal(100)
	assert_int(snapshot.heart_points).is_equal(1)
	assert_int(snapshot.queen_of_spades_points).is_equal(13)
	assert_int(snapshot.hand_total()).is_equal(26)


func test_shipped_lesson_ruleset_names_no_policy_and_stays_valid() -> void:
	var ruleset: HeartsRuleset = load(HeartsRuleset.LESSON_PATH)
	assert_array(_errors(ruleset)).is_empty()
	assert_bool(HeartsSetup.snapshot_of(ruleset).policies.is_empty()).is_true()


func test_k11_a_policy_left_out_is_never_defaulted() -> void:
	var fresh: HeartsRuleset = HeartsRuleset.new()
	fresh.ruleset_id = HeartsRuleset.STANDARD_ID
	var fresh_report: SetupReport = _report(fresh)
	assert_array(fresh_report.errors).contains_exactly([Hearts.SetupError.POLICY_UNSET])
	assert_int(fresh_report.issues.size()).is_equal(7)
	for field: String in CHOICES + ["target_score"]:
		var report: SetupReport = _report(HandTestSupport.ruleset_with(StringName(field), 0))
		(
			assert_array(HandTestSupport.issue_texts(report))
			. override_failure_message("unset %s must be refused by name" % field)
			. contains(["policy_unset %s" % field])
		)


func test_k11_a_policy_value_outside_its_enum_is_refused_by_name() -> void:
	for field: String in CHOICES:
		var report: SetupReport = _report(HandTestSupport.ruleset_with(StringName(field), 9))
		(
			assert_array(HandTestSupport.issue_texts(report))
			. override_failure_message("unknown %s must be refused by name" % field)
			. contains_exactly(["policy_unknown %s" % field])
		)


func test_k11_pass_count_must_fit_the_pass_cycle() -> void:
	var two: SetupReport = _report(HandTestSupport.ruleset_with(&"pass_count", 2))
	assert_array(HandTestSupport.issue_texts(two)).contains_exactly(
		["invalid_pass_count pass_count with pass_cycle"]
	)
	assert_bool(two.issues[0].is_conflict()).is_true()
	(
		assert_str(HeartsSettingsText.issue_text(two.issues[0]))
		. is_equal(
			"Cards passed must be 3 when cards are passed and 0 when they are not. It depends on passing."
		)
	)
	var none: HeartsRuleset = HandTestSupport.ruleset_with(
		&"pass_cycle", HeartsPolicies.PassCycle.NONE
	)
	assert_array(_errors(none)).contains_exactly([Hearts.SetupError.INVALID_PASS_COUNT])
	none.pass_count = 0
	assert_array(_errors(none)).is_empty()


func test_k11_target_and_points_have_bounds() -> void:
	for target: int in [-5, 1001]:
		var report: SetupReport = _report(HandTestSupport.ruleset_with(&"target_score", target))
		assert_array(HandTestSupport.issue_texts(report)).contains_exactly(
			["setting_out_of_range target_score"]
		)
	assert_array(_errors(HandTestSupport.ruleset_with(&"target_score", 1))).is_empty()
	assert_array(_errors(HandTestSupport.ruleset_with(&"target_score", 1000))).is_empty()
	assert_array(_errors(HandTestSupport.ruleset_with(&"heart_points", 101))).contains_exactly(
		[Hearts.SetupError.SETTING_OUT_OF_RANGE]
	)
	assert_array(_errors(HandTestSupport.ruleset_with(&"heart_points", 0))).is_empty()


func test_k11_lesson_ruleset_may_not_name_a_policy() -> void:
	var shipped: HeartsRuleset = load(HeartsRuleset.LESSON_PATH)
	var ruleset: HeartsRuleset = shipped.duplicate(true)
	ruleset.moon = HeartsPolicies.Moon.ADD_TO_OTHERS
	assert_array(_errors(ruleset)).contains_exactly([Hearts.SetupError.POLICY_NOT_ALLOWED])


func test_k11_standard_ruleset_keeps_the_v01_checks() -> void:
	assert_array(_errors(HandTestSupport.ruleset_with(&"heart_points", -1))).contains_exactly(
		[Hearts.SetupError.NEGATIVE_POINTS]
	)
	assert_array(_errors(HandTestSupport.ruleset_with(&"revision", 2))).contains_exactly(
		[Hearts.SetupError.UNKNOWN_REVISION]
	)
	var unknown: HeartsRuleset = HandTestSupport.standard_ruleset()
	unknown.ruleset_id = &"hearts.household"
	assert_array(_errors(unknown)).contains_exactly([Hearts.SetupError.UNKNOWN_RULESET_ID])
	assert_array(_errors(null)).contains_exactly([Hearts.SetupError.MISSING_RULESET])


func test_snapshot_does_not_follow_later_edits_to_the_resource() -> void:
	var ruleset: HeartsRuleset = HandTestSupport.standard_ruleset()
	var snapshot: HeartsRulesSnapshot = HeartsSetup.snapshot_of(ruleset)
	ruleset.first_trick = HeartsPolicies.FirstTrick.ANY_CARD
	ruleset.queen_of_spades_points = 7
	assert_int(snapshot.policies.first_trick).is_equal(HeartsPolicies.FirstTrick.NO_PENALTY_CARDS)
	assert_int(snapshot.queen_of_spades_points).is_equal(13)


func test_every_rule_reason_and_rule_has_a_stable_key() -> void:
	for reason: Hearts.RuleReason in Hearts.RuleReason.values():
		assert_bool(Hearts.RULE_REASON_KEYS.has(reason)).is_true()
		assert_bool(Hearts.REASON_RULES.has(reason)).is_true()
	for rule: Hearts.RuleId in Hearts.RuleId.values():
		assert_bool(Hearts.RULE_KEYS.has(rule)).is_true()
	for reason: Hearts.StrategyReason in Hearts.StrategyReason.values():
		assert_bool(Hearts.STRATEGY_REASON_KEYS.has(reason)).is_true()
	assert_int(Hearts.RuleReason.MUST_LEAD_TWO_OF_CLUBS).is_equal(9)
	assert_int(Hearts.RuleReason.PASS_NOT_OPEN).is_equal(18)
	assert_int(Hearts.RuleId.OPENING_LEAD).is_equal(5)
	assert_int(Hearts.RuleId.TIES).is_equal(12)


func test_catalog_describes_every_setting_for_a_chooser() -> void:
	var ids: Array[String] = []
	var shipped: HeartsRuleset = load(HeartsRuleset.STANDARD_PATH)
	for setting: HeartsSetting in HeartsSettings.catalog():
		ids.append(String(setting.id))
		assert_int(setting.value_in(shipped)).is_equal(setting.default_value)
		assert_bool(setting.accepts(setting.default_value)).is_true()
		assert_str(HeartsSettingsText.label(setting)).is_not_empty()
		assert_str(HeartsSettingsText.description(setting)).is_not_empty()
		assert_str(String(Hearts.rule_key(setting.rule))).starts_with("hearts.")
		for value: int in setting.option_values():
			assert_str(String(setting.option_id(value))).is_not_empty()
			assert_str(HeartsSettingsText.option_label(setting, value)).is_not_empty()
			var ruleset: HeartsRuleset = HandTestSupport.standard_ruleset()
			setting.apply(ruleset, value)
			assert_int(setting.value_in(ruleset)).is_equal(value)
	(
		assert_array(ids)
		. contains_exactly(
			[
				"pass_cycle",
				"pass_count",
				"opening_lead",
				"first_trick",
				"hearts_breaking",
				"heart_points",
				"queen_of_spades_points",
				"moon",
				"target_score",
				"ties",
			]
		)
	)
	var breaking: HeartsSetting = HeartsSettings.find(HeartsSettings.HEARTS_BREAKING)
	assert_array(breaking.option_values()).contains_exactly([1, 2, 3])
	assert_str(String(breaking.option_id(2))).is_equal("heart_or_queen_played")
	assert_bool(breaking.accepts(0)).is_false()
	var target: HeartsSetting = HeartsSettings.find(HeartsSettings.TARGET_SCORE)
	assert_bool(target.is_choice()).is_false()
	assert_int(target.minimum).is_equal(1)
	assert_int(target.maximum).is_equal(1000)
	assert_object(HeartsSettings.find(&"jack_of_diamonds")).is_null()


func test_default_ruleset_matches_the_shipped_asset_and_is_valid() -> void:
	var built: HeartsRuleset = HeartsSettings.default_ruleset()
	var shipped: HeartsRuleset = load(HeartsRuleset.STANDARD_PATH)
	assert_array(_errors(built)).is_empty()
	assert_array(HeartsSettingsText.summary_keys(HeartsSetup.snapshot_of(built))).is_equal(
		HeartsSettingsText.summary_keys(HeartsSetup.snapshot_of(shipped))
	)


func test_summary_states_the_active_rules_from_the_snapshot() -> void:
	var ruleset: HeartsRuleset = HandTestSupport.ruleset_with(&"queen_of_spades_points", 7)
	ruleset.moon = HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	var snapshot: HeartsRulesSnapshot = HeartsSetup.snapshot_of(ruleset)
	ruleset.queen_of_spades_points = 13
	(
		assert_array(Array(HeartsSettingsText.summary(snapshot)))
		. contains_exactly(
			[
				"Passing: Left, right, across, then no pass",
				"Cards passed: 3",
				"Opening lead: The two of clubs leads",
				"First trick: No hearts or queen of spades, unless nothing else is held",
				"Leading hearts: After a heart has been played",
				"Points for a heart: 1",
				"Points for the queen of spades: 7",
				"Shooting the moon: The shooter's score drops by the hand's total",
				"Target score: 100",
				"Ties: Seats level on the lowest score share the result",
			]
		)
	)
	assert_array(Array(HeartsSettingsText.summary_keys(snapshot))).contains(
		["moon=subtract_from_shooter", "queen_of_spades_points=7", "target_score=100"]
	)
