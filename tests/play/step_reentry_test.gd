# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## A port that closes or restarts the session from inside note_step_id,
## the call with which the session registers a step. M8 of the headless
## review: the nested call must not be overwritten by the step in
## progress.

const CLOSED: HandObservation.Phase = HandObservation.Phase.CLOSED

## The port calls made by the time the nested close() returned.
var _calls_at_close: int = -1


func _harness(table: MeddlingTableView, closes: bool) -> HandHarness:
	var harness: HandHarness = HandHarness.new()
	harness.table = table
	harness.lines.play_clock = table
	harness.session = HandSession.new(table, harness.lines)
	harness.session.finished.connect(harness._on_finished)
	harness.session.hand_completed.connect(harness._on_hand_completed)
	_calls_at_close = -1
	var session: HandSession = harness.session
	if closes:
		table.meddle = func() -> void:
			session.close()
			_calls_at_close = table.calls.size() + harness.lines.calls.size()
	else:
		table.meddle = session.restart
	harness.setup = session.start(
		TeachingTestSupport.setup(
			3, Hearts.Visibility.OPEN, Commentary.Level.FULL, MatchLength.fixed_hands(2)
		)
	)
	return harness


## How many steps a talking two-hand match registers when left alone.
func _notes_of_a_whole_match() -> int:
	var table: MeddlingTableView = MeddlingTableView.new()
	var harness: HandHarness = _harness(table, true)
	assert_object(harness.play_out()).is_not_null()
	# The table holds the session through its callback: let go of it.
	table.meddle = Callable()
	return table.notes


func test_m8_a_close_during_any_step_registration_stays_closed() -> void:
	var total: int = _notes_of_a_whole_match()
	assert_int(total).is_greater(100)
	for at_note: int in range(1, total + 1, 3):
		var table: MeddlingTableView = MeddlingTableView.new()
		table.at_note = at_note
		var harness: HandHarness = _harness(table, true)
		var guard: int = 0
		while harness.phase() != CLOSED and guard < 3000:
			guard += 1
			if not harness.step() and not harness.act():
				break
		var label: String = "closed at registration %d" % at_note
		assert_bool(table.meddle.is_valid()).override_failure_message(label).is_false()
		assert_int(harness.phase()).override_failure_message(label).is_equal(CLOSED)
		# Closed means let go: nothing more is asked of a port, and no
		# answer is taken.
		harness.table.finish_animation()
		harness.table.finish_collect()
		harness.table.finish_pass()
		harness.lines.advance()
		assert_int(harness.phase()).override_failure_message(label).is_equal(CLOSED)
		(
			assert_int(table.calls.size() + harness.lines.calls.size())
			. override_failure_message(
				"%s: the ports were called on, last %s" % [label, table.calls.slice(-3)]
			)
			. is_equal(_calls_at_close)
		)
		assert_array(harness.results).override_failure_message(label).is_empty()
		table.meddle = Callable()


func test_m8_a_restart_during_any_step_registration_plays_on_soundly() -> void:
	var total: int = _notes_of_a_whole_match()
	for at_note: int in range(2, total + 1, 7):
		var table: MeddlingTableView = MeddlingTableView.new()
		table.at_note = at_note
		var harness: HandHarness = _harness(table, false)
		var label: String = "restarted at registration %d" % at_note
		var result: MatchResult = harness.play_out()
		assert_object(result).override_failure_message(label).is_not_null()
		assert_bool(table.meddle.is_valid()).override_failure_message(label).is_false()
		if result != null:
			assert_int(result.hands.size()).override_failure_message(label).is_equal(2)
		table.meddle = Callable()


## U3 of the v0.3 review: a line the learner advanced past counts as told
## before the next step is registered, so a restart from inside that
## registration does not explain the same concept a second time.
func test_a_concept_the_learner_answered_is_not_explained_again_by_a_restart() -> void:
	var total: int = _notes_of_a_whole_match()
	for at_note: int in range(1, mini(total, 48) + 1):
		var table: MeddlingTableView = MeddlingTableView.new()
		table.at_note = at_note
		var harness: HandHarness = _harness(table, false)
		var label: String = "restarted at registration %d" % at_note
		var answered: Array[StringName] = []
		var twice: Array[StringName] = []
		var guard: int = 0
		while harness.phase() != HandObservation.Phase.FINISHED and guard < 3000:
			guard += 1
			var line: LessonLine = harness.lines.current
			if harness.phase() == HandObservation.Phase.TEACHING_LINE and line != null:
				# A rule is explained once in a session. A tactic may come up again.
				if String(line.concept).begins_with("hearts."):
					if answered.has(line.concept):
						twice.append(line.concept)
					answered.append(line.concept)
			if not harness.step() and not harness.act():
				break
		assert_bool(table.meddle.is_valid()).override_failure_message(label).is_false()
		assert_array(answered).override_failure_message(label).is_not_empty()
		(
			assert_array(twice)
			. override_failure_message("%s: explained twice: %s" % [label, twice])
			. is_empty()
		)
		table.meddle = Callable()
