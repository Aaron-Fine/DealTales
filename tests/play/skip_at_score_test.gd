# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Hurrying to the learner's turn skips the talk between turns. It never
## skips the score or the line about the hand that follows it. M5 of the
## headless review.

const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const FULL: Commentary.Level = Commentary.Level.FULL
const SEED: int = 3


## A first hand that ends with a cue line at the full level.
func _at_score() -> HandHarness:
	var harness: HandHarness = HandHarness.started(
		TeachingTestSupport.setup(SEED, OPEN, FULL, MatchLength.fixed_hands(2))
	)
	harness.play_to_score()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.HAND_RESULT_LINE)
	return harness


func _line_after_score(harness: HandHarness) -> String:
	harness.lines.advance()
	if harness.phase() != HandObservation.Phase.TEACHING_LINE:
		return ""
	return String(harness.lines.current.key)


func test_m5_the_hand_has_a_line_after_its_score() -> void:
	assert_str(_line_after_score(_at_score())).is_equal(String(LessonLine.CUE_LEAD_CHANGE))


func test_m5_a_skip_while_the_score_is_up_keeps_the_line_after_it() -> void:
	var harness: HandHarness = _at_score()
	harness.session.skip_to_learner()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.HAND_RESULT_LINE)
	assert_str(_line_after_score(harness)).is_equal(String(LessonLine.CUE_LEAD_CHANGE))
	# The next hand follows as always.
	harness.lines.advance()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	assert_int(harness.session.observe().hand_number).is_equal(2)


func test_m5_a_skip_before_the_last_trick_ends_keeps_the_score_and_its_line() -> void:
	var harness: HandHarness = HandHarness.started(
		TeachingTestSupport.setup(SEED, OPEN, FULL, MatchLength.fixed_hands(2))
	)
	var guard: int = 0
	while harness.table.collected.size() < 12 and guard < 400:
		guard += 1
		if not harness.run_until(HandObservation.Phase.LEARNER_INPUT):
			break
		harness.act()
	harness.run()
	harness.act()
	harness.session.skip_to_learner()
	harness.play_to_score()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.HAND_RESULT_LINE)
	assert_str(_line_after_score(harness)).is_equal(String(LessonLine.CUE_LEAD_CHANGE))
