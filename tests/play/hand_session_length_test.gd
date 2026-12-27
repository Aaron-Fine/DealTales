# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## H03, K09, K10 and K11 through the session: the host sets the length
## before the deal, every length ends with one typed result, ties are
## reported, and an invalid setup deals nothing.

const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN


func _refused(setup: HandSetup) -> SetupReport:
	var harness: HandHarness = HandHarness.started(setup)
	assert_bool(harness.setup.is_ok()).is_false()
	assert_array(harness.table.calls).is_empty()
	assert_array(harness.lines.calls).is_empty()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.IDLE)
	assert_object(harness.session.observe().table).is_null()
	assert_int(harness.table.highest_step_id()).is_equal(0)
	return harness.setup


func test_h03_one_hand_is_the_default_and_ends_with_one_result() -> void:
	var setup: HandSetup = HandSetup.seeded(HandTestSupport.standard_ruleset(), 5, OPEN)
	assert_int(setup.length.kind).is_equal(MatchLength.Kind.ONE_HAND)
	var harness: HandHarness = HandHarness.started(setup)
	var result: MatchResult = harness.play_out()
	assert_int(harness.results.size()).is_equal(1)
	assert_int(result.hands_played).is_equal(1)
	assert_str(String(result.length.key())).is_equal("one_hand")
	assert_int(harness.table.count("show_table")).is_equal(1)


func test_h03_k09_a_fixed_count_plays_exactly_that_many_hands() -> void:
	var harness: HandHarness = HandHarness.started(
		HandTestSupport.seeded(5, MatchLength.fixed_hands(3))
	)
	var result: MatchResult = harness.play_out()
	assert_int(harness.results.size()).is_equal(1)
	assert_int(result.hands_played).is_equal(3)
	assert_int(harness.table.count("show_table")).is_equal(3)
	assert_int(harness.table.boards.size()).is_equal(3)
	assert_int(harness.lines.count(LessonLine.RESULT_HAND_SCORED)).is_equal(2)
	assert_int(harness.lines.count(LessonLine.RESULT_MATCH_OVER)).is_equal(1)
	(
		assert_array(
			harness.table.boards.map(func(board: ScoreBoard) -> bool: return board.match_over)
		)
		. contains_exactly([false, false, true])
	)
	var running: Array[int] = [0, 0, 0, 0]
	var ids: Array[String] = []
	var directions: Array[int] = []
	for record: HandRecord in result.hands:
		ids.append(String(record.hand_id))
		for seat: Hearts.Seat in Hearts.seats():
			running[seat] += record.score.points[seat]
		assert_array(record.totals_after).is_equal(running)
		assert_int(record.score.raw_total()).is_equal(26)
	for view: PassView in harness.table.pass_views:
		directions.append(view.direction)
	assert_array(ids).contains_exactly(
		["hearts.match/hand1", "hearts.match/hand2", "hearts.match/hand3"]
	)
	assert_array(directions).contains_exactly(
		[Hearts.PassDirection.LEFT, Hearts.PassDirection.RIGHT, Hearts.PassDirection.ACROSS]
	)
	assert_array(result.totals).is_equal(running)
	assert_array(result.score_deltas).is_equal(running)
	assert_int(result.boundary.next_hand_number).is_equal(4)
	assert_int(result.cues_of(NarrativeCue.QUEEN_TAKEN).size()).is_equal(3)
	assert_array(result.boundary.consumed_cue_ids).is_equal(result.cue_ids)
	assert_int(result.hands[1].deal.random_before).is_equal(result.hands[0].deal.random_after)
	assert_int(result.boundary.random_state).is_equal(result.hands[2].deal.random_after)


func test_k02_the_fourth_hand_of_a_match_has_no_pass() -> void:
	var harness: HandHarness = HandHarness.started(
		HandTestSupport.seeded(5, MatchLength.fixed_hands(4))
	)
	var result: MatchResult = harness.play_out()
	assert_int(result.hands_played).is_equal(4)
	assert_int(harness.table.count("enable_pass_input")).is_equal(3)
	assert_int(harness.table.count("animate_pass")).is_equal(3)
	assert_int(result.hands[3].actions.size()).is_equal(52)


func test_h03_k09_play_to_a_target_ends_at_the_first_hand_that_reaches_it() -> void:
	var ruleset: HeartsRuleset = HandTestSupport.ruleset_with(&"target_score", 40)
	var harness: HandHarness = HandHarness.started(
		HandSetup.seeded(ruleset, 5, Hearts.Visibility.CONCEALED, MatchLength.to_target())
	)
	var result: MatchResult = harness.play_out()
	assert_int(harness.results.size()).is_equal(1)
	assert_str(String(result.length.key())).is_equal("to_target")
	assert_int(result.hands_played).is_greater(1)
	var highest: int = result.totals.max()
	assert_int(highest).is_greater_equal(40)
	for index: int in range(result.hands_played - 1):
		var before_end: int = result.hands[index].totals_after.max()
		assert_int(before_end).is_less(40)
	var lowest: int = result.totals.min()
	for seat: Hearts.Seat in Hearts.seats():
		assert_bool(result.winners.has(seat)).is_equal(result.total(seat) == lowest)
	assert_array(Array(result.boundary.settings)).contains(["target_score=40"])


