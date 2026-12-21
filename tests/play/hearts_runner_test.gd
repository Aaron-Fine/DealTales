# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The headless runner: the same typed result as a session, determinism per
## ruleset, seed and actions, and scripted learner actions. Groundwork for
## H01.


func _learner_actions(result: MatchResult) -> Array[HandAction]:
	var actions: Array[HandAction] = []
	for record: HandRecord in result.hands:
		for action: HandAction in record.actions:
			if action.seat == Hearts.Seat.LEARNER:
				actions.append(action)
	return actions


func test_same_ruleset_seed_and_actions_give_the_same_history_and_result() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	for seed_value: int in [0, 1, 99, -4]:
		var first: MatchResult = runner.run(HandTestSupport.seeded(seed_value))
		var second: MatchResult = HeartsRunner.new().run(HandTestSupport.seeded(seed_value))
		assert_str(runner.failure).is_empty()
		assert_str(second.fingerprint()).is_equal(first.fingerprint())
		assert_int(first.hands[0].actions.size()).is_equal(56)
	var one: MatchResult = runner.run(HandTestSupport.seeded(1))
	var two: MatchResult = runner.run(HandTestSupport.seeded(2))
	assert_str(two.fingerprint()).is_not_equal(one.fingerprint())


func test_a_different_ruleset_on_the_same_seed_is_a_different_game() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	var standard: MatchResult = runner.run(HandTestSupport.seeded(4))
	var no_pass: HeartsRuleset = HandTestSupport.ruleset_with(
		&"pass_cycle", HeartsPolicies.PassCycle.NONE
	)
	var setup: HandSetup = HandSetup.seeded(no_pass, 4, Hearts.Visibility.CONCEALED)
	var first: MatchResult = runner.run(setup)
	var second: MatchResult = runner.run(setup)
	assert_str(second.fingerprint()).is_equal(first.fingerprint())
	assert_str(first.hands[0].deal.fingerprint()).is_equal(standard.hands[0].deal.fingerprint())
	assert_int(first.hands[0].actions.size()).is_equal(52)
	assert_str(first.fingerprint()).is_not_equal(standard.fingerprint())


func test_runner_and_session_agree_on_the_same_deal_and_actions() -> void:
	for length: MatchLength in [MatchLength.one_hand(), MatchLength.fixed_hands(3)]:
		for visibility: Hearts.Visibility in [Hearts.Visibility.OPEN, Hearts.Visibility.CONCEALED]:
			var harness: HandHarness = HandHarness.started(
				HandTestSupport.seeded(12, length, visibility)
			)
			var shown: MatchResult = harness.play_out()
			var runner: HeartsRunner = HeartsRunner.new()
			var headless: MatchResult = runner.run(
				HandTestSupport.seeded(12, length, visibility), _learner_actions(shown)
			)
			assert_str(runner.failure).is_empty()
			assert_str(headless.fingerprint()).is_equal(shown.fingerprint())
			assert_array(headless.totals).is_equal(shown.totals)
			assert_array(headless.cue_ids).is_equal(shown.cue_ids)
			# H01: the host's snapshot after each hand is the same too.
			assert_int(runner.boundaries.size()).is_equal(harness.boundaries.size())
			for index: int in range(runner.boundaries.size()):
				assert_str(runner.boundaries[index].fingerprint()).is_equal(
					harness.boundaries[index].fingerprint()
				)
				# Only what the learner was told differs: the session's
				# learner has acted on prompts and the runner has none.
				assert_array(runner.boundaries[index].introduced_concepts).is_empty()
				assert_array(runner.boundaries[index].consumed_cue_ids).is_equal(
					harness.boundaries[index].consumed_cue_ids
				)


func test_h01_profiles_commentary_and_a_resume_leave_runner_and_session_agreeing() -> void:
	var setup: HandSetup = TeachingTestSupport.setup(
		21, Hearts.Visibility.OPEN, Commentary.Level.FULL, MatchLength.fixed_hands(3)
	)
	var harness: HandHarness = HandHarness.started(setup)
	var shown: MatchResult = harness.play_out()
	var runner: HeartsRunner = HeartsRunner.new()
	var headless: MatchResult = runner.run(
		TeachingTestSupport.setup(
			21, Hearts.Visibility.OPEN, Commentary.Level.FULL, MatchLength.fixed_hands(3)
		),
		_learner_actions(shown)
	)
	# The table talked and the runner did not. The game is the same.
	assert_str(headless.fingerprint()).is_equal(shown.fingerprint())
	assert_array(headless.cue_ids).is_equal(shown.cue_ids)
	assert_str(headless.boundary.profiles.fingerprint()).is_equal(
		ProfileAssignment.teaching().fingerprint()
	)
	assert_int(headless.boundary.commentary).is_equal(Commentary.Level.FULL)
	# From the session's snapshot after hand 1 the runner plays the rest.
	var later: HeartsRunner = HeartsRunner.new()
	var second_hand: Array[HandAction] = []
	for record: HandRecord in shown.hands.slice(1):
		for action: HandAction in record.actions:
			if action.seat == Hearts.Seat.LEARNER:
				second_hand.append(action)
	var rest: MatchResult = later.run(HandSetup.resuming(harness.boundaries[0]), second_hand)
	assert_str(later.failure).is_empty()
	assert_array(rest.totals).is_equal(shown.totals)
	assert_str(rest.hands[0].fingerprint()).is_equal(shown.hands[1].fingerprint())
	assert_str(rest.boundary.fingerprint()).is_equal(shown.boundary.fingerprint())


