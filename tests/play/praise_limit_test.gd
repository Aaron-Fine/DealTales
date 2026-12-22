# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The praise limit of a hand counts for the hand the audience saw, however
## often it is dealt: a restart or a resume does not earn a second line.
## J3 of the judge review.

const Review = preload("res://addons/dealtales/play/hand_review.gd")
const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const SEED: int = StandoutScript.TWO_IN_A_HAND


func _script() -> Array[HandAction]:
	return StandoutScript.learner_actions(StandoutScript.headless(StandoutScript.setup(SEED, OPEN)))


## A session in which William has praised the duck of trick 5 and the
## learner has advanced past the line. The second standout, in trick 7, is
## still to come.
func _after_first_praise() -> HandHarness:
	var harness: HandHarness = HandHarness.started(StandoutScript.setup(SEED, OPEN))
	var todo: Array[HandAction] = _script()
	assert_bool(StandoutScript.follow_to_praise(harness, todo)).is_true()
	assert_int(harness.table.collected.size()).is_equal(4)
	assert_int(harness.session.observe().trick.size()).is_equal(4)
	harness.lines.advance()
	assert_int(harness.table.collected.size()).is_equal(5)
	return harness


func test_j3_a_restart_does_not_earn_the_hand_a_second_praise() -> void:
	var harness: HandHarness = _after_first_praise()
	harness.session.restart()
	var result: MatchResult = StandoutScript.follow(harness, _script())
	assert_object(result).is_not_null()
	# Trick 7's standout is fresh this time. The hand has had its praise.
	var fresh: int = 0
	for beat: CueBeat in harness.beats:
		for cue: NarrativeCue in beat.fresh:
			if cue.kind == NarrativeCue.STANDOUT_PLAY:
				fresh += 1
	assert_int(fresh).is_equal(2)
	assert_int(StandoutScript.praise_lines(harness).size()).is_equal(1)
	assert_int(result.boundary.praise_count).is_equal(1)


func test_j3_a_resume_does_not_earn_the_hand_a_second_praise() -> void:
	var first: HandHarness = _after_first_praise()
	var text: String = JSON.stringify(first.session.boundary().to_data())
	first.session.close()
	var parsed: Dictionary = JSON.parse_string(text)
	var mark: HandBoundary = HandBoundary.from_data(parsed)
	assert_array(mark.problems).is_empty()
	assert_int(mark.praise_in_hand).is_equal(1)
	var resumed: HandHarness = HandHarness.started(HandSetup.resuming(mark))
	assert_bool(resumed.setup.is_ok()).is_true()
	var result: MatchResult = StandoutScript.follow(resumed, _script())
	assert_object(result).is_not_null()
	assert_array(StandoutScript.praise_lines(resumed)).is_empty()
	assert_int(result.boundary.praise_count).is_equal(1)
	# The count is the hand's own: once the hand is over it is zero again.
	assert_int(result.boundary.praise_in_hand).is_equal(0)


func test_j3_the_next_hand_has_its_own_share() -> void:
	var harness: HandHarness = StandoutScript.played(
		StandoutScript.TWO_HANDS, OPEN, Commentary.Level.FULL, 3
	)
	assert_int(StandoutScript.praise_lines(harness).size()).is_equal(2)
	for mark: HandBoundary in harness.boundaries:
		assert_int(mark.praise_in_hand).is_equal(0)


## J6 of the judge review. What a setup accepts, a snapshot can carry: the
## two share one bound for each number.
func test_j6_setup_and_snapshot_share_their_bounds() -> void:
	var too_many: HandSetup = HandTestSupport.seeded(3)
	too_many.praise_voices = PraiseVoices.of([3, 3, 3], 1048577)
	assert_array(too_many.validate().errors).contains_exactly([Hearts.SetupError.INVALID_PRAISE])
	var over: HandSetup = HandTestSupport.seeded(3)
	over.praise_voices = PraiseVoices.of([3, 3, 3], PraiseVoices.MAX_PER_HAND + 1)
	assert_array(over.validate().errors).contains_exactly([Hearts.SetupError.INVALID_PRAISE])
	var counted: HandSetup = HandTestSupport.seeded(3)
	counted.praise_count = HandBoundary.MAX_COUNT + 1
	assert_array(counted.validate().errors).contains_exactly([Hearts.SetupError.INVALID_PRAISE])
	for index: int in range(3):
		var values: Array[int] = [0, 0, 3]
		values[index] = CueThresholds.MAX_POINTS + 1
		var steep: HandSetup = HandTestSupport.seeded(3)
		steep.cue_thresholds = CueThresholds.of(values[0], values[1], values[2])
		assert_array(steep.validate().errors).contains_exactly(
			[Hearts.SetupError.INVALID_THRESHOLD]
		)
	var late: HandSetup = HandTestSupport.seeded(3)
	late.first_hand_number = HandBoundary.MAX_COUNT + 1
	assert_array(late.validate().errors).contains_exactly([Hearts.SetupError.INVALID_HAND_NUMBER])
	# The largest values a setup accepts come back from plain data whole.
	var edge: HandSetup = HandTestSupport.seeded(3, MatchLength.fixed_hands(2))
	edge.praise_voices = PraiseVoices.of([4, 0, 2], PraiseVoices.MAX_PER_HAND)
	edge.praise_count = HandBoundary.MAX_COUNT
	edge.praise_last = [4, 0, 2]
	edge.cue_thresholds = CueThresholds.of(
		CueThresholds.MAX_POINTS, CueThresholds.MAX_POINTS, CueThresholds.MAX_POINTS
	)
	edge.first_hand_number = HandBoundary.MAX_COUNT - 1
	assert_bool(edge.validate().is_ok()).is_true()
	var runner: HeartsRunner = HeartsRunner.new()
	assert_object(runner.run(edge)).is_not_null()
	for written: HandBoundary in runner.boundaries:
		var text: String = JSON.stringify(written.to_data())
		var parsed: Dictionary = JSON.parse_string(text)
		var read: HandBoundary = HandBoundary.from_data(parsed)
		assert_array(Array(read.problem_fields)).is_empty()
		assert_str(read.teaching_fingerprint()).is_equal(written.teaching_fingerprint())


