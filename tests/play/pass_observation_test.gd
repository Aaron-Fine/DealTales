# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## What a port sees when it looks at the session from inside the calls
## that follow the learner's pass. The exchange is shown by the pass
## animation and by nothing before it. M4 of the headless review, ADR 002.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER

var _seen: Array[String] = []
var _leaders: Array[bool] = []
var _harness: HandHarness


func _look() -> void:
	var seen: HandObservation = _harness.session.observe()
	_seen.append(str(seen.table.seats[LEARNER].cards))
	_leaders.append(seen.table.has_leader)


func test_m4_nothing_shows_the_exchange_before_the_pass_is_animated() -> void:
	for visibility: Hearts.Visibility in [Hearts.Visibility.CONCEALED, Hearts.Visibility.OPEN]:
		_seen.clear()
		_leaders.clear()
		_harness = HandHarness.started(
			HandTestSupport.seeded(7, MatchLength.one_hand(), visibility)
		)
		assert_bool(_harness.run_until(HandObservation.Phase.PASS_INPUT)).is_true()
		var dealt: HandObservation = _harness.session.observe()
		var held: String = str(dealt.table.seats[LEARNER].cards)
		assert_bool(dealt.table.has_leader).is_false()
		_harness.table.hooks["lock_input"] = _look
		_harness.lines.hooks["dismiss"] = _look
		_harness.table.hooks["clear_highlights"] = _look
		_harness.table.hooks["animate_pass"] = _look
		assert_bool(_harness.act()).is_true()
		assert_int(_seen.size()).is_equal(4)
		# Inside lock_input, dismiss and clear_highlights: the hand as dealt
		# and no leader.
		for index: int in range(3):
			assert_str(_seen[index]).is_equal(held)
			assert_bool(_leaders[index]).is_false()
		# The animation is the reveal.
		assert_str(_seen[3]).is_not_equal(held)
		assert_bool(_leaders[3]).is_true()