func test_generated_matches_resume_exactly_from_a_stored_snapshot() -> void:
	var failures: Array[String] = []
	for run_index: int in range(0, 432, 9):
		var failure: String = ResumeCheck.check_run(run_index)
		if failure != "":
			failures.append(failure.left(300))
	assert_array(failures).is_empty()


func test_scripted_learner_actions_are_played_then_the_bot_takes_over() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	var free: MatchResult = runner.run(HandTestSupport.seeded(12))
	var deal: HeartsDeal = free.hands[0].deal
	var passed: Array[PlayingCard] = deal.hand(Hearts.Seat.LEARNER).slice(0, 3)
	var script: Array[HandAction] = [
		HandAction.new(HandAction.Kind.PASS, Hearts.Seat.LEARNER, passed)
	]
	var scripted: MatchResult = runner.run(HandTestSupport.seeded(12), script)
	assert_str(runner.failure).is_empty()
	var learner_pass: HandAction = _learner_actions(scripted)[0]
	assert_array(learner_pass.cards).is_equal(passed)
	assert_int(scripted.hands[0].actions.size()).is_equal(56)
	assert_int(script.size()).is_equal(1)


func test_a_refused_scripted_action_stops_the_run_and_says_why() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	var two: Array[PlayingCard] = HandTestSupport.cards("2C 3C")
	var bad_pass: Array[HandAction] = [
		HandAction.new(HandAction.Kind.PASS, Hearts.Seat.LEARNER, two)
	]
	assert_object(runner.run(HandTestSupport.seeded(12), bad_pass)).is_null()
	assert_str(runner.failure).is_equal("hearts.match/hand1: pass refused, pass_wrong_count")
	var free: MatchResult = runner.run(HandTestSupport.seeded(12))
	var script: Array[HandAction] = _learner_actions(free)
	var wrong: Array[PlayingCard] = [script[2].cards[0]]
	script[1] = HandAction.new(HandAction.Kind.PLAY, Hearts.Seat.LEARNER, wrong)
	assert_object(runner.run(HandTestSupport.seeded(12), script)).is_null()
	assert_str(runner.failure).contains("refused")
	assert_object(runner.run(HandTestSupport.seeded(12))).is_not_null()
	assert_str(runner.failure).is_empty()


func test_l3_a_scripted_action_must_be_the_learners_and_of_the_kind_due() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	var free: MatchResult = runner.run(HandTestSupport.seeded(12))
	var script: Array[HandAction] = _learner_actions(free)
	var as_william: Array[HandAction] = [
		HandAction.new(HandAction.Kind.PASS, Hearts.Seat.WILLIAM, script[0].cards)
	]
	assert_object(runner.run(HandTestSupport.seeded(12), as_william)).is_null()
	assert_str(runner.failure).is_equal(
		"hearts.match/hand1: a learner pass is due but the script names william"
	)
	var play_first: Array[HandAction] = [script[1]]
	assert_object(runner.run(HandTestSupport.seeded(12), play_first)).is_null()
	assert_str(runner.failure).is_equal(
		"hearts.match/hand1: a pass is due but the script holds '%s'" % script[1]
	)
	var pass_twice: Array[HandAction] = [script[0], script[0]]
	assert_object(runner.run(HandTestSupport.seeded(12), pass_twice)).is_null()
	assert_str(runner.failure).starts_with("hearts.match/hand1: a play is due but the script holds")
	var two_cards: Array[HandAction] = [
		script[0], HandAction.new(HandAction.Kind.PLAY, Hearts.Seat.LEARNER, script[0].cards)
	]
	assert_object(runner.run(HandTestSupport.seeded(12), two_cards)).is_null()
	assert_str(runner.failure).starts_with("hearts.match/hand1: a play names one card")
	var as_emily: Array[HandAction] = [
		script[0], HandAction.new(HandAction.Kind.PLAY, Hearts.Seat.EMILY, script[1].cards)
	]
	assert_object(runner.run(HandTestSupport.seeded(12), as_emily)).is_null()
	assert_str(runner.failure).is_equal(
		"hearts.match/hand1: a learner play is due but the script names emily"
	)
	var holes: Array[HandAction] = [null]
	assert_object(runner.run(HandTestSupport.seeded(12), holes)).is_null()
	assert_str(runner.failure).contains("the script holds no action")
	assert_str(runner.run(HandTestSupport.seeded(12), script).fingerprint()).is_equal(
		free.fingerprint()
	)


func test_an_invalid_setup_returns_no_result_and_a_report() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	assert_object(runner.run(HandTestSupport.seeded(1, MatchLength.fixed_hands(0)))).is_null()
	assert_bool(runner.report.has_error(Hearts.SetupError.INVALID_LENGTH)).is_true()
	assert_str(runner.failure).starts_with("invalid setup")
	assert_object(runner.run(null)).is_null()


func test_every_length_ends_with_one_result_headlessly() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	assert_int(runner.run(HandTestSupport.seeded(3)).hands_played).is_equal(1)
	(
		assert_int(runner.run(HandTestSupport.seeded(3, MatchLength.fixed_hands(5))).hands_played)
		. is_equal(5)
	)
	var target: MatchResult = runner.run(HandTestSupport.seeded(3, MatchLength.to_target()))
	var highest: int = target.totals.max()
	assert_int(highest).is_greater_equal(100)
	assert_int(target.cues_of(NarrativeCue.QUEEN_TAKEN).size()).is_equal(target.hands_played)
	var scenario: MatchResult = runner.run(
		HandSetup.from_fixture(LessonTestSupport.load_fixture(), Hearts.Visibility.OPEN)
	)
	assert_int(scenario.hands[0].tricks.size()).is_equal(4)
