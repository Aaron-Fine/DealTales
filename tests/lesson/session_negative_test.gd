# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Lines follow recorded reasons and verified facts, never turn numbers.


func test_james_with_a_club_is_forced_and_the_queen_material_is_suppressed() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn(
		LessonTestSupport.fixture_with_james_club()
	)
	var result: LessonResult = harness.play_through("KC")
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C", "KC", "2C"])
	(
		assert_array(harness.lines.keys())
		. contains_exactly(
			[
				"intro_objective",
				"reason_create_void",
				"reason_preserve_low",
				"prompt_follow_suit",
				"reason_forced_play",
				"result_trick_taken",
			]
		)
	)
	var forced: LessonLine = harness.lines.find(&"reason_forced_play")
	assert_int(forced.speaker).is_equal(Hearts.Speaker.JAMES)
	assert_int(forced.decision.reason).is_equal(Hearts.StrategyReason.FORCED_PLAY)
	assert_str(String(forced.card.id)).is_equal("2C")
	assert_str(forced.rule_text).is_equal("Two of clubs. Can play. Follows clubs.")
	assert_int(harness.lines.count(&"remark_void_holds_queen")).is_equal(0)
	assert_int(harness.lines.count(&"reason_discard_queen")).is_equal(0)
	assert_int(harness.lines.count(&"result_queen_taken")).is_equal(0)

	assert_bool(result.queen_taken).is_false()
	assert_array(result.cues).is_empty()
	assert_array(result.cue_ids).is_empty()
	assert_array(result.score_deltas).contains_exactly([0, 0, 0, 0])
	assert_int(result.trick.winner).is_equal(Hearts.Seat.LEARNER)
	assert_int(result.trick.points).is_equal(0)


func test_no_card_james_holds_is_highlighted_before_his_turn_when_he_has_a_club() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn(
		LessonTestSupport.fixture_with_james_club()
	)
	var james_cards: Array[String] = ["QS", "AD", "2C", "2H"]
	var guard: int = 0
	while harness.session.observe().active_seat != Hearts.Seat.JAMES and guard < 50:
		guard += 1
		for card: PlayingCard in harness.table.highlights:
			assert_bool(james_cards.has(String(card.id))).is_false()
		if harness.phase() == LessonObservation.Phase.LEARNER_INPUT:
			harness.play("5C")
		else:
			harness.step()
	assert_int(harness.session.observe().active_seat).is_equal(Hearts.Seat.JAMES)


func test_forced_result_line_is_neutral_and_factual() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn(
		LessonTestSupport.fixture_with_james_club()
	)
	harness.play_through("5C")
	var line: LessonLine = harness.lines.find(&"result_trick_taken")
	assert_int(line.speaker).is_equal(Hearts.Speaker.TABLE)
	assert_int(line.seat).is_equal(Hearts.Seat.WILLIAM)
	assert_str(line.rule_text).is_equal(
		"The jack of clubs was the highest club. No penalty cards were played."
	)


func test_remark_is_omitted_when_the_void_seat_lacks_the_queen() -> void:
	var fixture: HeartsFixture = LessonTestSupport.fixture_with_hands(
		["JC", "4D", "7D", "KH"],
		["3C", "9C", "8D", "5H"],
		["5C", "KC", "4S", "8H"],
		["3S", "AD", "6D", "2H"]
	)
	var harness: LessonHarness = LessonHarness.at_first_turn(fixture)
	var result: LessonResult = harness.play_through("KC")
	assert_int(harness.lines.count(&"remark_void_holds_queen")).is_equal(0)
	assert_int(harness.lines.count(&"reason_discard_heart")).is_equal(1)
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C", "KC", "2H"])
	assert_bool(result.queen_taken).is_false()
	assert_array(result.cue_ids).is_empty()
	assert_array(result.score_deltas).contains_exactly([0, 0, 1, 0])
	assert_array(harness.lines.keys()).contains(["result_trick_taken"])


func test_remark_is_omitted_when_the_queen_holder_is_not_void() -> void:
	var fixture: HeartsFixture = LessonTestSupport.fixture_with_hands(
		["JC", "4D", "7D", "KH"],
		["3C", "9C", "QS", "5H"],
		["5C", "KC", "4S", "8H"],
		["8D", "AD", "6D", "2H"]
	)
	var harness: LessonHarness = LessonHarness.at_first_turn(fixture)
	harness.play_through("KC")
	assert_int(harness.lines.count(&"remark_void_holds_queen")).is_equal(0)
	assert_int(harness.lines.count(&"reason_create_void")).is_equal(1)


func test_remark_names_the_verified_seat_and_card() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run_until_line(&"remark_void_holds_queen")
	var remark: LessonLine = harness.lines.current
	assert_int(remark.speaker).is_equal(Hearts.Speaker.WILLIAM)
	assert_bool(remark.has_seat).is_true()
	assert_int(remark.seat).is_equal(Hearts.Seat.JAMES)
	assert_str(String(remark.card.id)).is_equal("QS")
	assert_array(LessonTestSupport.ids(remark.cards)).contains_exactly(["JC", "QS"])
	assert_bool(remark.awaits_advance).is_true()


func test_exposed_hand_claims_are_checked_one_by_one() -> void:
	var shipped: HeartsState = HeartsSetup.validate(LessonTestSupport.load_fixture()).initial_state
	(
		assert_bool(
			ExposedHandRemarks.seat_is_void(shipped, Hearts.Seat.JAMES, PlayingCard.Suit.CLUBS)
		)
		. is_true()
	)
	assert_bool(ExposedHandRemarks.seat_holds_queen(shipped, Hearts.Seat.JAMES)).is_true()
	(
		assert_bool(
			ExposedHandRemarks.seat_is_void(shipped, Hearts.Seat.EMILY, PlayingCard.Suit.CLUBS)
		)
		. is_false()
	)
	assert_bool(ExposedHandRemarks.seat_holds_queen(shipped, Hearts.Seat.EMILY)).is_false()

	var with_club: HeartsState = (
		HeartsSetup.validate(LessonTestSupport.fixture_with_james_club()).initial_state
	)
	(
		assert_bool(
			ExposedHandRemarks.seat_is_void(with_club, Hearts.Seat.JAMES, PlayingCard.Suit.CLUBS)
		)
		. is_false()
	)
	assert_bool(ExposedHandRemarks.seat_holds_queen(with_club, Hearts.Seat.JAMES)).is_true()


func test_the_remark_never_changes_the_decision() -> void:
	var shipped: LessonHarness = LessonHarness.at_first_turn()
	var negative: LessonHarness = LessonHarness.at_first_turn(
		LessonTestSupport.fixture_with_james_club()
	)
	var with_remark: LessonLine = shipped.lines.find(&"reason_create_void")
	var without_remark: LessonLine = negative.lines.find(&"reason_create_void")
	assert_object(without_remark.decision.card).is_same(with_remark.decision.card)
	assert_int(without_remark.decision.reason).is_equal(with_remark.decision.reason)
