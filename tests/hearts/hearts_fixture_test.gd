# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## POC check: the scenario resource the table loads is the one tested here.


func test_fixture_loads_with_its_ruleset() -> void:
	var fixture: HeartsFixture = LessonTestSupport.load_fixture()
	assert_object(fixture).is_not_null()
	assert_str(String(fixture.fixture_id)).is_equal("hearts.last_club")
	assert_int(fixture.leader).is_equal(Hearts.Seat.WILLIAM)
	assert_bool(fixture.hearts_broken).is_true()
	assert_str(fixture.ruleset.resource_path).is_equal(HeartsRuleset.LESSON_PATH)
	assert_int(fixture.ruleset.heart_points).is_equal(1)
	assert_int(fixture.ruleset.queen_of_spades_points).is_equal(13)
	assert_int(fixture.ruleset.revision).is_equal(1)


func test_hands_match_the_teaching_table() -> void:
	var state: HeartsState = HeartsSetup.validate(LessonTestSupport.load_fixture()).initial_state
	assert_array(LessonTestSupport.ids(state.hand(Hearts.Seat.WILLIAM))).contains_exactly(
		["JC", "4D", "7D", "KH"]
	)
	assert_array(LessonTestSupport.ids(state.hand(Hearts.Seat.EMILY))).contains_exactly(
		["3C", "9C", "8D", "5H"]
	)
	assert_array(LessonTestSupport.ids(state.hand(Hearts.Seat.LEARNER))).contains_exactly(
		["5C", "KC", "4S", "8H"]
	)
	assert_array(LessonTestSupport.ids(state.hand(Hearts.Seat.JAMES))).contains_exactly(
		["QS", "AD", "6D", "2H"]
	)


func test_reset_twice_matches_the_unmodified_resource() -> void:
	var fixture: HeartsFixture = LessonTestSupport.load_fixture()
	var first: SetupReport = HeartsSetup.validate(fixture)
	var untouched: String = first.initial_state.fingerprint()
	var rules: HeartsRules = HeartsRules.new(first.rules)
	var played: HeartsState = first.initial_state.duplicate_state()
	LessonTestSupport.commit_all(rules, played, ["JC", "9C", "KC", "QS"])
	rules.capture_trick(played)
	assert_str(played.fingerprint()).is_not_equal(untouched)

	var second: SetupReport = HeartsSetup.validate(fixture)
	var third: SetupReport = HeartsSetup.validate(LessonTestSupport.load_fixture())
	assert_str(second.initial_state.fingerprint()).is_equal(untouched)
	assert_str(third.initial_state.fingerprint()).is_equal(untouched)
	assert_str(first.initial_state.fingerprint()).is_equal(untouched)
	assert_array(Array(fixture.hands[Hearts.Seat.WILLIAM])).contains_exactly(
		["JC", "4D", "7D", "KH"]
	)
	assert_array(Array(fixture.hands[Hearts.Seat.JAMES])).contains_exactly(["QS", "AD", "6D", "2H"])