func test_review_discloses_only_after_score_and_disables_standouts_on_redeal() -> void:
	for mode: Hearts.Visibility in [OPEN, Hearts.Visibility.CONCEALED]:
		var setup: HandSetup = StandoutScript.setup(SEED, mode)
		setup.allow_review = true
		var harness: HandHarness = HandHarness.started(setup)
		assert_object(harness.session.review()).is_null()
		var original: MatchResult = StandoutScript.follow(harness, _script())
		assert_int(StandoutScript.praise_lines(harness).size()).is_equal(1)
		var review: Review = harness.session.review()
		assert_str(review.hand_id).is_equal(original.hands[0].hand_id)
		assert_int(review.steps.size()).is_equal(13)
		for giver: Hearts.Seat in Hearts.seats():
			var receiver: Hearts.Seat = review.exchange.target(giver)
			for card: PlayingCard in review.exchange.given(giver):
				assert_bool(review.initial[giver].has(card)).is_true()
				assert_bool(review.steps[0].hands[receiver].has(card)).is_true()
		for step: Review.Step in review.steps:
			assert_int(step.reasons.size()).is_equal(3)
			for play: TrickPlay in step.trick.plays:
				assert_bool(step.hands[play.seat].has(play.card)).is_true()
				if not Hearts.is_learner(play.seat):
					assert_object(step.reasons[play.seat].decision.card).is_same(play.card)
					assert_str(step.reasons[play.seat].sentence).contains(
						HandText.seat_name(play.seat)
					)
		harness.session.restart()
		assert_object(harness.session.review()).is_null()
		var mark: HandBoundary = HandBoundary.from_data(harness.session.boundary().to_data())
		var resumed: HandHarness = HandHarness.started(HandSetup.resuming(mark))
		for replay: HandHarness in [harness, resumed]:
			var result: MatchResult = StandoutScript.follow(replay, _script())
			for cue: NarrativeCue in result.hands[0].cues:
				assert_str(cue.kind).is_not_equal(NarrativeCue.STANDOUT_PLAY)
		assert_array(StandoutScript.praise_lines(resumed)).is_empty()
		assert_object(resumed.session.review()).is_null()


func test_second_deal_is_marked_before_the_host_receives_it() -> void:
	var setup: HandSetup = StandoutScript.setup(
		StandoutScript.TWO_HANDS, OPEN, Commentary.Level.FULL, 2
	)
	setup.allow_review = true
	var script: MatchResult = StandoutScript.headless(setup)
	var harness: HandHarness = HandHarness.started(setup)
	StandoutScript.follow(harness, StandoutScript.learner_actions(script))
	assert_int(StandoutScript.praise_lines(harness).size()).is_equal(2)
	assert_object(harness.session.review()).is_not_null()
	harness.boundaries.clear()
	setup.first_hand_number += 4
	harness.session.start(setup)
	StandoutScript.follow(harness, StandoutScript.learner_actions(script))
	var mark: HandBoundary = HandBoundary.from_data(harness.boundaries[0].to_data())
	assert_bool(mark.reviewed).is_true()
	var resumed: HandSetup = HandSetup.resuming(mark)
	var replay: HandHarness = HandHarness.started(resumed)
	var result: MatchResult = StandoutScript.follow(
		replay, StandoutScript.learner_actions(StandoutScript.headless(resumed))
	)
	assert_array(StandoutScript.standouts(result)).is_empty()
	assert_array(StandoutScript.praise_lines(replay)).is_empty()
