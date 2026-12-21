# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Checks of the checks: the comparisons other tests and the random runs
## lean on. L8, L9 and L10 of the headless review.

const RESUME_EVERY: int = 20


func test_l8_the_random_resume_sweep_samples_every_boundary_and_first_hand() -> void:
	# The sweep resumes every twentieth run. Whatever the stride, both
	# boundaries of a three-hand match and all four first hands come up.
	for stride: int in [RESUME_EVERY, 9, 1]:
		var points: Dictionary[int, int] = {}
		var firsts: Dictionary[int, int] = {}
		for sample: int in range(60):
			var run_index: int = sample * stride
			points[ResumeCheck.resume_point(run_index)] = 1
			firsts[ResumeCheck.setup_for(run_index).first_hand_number] = 1
		var seen_points: Array[int] = points.keys()
		var seen_firsts: Array[int] = firsts.keys()
		seen_points.sort()
		seen_firsts.sort()
		assert_array(seen_points).is_equal([0, 1])
		assert_array(seen_firsts).is_equal([1, 2, 3, 4])
	# And a resume after the second hand really is one.
	var late: int = -1
	for run_index: int in range(0, 400, RESUME_EVERY):
		if ResumeCheck.resume_point(run_index) == 1:
			late = run_index
			break
	assert_int(late).is_greater_equal(0)
	assert_str(ResumeCheck.check_run(late)).is_empty()


func test_l9_a_cue_fingerprint_tells_apart_penalty_release_and_evidence() -> void:
	var hand: StringName = &"evening/hand1"
	var william: Hearts.Seat = Hearts.Seat.WILLIAM
	var five: NarrativeCue = NarrativeCue.scored(NarrativeCue.MOON_SHOT, hand, william)
	var six: NarrativeCue = NarrativeCue.scored(NarrativeCue.MOON_SHOT, hand, william)
	five.with_penalty(5)
	six.with_penalty(6)
	assert_str(five.id).is_equal(six.id)
	assert_str(five.fingerprint()).is_not_equal(six.fingerprint())
	assert_str(five.fingerprint()).contains("pen=5")
	assert_str(five.fingerprint()).contains(
		"at=%d ev=%d" % [NarrativeCue.Release.AFTER_SCORE_DISPLAY, five.evidence]
	)
	# Every cue of a played match carries all three in its fingerprint.
	var runner: HeartsRunner = HeartsRunner.new()
	var result: MatchResult = runner.run(HandTestSupport.seeded(23, MatchLength.fixed_hands(2)))
	assert_int(result.cues.size()).is_greater(3)
	for cue: NarrativeCue in result.cues:
		assert_str(cue.fingerprint()).contains(
			"pen=%d at=%d ev=%d" % [cue.penalty, cue.release, cue.evidence]
		)


func test_l10_a_refused_run_leaves_no_boundaries_of_the_run_before() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	assert_object(runner.run(HandTestSupport.seeded(4, MatchLength.fixed_hands(2)))).is_not_null()
	assert_int(runner.boundaries.size()).is_equal(2)
	var invalid: HandSetup = HandTestSupport.seeded(4)
	invalid.first_hand_number = 0
	assert_object(runner.run(invalid)).is_null()
	assert_str(runner.failure).is_not_empty()
	assert_array(runner.boundaries).is_empty()
