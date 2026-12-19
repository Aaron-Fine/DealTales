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


func test_sixteen_distinct_cards_four_per_seat() -> void:
	var state: HeartsState = HeartsSetup.validate(LessonTestSupport.load_fixture()).initial_state
	var seen: Array[PlayingCard] = []
	for seat: Hearts.Seat in Hearts.seats():
		assert_int(state.hand(seat).size()).is_equal(4)
		for card: PlayingCard in state.hand(seat):
			assert_bool(seen.has(card)).is_false()
			seen.append(card)
	assert_int(seen.size()).is_equal(16)
	assert_int(state.cards_in_hands()).is_equal(16)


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


func test_william_has_two_diamonds_and_one_non_penalty_singleton() -> void:
	var state: HeartsState = HeartsSetup.validate(LessonTestSupport.load_fixture()).initial_state
	var hand: Array[PlayingCard] = state.hand(Hearts.Seat.WILLIAM)
	var diamonds: int = 0
	var non_penalty_singletons: Array[String] = []
	for card: PlayingCard in hand:
		if card.suit == PlayingCard.Suit.DIAMONDS:
			diamonds += 1
		var same_suit: int = 0
		for other: PlayingCard in hand:
			if other.suit == card.suit:
				same_suit += 1
		if same_suit == 1 and not card.is_penalty_card():
			non_penalty_singletons.append(String(card.id))
	assert_int(diamonds).is_equal(2)
	assert_array(non_penalty_singletons).contains_exactly(["JC"])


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


func test_fixture_stores_no_expected_results_or_moves() -> void:
	var names: Array[String] = []
	for property: Dictionary in LessonTestSupport.load_fixture().get_property_list():
		var usage: int = property["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var property_name: String = property["name"]
			names.append(property_name)
	assert_array(names).contains_exactly_in_any_order(
		["fixture_id", "hands", "leader", "hearts_broken", "concept_ids", "ruleset"]
	)