func test_k09_the_shipped_target_is_100() -> void:
	var harness: HandHarness = HandHarness.started(
		HandTestSupport.seeded(2, MatchLength.to_target())
	)
	var result: MatchResult = harness.play_out()
	var highest: int = result.totals.max()
	assert_int(highest).is_greater_equal(100)
	var before_end: int = result.hands[result.hands_played - 2].totals_after.max()
	assert_int(before_end).is_less(100)


func test_k10_seats_level_on_the_lowest_total_share_the_result() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var result: MatchResult = harness.play_out()
	assert_array(result.totals).contains_exactly([6, 3, 14, 3])
	assert_array(result.winners).contains_exactly([Hearts.Seat.EMILY, Hearts.Seat.JAMES])
	assert_bool(result.is_tie).is_true()
	assert_int(result.hands_played).is_equal(1)
	var board: ScoreBoard = harness.table.boards[0]
	assert_bool(board.is_tie).is_true()
	assert_str(HandText.match_result(board)).is_equal("Emily and James share the lowest score, 3.")


func test_k10_a_sole_low_total_is_one_winner_and_no_tie() -> void:
	var setup: HandSetup = HandTestSupport.seeded(7)
	setup.starting_totals = [5, 0, 0, 1]
	var harness: HandHarness = HandHarness.started(setup)
	var result: MatchResult = harness.play_out()
	assert_array(result.totals).contains_exactly([11, 3, 14, 4])
	assert_array(result.score_deltas).contains_exactly([6, 3, 14, 3])
	assert_array(result.winners).contains_exactly([Hearts.Seat.EMILY])
	assert_bool(result.is_tie).is_false()
	assert_str(HandText.match_result(harness.table.boards[0])).is_equal(
		"Emily wins with 3. Lowest score wins."
	)


## The same hand under both tie rules, from totals that leave Emily and
## James level on 3 with William over the target.
func test_k10_a_match_to_a_target_plays_on_while_the_lowest_are_level() -> void:
	for ties: HeartsPolicies.Ties in [HeartsPolicies.Ties.SHARED, HeartsPolicies.Ties.PLAY_ON]:
		var rules: HeartsRuleset = HandTestSupport.ruleset_with(&"ties", ties)
		var setup: HandSetup = HandSetup.seeded(rules, 7, OPEN, MatchLength.to_target())
		setup.starting_totals = [95, 0, 0, 0]
		var harness: HandHarness = HandHarness.started(setup)
		var result: MatchResult = harness.play_out()
		assert_array(result.hands[0].totals_after).contains_exactly([101, 3, 14, 3])
		var said: bool = false
		for line: LessonLine in harness.lines.lines:
			said = said or line.rule_text.ends_with(HandText.PLAYS_ON)
		if ties == HeartsPolicies.Ties.SHARED:
			assert_int(result.hands_played).is_equal(1)
			assert_array(result.winners).has_size(2)
			assert_bool(said).is_false()
		else:
			assert_int(result.hands_played).is_greater(1)
			assert_bool(result.is_tie).is_false()
			assert_bool(said).is_true()
			assert_bool(result.boundary.is_over_by_its_own_account()).is_true()
			assert_array(result.boundary.inconsistent_fields()).is_empty()


func test_k11_invalid_lengths_are_refused_before_dealing() -> void:
	for length: MatchLength in [MatchLength.fixed_hands(0), MatchLength.fixed_hands(-2), null]:
		var report: SetupReport = _refused(HandTestSupport.seeded(1, length))
		assert_array(report.errors).contains_exactly([Hearts.SetupError.INVALID_LENGTH])


func test_k11_a_target_no_total_can_reach_is_refused_as_a_conflict() -> void:
	var ruleset: HeartsRuleset = HandTestSupport.ruleset_with(&"heart_points", 0)
	ruleset.queen_of_spades_points = 0
	var report: SetupReport = _refused(HandSetup.seeded(ruleset, 1, OPEN, MatchLength.to_target()))
	assert_array(HandTestSupport.issue_texts(report)).contains_exactly(
		["endless_match target_score with heart_points"]
	)
	assert_str(HeartsSettingsText.issue_text(report.issues[0])).is_equal(
		(
			"Target score can never be reached while hearts and the queen of spades"
			+ " cost nothing. Change points for a heart."
		)
	)
	var one_hand: HandHarness = HandHarness.started(HandSetup.seeded(ruleset, 1, OPEN))
	assert_bool(one_hand.setup.is_ok()).is_true()
	assert_array(one_hand.play_out().totals).contains_exactly([0, 0, 0, 0])


