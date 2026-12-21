# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Restart, close and re-entrant ports: a restart replays the same deal
## from any moment, stale reports cannot reach it, a port may restart or
## close from inside any request, and a closed session leaves nothing.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER


func _dealt(harness: HandHarness) -> String:
	var view: TableSnapshot = harness.table.shown[harness.table.shown.size() - 1]
	return HandTestSupport.ids(view.seats[LEARNER].cards)


func test_restart_mid_pass_deals_the_same_hand_and_asks_again() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var first_digest: String = harness.digest()
	var dealt: String = _dealt(harness)
	var stale_step: int = harness.table.pass_step_id
	var own: Array[PlayingCard] = harness.table.pass_request.cards
	harness.table.choose_pass("%s %s" % [own[0], own[1]])
	harness.session.restart()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	assert_str(_dealt(harness)).is_equal(dealt)
	assert_str(harness.digest()).is_equal(first_digest)
	assert_int(harness.session.observe().refusal_count).is_equal(0)
	assert_int(harness.table.pass_step_id).is_greater(stale_step)
	var ids: Array[StringName] = [own[0].id, own[1].id, own[2].id]
	harness.table.report_pass_chosen(stale_step, ids)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	assert_int(harness.table.count("animate_pass")).is_equal(0)


func test_restart_during_the_pass_animation_undoes_the_exchange() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var first_digest: String = harness.digest()
	var dealt: String = _dealt(harness)
	harness.act()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_ANIMATING)
	harness.session.restart()
	harness.table.finish_pass()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	assert_str(_dealt(harness)).is_equal(dealt)
	assert_str(harness.digest()).is_equal(first_digest)
	assert_int(harness.table.animations.size()).is_equal(0)


func test_restart_mid_trick_replays_the_same_deal_to_the_same_result() -> void:
	var reference: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var expected: MatchResult = reference.play_out()
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	harness.act()
	for _turn: int in range(5):
		harness.run()
		harness.act()
	assert_int(harness.table.animations.size()).is_greater(8)
	var stale_input: int = harness.table.input_step_id
	var stale_animation: int = harness.table.animation_step_id
	harness.session.restart()
	assert_int(harness.table.count("show_table")).is_equal(2)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	assert_array(harness.session.observe().trick).is_empty()
	assert_int(harness.session.observe().tricks_settled).is_equal(0)
	assert_array(harness.session.observe().cue_ids).is_empty()
	harness.table.report_play_animated(stale_animation)
	harness.table.report_card_chosen(stale_input, &"2C")
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	harness.table.animations.clear()
	var replayed: MatchResult = harness.play_out()
	assert_str(replayed.fingerprint()).is_equal(expected.fingerprint())
	assert_int(harness.results.size()).is_equal(1)


func test_restart_during_a_card_animation_drops_the_landing() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	harness.act()
	harness.table.finish_pass()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.ANIMATING)
	var stale: int = harness.table.animation_step_id
	harness.session.restart()
	var plays: int = harness.table.animations.size()
	harness.table.report_play_animated(stale)
	assert_int(harness.table.animations.size()).is_equal(plays)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)


func test_restart_at_the_score_line_takes_the_hand_back() -> void:
	var harness: HandHarness = HandHarness.started(
		HandTestSupport.seeded(7, MatchLength.fixed_hands(2))
	)
	harness.play_to_score()
	var stale: int = harness.lines.current_step_id
	harness.session.restart()
	harness.lines.report_advanced(stale)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	assert_int(harness.session.observe().hand_number).is_equal(1)
	assert_array(harness.session.observe().totals).contains_exactly([0, 0, 0, 0])
	var result: MatchResult = harness.play_out()
	assert_int(result.hands_played).is_equal(2)
	assert_int(harness.results.size()).is_equal(1)


