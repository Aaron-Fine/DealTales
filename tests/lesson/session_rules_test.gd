# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## R01 to R04 through a running session.


func test_r01_james_may_play_any_card_before_strategy_picks_the_queen() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	harness.play("KC")
	harness.run_until_line(&"reason_discard_queen")
	var observation: LessonObservation = harness.session.observe()
	assert_int(observation.active_seat).is_equal(Hearts.Seat.JAMES)
	assert_array(LessonTestSupport.ids(observation.legal_cards)).contains_exactly(
		["QS", "AD", "6D", "2H"]
	)
	for option: RuleResult in observation.options:
		assert_int(option.reason).is_equal(Hearts.RuleReason.VOID_IN_LED_SUIT)
	assert_array(observation.restrictions).is_empty()
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C", "KC"])


func test_r01_bot_table_and_commit_paths_share_one_legal_set() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var report: SetupReport = HeartsSetup.validate(LessonTestSupport.load_fixture())
	var rules: HeartsRules = HeartsRules.new(report.rules)
	var mirror: HeartsState = report.initial_state.duplicate_state()
	LessonTestSupport.commit_all(rules, mirror, ["JC", "9C"])
	assert_str(harness.session.observe().state_fingerprint).is_equal(mirror.fingerprint())

	var rules_view: Array[String] = LessonTestSupport.allowed_ids(
		rules.evaluate(mirror, Hearts.Seat.LEARNER)
	)
	var bot_view: Array[String] = LessonTestSupport.ids(
		SeatObservation.from_state(mirror, Hearts.Seat.LEARNER, rules).allowed_cards()
	)
	var table_view: Array[String] = LessonTestSupport.allowed_ids(harness.table.options)
	var committed: Array[String] = []
	for card_id: String in ["5C", "KC", "4S", "8H"]:
		var trial: LessonHarness = LessonHarness.at_first_turn()
		trial.run()
		trial.play(card_id)
		if trial.played_ids().size() == 3:
			committed.append(card_id)
	assert_array(bot_view).contains_exactly(rules_view)
	assert_array(table_view).contains_exactly(rules_view)
	assert_array(committed).contains_exactly(rules_view)


func test_r02_session_names_winner_and_card_for_both_routes() -> void:
	var five: LessonResult = LessonHarness.at_first_turn().play_through("5C")
	assert_int(five.trick.winner).is_equal(Hearts.Seat.WILLIAM)
	assert_str(String(five.trick.winning_card.id)).is_equal("JC")
	var king: LessonResult = LessonHarness.at_first_turn().play_through("KC")
	assert_int(king.trick.winner).is_equal(Hearts.Seat.LEARNER)
	assert_str(String(king.trick.winning_card.id)).is_equal("KC")


func test_r03_queen_worth_seven_scores_and_explains_seven_while_original_stays_thirteen() -> void:
	var changed_fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	changed_fixture.ruleset.queen_of_spades_points = 7
	var changed: LessonHarness = LessonHarness.at_first_turn(changed_fixture)
	var original: LessonHarness = LessonHarness.at_first_turn()
	original.run()
	var changed_result: LessonResult = changed.play_through("KC")
	original.play("KC")
	original.run()
	var original_result: LessonResult = original.results[0]

	assert_array(changed_result.score_deltas).contains_exactly([0, 0, 7, 0])
	assert_int(changed_result.cues[0].penalty).is_equal(7)
	var changed_line: LessonLine = changed.lines.find(&"result_queen_taken")
	assert_int(changed_line.trick_result.points).is_equal(7)
	assert_str(changed_line.rule_text).is_equal(
		(
			"The king of clubs was the highest club. The queen of spades adds 7 points."
			+ " Points count against whoever takes them."
		)
	)
	assert_int(changed.session.observe().queen_of_spades_points).is_equal(7)

	assert_array(original_result.score_deltas).contains_exactly([0, 0, 13, 0])
	assert_int(original_result.cues[0].penalty).is_equal(13)
	assert_str(original.lines.find(&"result_queen_taken").rule_text).is_equal(
		(
			"The king of clubs was the highest club. The queen of spades adds 13 points."
			+ " Points count against whoever takes them."
		)
	)
	assert_int(original.session.observe().queen_of_spades_points).is_equal(13)


func test_r04_invalid_settings_fail_before_any_port_is_touched() -> void:
	var missing: LessonHarness = LessonHarness.new()
	assert_bool(missing.start(null).has_error(Hearts.SetupError.MISSING_FIXTURE)).is_true()
	_assert_untouched(missing)

	var no_ruleset: HeartsFixture = LessonTestSupport.copy_fixture()
	no_ruleset.ruleset = null
	var without_rules: LessonHarness = LessonHarness.new()
	(
		assert_bool(without_rules.start(no_ruleset).has_error(Hearts.SetupError.MISSING_RULESET))
		. is_true()
	)
	_assert_untouched(without_rules)

	var negative_fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	negative_fixture.ruleset.queen_of_spades_points = -1
	var negative: LessonHarness = LessonHarness.new()
	(
		assert_bool(negative.start(negative_fixture).has_error(Hearts.SetupError.NEGATIVE_POINTS))
		. is_true()
	)
	_assert_untouched(negative)

	var revision_fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	revision_fixture.ruleset.revision = 99
	var revision: LessonHarness = LessonHarness.new()
	(
		assert_bool(revision.start(revision_fixture).has_error(Hearts.SetupError.UNKNOWN_REVISION))
		. is_true()
	)
	_assert_untouched(revision)


func test_r04_editing_the_source_after_start_leaves_the_session_unchanged() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	var harness: LessonHarness = LessonHarness.at_first_turn(fixture)
	fixture.ruleset.queen_of_spades_points = 99
	fixture.ruleset.heart_points = 50
	fixture.ruleset.revision = 4
	fixture.hands[Hearts.Seat.JAMES] = PackedStringArray(["2S", "3S", "5S", "6S"])
	fixture.hands[Hearts.Seat.LEARNER] = PackedStringArray(["2D", "3D", "5D", "9D"])
	fixture.leader = Hearts.Seat.EMILY

	var first: LessonResult = harness.play_through("KC")
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C", "KC", "QS"])
	assert_array(first.score_deltas).contains_exactly([0, 0, 13, 0])
	assert_int(harness.session.observe().rules_revision).is_equal(1)

	harness.session.restart()
	var second: LessonResult = harness.play_through("5C")
	assert_array(second.score_deltas).contains_exactly([13, 0, 0, 0])
	assert_int(second.cues[0].penalty).is_equal(13)


func test_r04_result_signal_carries_one_typed_result() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.play_through("KC")
	assert_int(harness.results.size()).is_equal(1)
	var result: LessonResult = harness.results[0]
	assert_str(String(result.fixture_id)).is_equal("hearts.last_club")
	assert_bool(result.queen_taken).is_true()
	assert_int(result.queen_recipient).is_equal(Hearts.Seat.LEARNER)
	assert_array(result.score_deltas).contains_exactly([0, 0, 13, 0])
	assert_array(result.cue_ids).contains_exactly([&"hearts.last_club/trick1/queen_taken"])
	assert_str(String(Hearts.seat_key(result.queen_recipient))).is_equal("learner")


func _assert_untouched(harness: LessonHarness) -> void:
	assert_bool(harness.setup.is_ok()).is_false()
	assert_array(harness.table.calls).is_empty()
	assert_array(harness.lines.calls).is_empty()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.IDLE)
	assert_int(harness.results.size()).is_equal(0)
