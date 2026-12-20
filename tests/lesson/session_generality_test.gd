# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The learner hands v0.1 never tried: void in the led suit, every card in
## the led suit, and one legal card. Each runs through the lesson session
## and, as a whole short hand, through the hand session.

const WILLIAM: Array[String] = ["JC", "4D", "7D", "KH"]
const EMILY: Array[String] = ["3C", "9C", "8D", "5H"]
const JAMES: Array[String] = ["QS", "AD", "6D", "2H"]


func _fixture(learner: Array[String]) -> HeartsFixture:
	return LessonTestSupport.fixture_with_hands(WILLIAM, EMILY, learner, JAMES)


func _at_learner(learner: Array[String]) -> LessonHarness:
	var harness: LessonHarness = LessonHarness.at_first_turn(_fixture(learner))
	harness.run()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	return harness


func test_void_learner_is_told_so_and_may_play_any_card() -> void:
	var harness: LessonHarness = _at_learner(["4S", "8H", "9S", "TS"])
	assert_str(String(harness.lines.current.key)).is_equal("prompt_void")
	assert_bool(harness.lines.current.has_led_suit).is_true()
	var observation: LessonObservation = harness.session.observe()
	assert_array(LessonTestSupport.ids(observation.legal_cards)).contains_exactly(
		["4S", "8H", "9S", "TS"]
	)
	assert_array(observation.restrictions).is_empty()
	for option: RuleResult in observation.options:
		assert_int(option.reason).is_equal(Hearts.RuleReason.VOID_IN_LED_SUIT)
	harness.play("8H")
	harness.run()
	var result: LessonResult = harness.results[0]
	assert_int(result.queen_recipient).is_equal(Hearts.Seat.WILLIAM)
	assert_array(result.score_deltas).contains_exactly([14, 0, 0, 0])
	assert_int(observation.refusal_count).is_equal(0)


func test_learner_holding_only_the_led_suit_may_play_every_card() -> void:
	var harness: LessonHarness = _at_learner(["5C", "KC", "6C", "7C"])
	assert_str(String(harness.lines.current.key)).is_equal("prompt_follow_suit")
	var observation: LessonObservation = harness.session.observe()
	assert_array(LessonTestSupport.ids(observation.legal_cards)).contains_exactly(
		["5C", "KC", "6C", "7C"]
	)
	assert_array(observation.restrictions).is_empty()
	harness.play("7C")
	harness.run()
	assert_array(harness.results[0].score_deltas).contains_exactly([13, 0, 0, 0])


func test_learner_with_one_legal_card_is_refused_the_other_three() -> void:
	var harness: LessonHarness = _at_learner(["5C", "4S", "8H", "9S"])
	var observation: LessonObservation = harness.session.observe()
	assert_array(LessonTestSupport.ids(observation.legal_cards)).contains_exactly(["5C"])
	var untouched: String = observation.state_fingerprint
	for refused: String in ["4S", "8H", "9S"]:
		harness.play(refused)
		assert_str(String(harness.lines.current.key)).is_equal("refusal_must_follow")
		assert_array(LessonTestSupport.ids(harness.lines.current.cards)).contains_exactly(["5C"])
		assert_str(harness.session.observe().state_fingerprint).is_equal(untouched)
	assert_int(harness.session.observe().refusal_count).is_equal(3)
	harness.play("5C")
	harness.run()
	assert_array(harness.results[0].score_deltas).contains_exactly([13, 0, 0, 0])


func test_the_same_three_hands_play_out_as_whole_short_hands() -> void:
	var hands: Array[Array] = [
		["4S", "8H", "9S", "TS"], ["5C", "KC", "6C", "7C"], ["5C", "4S", "8H", "9S"]
	]
	for learner: Array in hands:
		var typed: Array[String] = []
		typed.assign(learner)
		var harness: HandHarness = HandHarness.started(
			HandSetup.from_fixture(_fixture(typed), Hearts.Visibility.CONCEALED)
		)
		assert_int(harness.table.count("enable_pass_input")).is_equal(0)
		var result: MatchResult = harness.play_out()
		assert_int(harness.results.size()).is_equal(1)
		assert_int(result.hands[0].tricks.size()).is_equal(4)
		assert_int(result.hands[0].score.raw_total()).is_equal(17 if typed.has("8H") else 16)
		assert_bool(result.hands[0].score.has_shooter).is_false()
		assert_object(result.hands[0].deal).is_null()
		assert_str(String(result.hands[0].hand_id)).is_equal("hearts.last_club")
		assert_int(result.cues.size()).is_equal(1)
		assert_int(result.boundary.random_state).is_equal(0)


func test_the_shipped_teaching_trick_still_plays_as_a_scenario_hand() -> void:
	var harness: HandHarness = HandHarness.started(
		HandSetup.from_fixture(LessonTestSupport.load_fixture(), Hearts.Visibility.OPEN)
	)
	harness.run()
	assert_str(harness.played_ids()).is_equal("william:4D emily:8D")
	assert_array(harness.table.legal_ids()).contains_exactly(["5C", "KC", "4S", "8H"])
	assert_str(String(harness.lines.current.key)).is_equal("prompt_void")