func test_restart_in_the_second_hand_keeps_the_first_hand_and_its_cues() -> void:
	var reference: HandHarness = HandHarness.started(
		HandTestSupport.seeded(7, MatchLength.fixed_hands(2))
	)
	var expected: MatchResult = reference.play_out()
	var harness: HandHarness = HandHarness.started(
		HandTestSupport.seeded(7, MatchLength.fixed_hands(2))
	)
	harness.play_to_score()
	harness.lines.advance()
	assert_int(harness.session.observe().hand_number).is_equal(2)
	var second_deal: String = _dealt(harness)
	harness.act()
	for _turn: int in range(6):
		harness.run()
		harness.act()
	harness.session.restart()
	assert_int(harness.session.observe().hand_number).is_equal(2)
	assert_str(_dealt(harness)).is_equal(second_deal)
	assert_array(harness.session.observe().totals).is_equal(expected.hands[0].totals_after)
	assert_str(harness.play_out().fingerprint()).is_equal(expected.fingerprint())


func test_restart_after_the_match_replays_its_last_hand_and_finishes_again() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var first: MatchResult = harness.play_out()
	harness.session.restart()
	assert_object(harness.session.result()).is_null()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	var second: MatchResult = harness.play_out()
	assert_int(harness.results.size()).is_equal(2)
	assert_str(second.fingerprint()).is_equal(first.fingerprint())
	assert_int(second.cues_of(NarrativeCue.QUEEN_TAKEN).size()).is_equal(1)
	assert_array(second.cue_ids).is_equal(first.cue_ids)


func test_restart_before_start_and_after_close_does_nothing() -> void:
	var harness: HandHarness = HandHarness.new()
	harness.session.restart()
	assert_array(harness.table.calls).is_empty()
	harness.session.close()
	harness.session.restart()
	assert_bool(harness.session.start(HandTestSupport.seeded(1)).is_ok()).is_true()
	assert_array(harness.table.calls).is_empty()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.CLOSED)


func test_close_releases_the_ports_and_ignores_everything_after() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	harness.act()
	harness.run()
	harness.table.calls.clear()
	harness.lines.calls.clear()
	harness.session.close()
	assert_array(harness.lines.calls).contains_exactly(["dismiss"])
	assert_array(harness.table.calls).contains_exactly(["lock_input", "clear_highlights"])
	assert_int(harness.phase()).is_equal(HandObservation.Phase.CLOSED)
	for port_signal: Signal in [
		harness.table.card_chosen,
		harness.table.play_animated,
		harness.table.pass_chosen,
		harness.table.pass_animated,
		harness.table.trick_collected,
		harness.lines.advanced,
	]:
		assert_array(port_signal.get_connections()).is_empty()
	harness.table.calls.clear()
	harness.table.choose(harness.table.legal_ids()[0])
	harness.table.finish_animation()
	harness.lines.advance()
	harness.session.close()
	assert_array(harness.table.calls).is_empty()
	assert_int(harness.results.size()).is_equal(0)


func test_a_port_may_restart_from_inside_any_request() -> void:
	var methods: Array[String] = [
		"show_table",
		"raise_highlights",
		"clear_highlights",
		"enable_pass_input",
		"lock_input",
		"animate_pass",
		"enable_input",
		"animate_play",
		"collect_trick",
		"show_scores",
	]
	var expected: MatchResult = HandHarness.started(HandTestSupport.seeded(7)).play_out()
	for method: String in methods:
		var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
		harness.act()
		harness.run()
		harness.table.hooks[method] = harness.session.restart
		var shows: int = harness.table.count("show_table")
		if ["show_table", "enable_pass_input", "animate_pass"].has(method):
			harness.session.restart()
			shows += 1
		harness.play_to_score()
		(
			assert_bool(harness.table.hooks.has(method))
			. override_failure_message("the hook in %s never ran" % method)
			. is_false()
		)
		assert_int(harness.table.count("show_table")).is_greater(shows)
		harness.lines.advance()
		assert_int(harness.results.size()).is_equal(1)
		(
			assert_str(harness.results[0].fingerprint())
			. override_failure_message("restart inside %s changed the result" % method)
			. is_equal(expected.fingerprint())
		)


