# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The typed read-only observation of docs/tooling.md.


func test_learner_turn_observation_matches_the_tooling_guide() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var observation: LessonObservation = harness.session.observe()
	assert_str(String(observation.fixture_id)).is_equal("hearts.last_club")
	assert_str(String(observation.ruleset_id)).is_equal("hearts.lesson")
	assert_int(observation.rules_revision).is_equal(1)
	assert_int(observation.step_id).is_equal(harness.table.input_step_id)
	assert_int(observation.phase).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	assert_bool(observation.has_active_seat).is_true()
	assert_int(observation.active_seat).is_equal(Hearts.Seat.LEARNER)
	assert_array(LessonTestSupport.play_ids(observation.trick)).contains_exactly(["JC", "9C"])
	assert_array(LessonTestSupport.ids(observation.legal_cards)).contains_exactly(["5C", "KC"])
	assert_array(LessonTestSupport.ids(observation.restricted_cards())).contains_exactly(
		["4S", "8H"]
	)
	assert_array(observation.restriction_keys()).contains_exactly([&"must_follow", &"must_follow"])
	assert_bool(observation.has_line).is_true()
	assert_int(observation.speaker).is_equal(Hearts.Speaker.TABLE)
	assert_str(String(observation.line_key)).is_equal("prompt_follow_suit")
	assert_array(LessonTestSupport.ids(observation.highlights)).contains_exactly(["5C", "KC"])
	assert_bool(observation.input_enabled).is_true()


func test_reading_the_observation_changes_nothing() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run_until_line(&"reason_preserve_low")
	var first: Dictionary = harness.session.observe().to_dictionary()
	var table_calls: int = harness.table.calls.size()
	var line_calls: int = harness.lines.calls.size()
	for _index: int in range(5):
		harness.session.observe()
	var again: Dictionary = harness.session.observe().to_dictionary()
	assert_dict(again).is_equal(first)
	assert_int(harness.table.calls.size()).is_equal(table_calls)
	assert_int(harness.lines.calls.size()).is_equal(line_calls)
	assert_object(harness.lines.current).is_not_null()


func test_changing_a_returned_observation_does_not_reach_the_session() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var observation: LessonObservation = harness.session.observe()
	observation.legal_cards.clear()
	observation.trick.clear()
	observation.highlights.clear()
	observation.scores.clear()
	var fresh: LessonObservation = harness.session.observe()
	assert_int(fresh.legal_cards.size()).is_equal(2)
	assert_int(fresh.trick.size()).is_equal(2)
	assert_int(fresh.highlights.size()).is_equal(2)
	assert_int(fresh.scores.size()).is_equal(4)


func test_observation_before_start_is_idle_and_empty() -> void:
	var harness: LessonHarness = LessonHarness.new()
	var observation: LessonObservation = harness.session.observe()
	assert_int(observation.phase).is_equal(LessonObservation.Phase.IDLE)
	assert_bool(observation.has_active_seat).is_false()
	assert_bool(observation.has_line).is_false()
	assert_array(observation.trick).is_empty()
	assert_array(observation.legal_cards).is_empty()
	assert_bool(observation.input_enabled).is_false()
	assert_str(observation.state_fingerprint).is_equal("")


func test_observation_converts_to_json_text() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var text: String = JSON.stringify(harness.session.observe().to_dictionary())
	var parsed: Variant = JSON.parse_string(text)
	assert_bool(parsed is Dictionary).is_true()
	var data: Dictionary = parsed
	assert_str(str(data["fixture_id"])).is_equal("hearts.last_club")
	assert_str(str(data["phase"])).is_equal("learner_input")
	assert_str(str(data["active_seat"])).is_equal("learner")
	assert_array(data["trick"]).contains_exactly(["william:JC", "emily:9C"])
	assert_array(data["legal_cards"]).contains_exactly(["5C", "KC"])
	assert_bool(data["input_enabled"]).is_true()


func test_hands_in_the_observation_are_the_face_up_table() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var observation: LessonObservation = harness.session.observe()
	assert_array(LessonTestSupport.ids(observation.hand(Hearts.Seat.WILLIAM))).contains_exactly(
		["4D", "7D", "KH"]
	)
	assert_array(LessonTestSupport.ids(observation.hand(Hearts.Seat.JAMES))).contains_exactly(
		["QS", "AD", "6D", "2H"]
	)
	assert_int(observation.cards_in_hands).is_equal(14)


func test_a_table_that_edits_its_options_cannot_reach_the_session() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	harness.table.received_options.clear()
	var observation: LessonObservation = harness.session.observe()
	assert_int(observation.options.size()).is_equal(4)
	assert_array(LessonTestSupport.ids(observation.legal_cards)).contains_exactly(["5C", "KC"])


func test_rule_results_from_an_observation_cannot_be_changed() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var refused: RuleResult = harness.session.observe().restrictions[0]
	refused.relevant_cards.clear()
	assert_bool(refused.has_method("with_led_suit")).is_false()
	var fresh: RuleResult = harness.session.observe().restrictions[0]
	assert_array(LessonTestSupport.ids(fresh.relevant_cards)).contains_exactly(["5C", "KC"])
	assert_bool(fresh.has_led_suit).is_true()
	assert_int(fresh.led_suit).is_equal(PlayingCard.Suit.CLUBS)
	harness.play("4S")
	assert_array(LessonTestSupport.ids(harness.lines.current.cards)).contains_exactly(["5C", "KC"])