func test_k11_invalid_rulesets_and_setups_are_refused_before_dealing() -> void:
	var lesson: HeartsRuleset = load(HeartsRuleset.LESSON_PATH)
	assert_array(_refused(HandSetup.seeded(lesson, 1, OPEN)).errors).contains_exactly(
		[Hearts.SetupError.INCOMPLETE_RULESET]
	)
	assert_array(_refused(HandSetup.seeded(null, 1, OPEN)).errors).contains_exactly(
		[Hearts.SetupError.MISSING_RULESET]
	)
	var unset: HeartsRuleset = HandTestSupport.ruleset_with(&"moon", 0)
	assert_array(_refused(HandSetup.seeded(unset, 1, OPEN)).errors).contains_exactly(
		[Hearts.SetupError.POLICY_UNSET]
	)
	assert_array(_refused(null).errors).contains_exactly([Hearts.SetupError.MISSING_SETUP])
	var hidden: HandSetup = HandTestSupport.seeded(1)
	hidden.set("visibility", 7)
	assert_array(_refused(hidden).errors).contains_exactly([Hearts.SetupError.INVALID_VISIBILITY])
	var numbered: HandSetup = HandTestSupport.seeded(1)
	numbered.first_hand_number = 0
	assert_array(_refused(numbered).errors).contains_exactly(
		[Hearts.SetupError.INVALID_HAND_NUMBER]
	)
	var totals: HandSetup = HandTestSupport.seeded(1)
	totals.starting_totals = [0, 0]
	assert_array(_refused(totals).errors).contains_exactly([Hearts.SetupError.WRONG_SEAT_COUNT])


func test_k11_bad_deals_and_long_scenarios_are_refused() -> void:
	var rules: HeartsRuleset = HandTestSupport.standard_ruleset()
	var short: HeartsDeal = HandTestSupport.deal(["2C", "3C", "4C", "5C"])
	assert_array(_refused(HandSetup.from_deal(rules, short, OPEN)).errors).contains_exactly(
		[Hearts.SetupError.INVALID_DEAL]
	)
	assert_array(_refused(HandSetup.from_deal(rules, null, OPEN)).errors).contains_exactly(
		[Hearts.SetupError.INVALID_DEAL]
	)
	var long: HandSetup = HandSetup.from_deal(rules, HandTestSupport.moon_deal(), OPEN)
	long.length = MatchLength.fixed_hands(2)
	assert_array(_refused(long).errors).contains_exactly(
		[Hearts.SetupError.SCENARIO_NEEDS_ONE_HAND]
	)
	assert_array(_refused(HandSetup.from_fixture(null, OPEN)).errors).contains_exactly(
		[Hearts.SetupError.MISSING_FIXTURE]
	)
	var bad: HeartsFixture = LessonTestSupport.copy_fixture()
	bad.ruleset.heart_points = -1
	assert_array(_refused(HandSetup.from_fixture(bad, OPEN)).errors).contains_exactly(
		[Hearts.SetupError.NEGATIVE_POINTS]
	)


func test_first_hand_number_chooses_the_first_pass() -> void:
	var setup: HandSetup = HandTestSupport.seeded(5)
	setup.first_hand_number = 3
	var harness: HandHarness = HandHarness.started(setup)
	assert_int(harness.table.pass_request.direction).is_equal(Hearts.PassDirection.ACROSS)
	assert_int(harness.table.pass_request.target).is_equal(Hearts.Seat.WILLIAM)
	assert_str(String(harness.session.observe().hand_id)).is_equal("hearts.match/hand3")
	assert_int(harness.play_out().boundary.next_hand_number).is_equal(4)


func test_every_pass_cycle_plays_through_the_session() -> void:
	var never: HeartsRuleset = HandTestSupport.ruleset_with(
		&"pass_cycle", HeartsPolicies.PassCycle.NONE
	)
	var quiet: HandHarness = HandHarness.started(
		HandSetup.seeded(never, 5, OPEN, MatchLength.fixed_hands(2))
	)
	assert_int(quiet.play_out().hands_played).is_equal(2)
	assert_int(quiet.table.count("enable_pass_input")).is_equal(0)
	var left: HandHarness = HandHarness.started(
		HandSetup.seeded(
			HandTestSupport.ruleset_with(&"pass_cycle", HeartsPolicies.PassCycle.ALWAYS_LEFT),
			5,
			OPEN,
			MatchLength.fixed_hands(4)
		)
	)
	left.play_out()
	assert_int(left.table.pass_views.size()).is_equal(4)
	for view: PassView in left.table.pass_views:
		assert_int(view.direction).is_equal(Hearts.PassDirection.LEFT)