func test_a_port_may_close_from_inside_any_request() -> void:
	var methods: Array[String] = [
		"raise_highlights",
		"clear_highlights",
		"lock_input",
		"enable_input",
		"animate_play",
		"collect_trick",
		"show_scores",
	]
	for method: String in methods:
		var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
		harness.act()
		harness.run()
		harness.table.hooks[method] = harness.session.close
		harness.play_to_score()
		harness.lines.advance()
		assert_bool(harness.table.hooks.has(method)).is_false()
		assert_int(harness.phase()).is_equal(HandObservation.Phase.CLOSED)
		assert_int(harness.results.size()).is_equal(0)
		var closed_at: int = harness.table.calls.rfind(method)
		var later: Array[String] = harness.table.calls.slice(closed_at + 1)
		for later_call: String in later:
			assert_bool(["lock_input", "clear_highlights"].has(later_call)).is_true()
		assert_int(later.size()).is_less_equal(2)


func test_a_line_presenter_may_restart_or_close_from_inside_a_line() -> void:
	var restarted: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	restarted.act()
	restarted.run()
	restarted.lines.hooks["present_line"] = restarted.session.restart
	restarted.act()
	restarted.run()
	assert_int(restarted.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	assert_int(restarted.table.count("show_table")).is_equal(2)
	var closed: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	closed.lines.hooks["dismiss"] = closed.session.close
	closed.act()
	assert_int(closed.phase()).is_equal(HandObservation.Phase.CLOSED)
	assert_int(closed.table.count("animate_pass")).is_equal(0)


func test_ports_that_answer_at_once_play_a_whole_match_without_nesting() -> void:
	var harness: HandHarness = HandHarness.new()
	harness.table.answers_at_once = true
	harness.lines.answers_at_once = true
	harness.table.hooks["enable_pass_input"] = harness.act
	harness.setup = harness.session.start(HandTestSupport.seeded(7, MatchLength.to_target()))
	var guard: int = 0
	while harness.phase() != HandObservation.Phase.FINISHED and guard < 2000:
		guard += 1
		harness.act()
	assert_int(harness.results.size()).is_equal(1)
	var result: MatchResult = harness.results[0]
	assert_int(result.hands_played).is_greater(3)
	assert_int(harness.table.animations.size()).is_equal(52 * result.hands_played)
	var patient: HandHarness = HandHarness.started(
		HandTestSupport.seeded(7, MatchLength.to_target())
	)
	assert_str(patient.play_out().fingerprint()).is_equal(result.fingerprint())


func test_a_second_session_on_the_same_ports_starts_above_every_old_step() -> void:
	var first: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	first.act()
	first.run()
	var old_input: int = first.table.input_step_id
	var old_highest: int = first.table.highest_step_id()
	first.session.close()
	var second: HandSession = HandSession.new(first.table, first.lines)
	var finished: Array[MatchResult] = []
	second.finished.connect(func(result: MatchResult) -> void: finished.append(result))
	second.start(HandTestSupport.seeded(8))
	assert_int(second.observe().step_id).is_greater(old_highest)
	first.table.report_card_chosen(old_input, &"2C")
	first.table.report_play_animated(old_input)
	assert_int(second.observe().phase).is_equal(HandObservation.Phase.PASS_INPUT)
	assert_str(String(second.observe().hand_id)).is_equal("hearts.match/hand1")
	second.close()
	assert_array(finished).is_empty()


func test_two_sessions_share_nothing() -> void:
	var first: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var second: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var untouched: String = second.digest()
	first.play_out()
	assert_str(second.digest()).is_equal(untouched)
	assert_int(second.table.animations.size()).is_equal(0)
	assert_str(second.play_out().fingerprint()).is_equal(first.results[0].fingerprint())
