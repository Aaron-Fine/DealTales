# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## A port that closes or restarts the lesson from inside note_step_id, the
## call with which the session registers a step. The same defect was fixed
## in HandSession as M8 of the headless review: the nested call must not be
## overwritten by the step in progress.

const CLOSED: LessonObservation.Phase = LessonObservation.Phase.CLOSED

## The port calls made by the time the nested close() returned.
var _calls_at_close: int = -1


func _harness(table: MeddlingLessonTable, closes: bool) -> LessonHarness:
	var harness: LessonHarness = LessonHarness.new()
	harness.table = table
	harness.session = LessonSession.new(table, harness.lines)
	harness.session.finished.connect(harness._on_finished)
	_calls_at_close = -1
	var session: LessonSession = harness.session
	if closes:
		table.meddle = func() -> void:
			session.close()
			_calls_at_close = table.calls.size() + harness.lines.calls.size()
	else:
		table.meddle = session.restart
	harness.start(LessonTestSupport.load_fixture())
	return harness


## How many steps a whole lesson registers when left alone.
func _notes_of_a_whole_lesson() -> int:
	var table: MeddlingLessonTable = MeddlingLessonTable.new()
	var harness: LessonHarness = _harness(table, true)
	assert_object(harness.play_through("5C")).is_not_null()
	# The table holds the session through its callback: let go of it.
	table.meddle = Callable()
	return table.notes


func test_a_close_during_any_step_registration_stays_closed() -> void:
	var total: int = _notes_of_a_whole_lesson()
	assert_int(total).is_greater(10)
	for at_note: int in range(1, total + 1):
		var table: MeddlingLessonTable = MeddlingLessonTable.new()
		table.at_note = at_note
		var harness: LessonHarness = _harness(table, true)
		harness.run()
		harness.play("5C")
		harness.run()
		var label: String = "closed at registration %d" % at_note
		assert_bool(table.meddle.is_valid()).override_failure_message(label).is_false()
		assert_int(harness.phase()).override_failure_message(label).is_equal(CLOSED)
		# Closed means let go: nothing more is asked of a port, and no
		# answer is taken.
		table.finish_animation()
		harness.lines.advance()
		table.choose("KC")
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


func test_a_restart_during_any_step_registration_plays_on_soundly() -> void:
	var total: int = _notes_of_a_whole_lesson()
	for at_note: int in range(1, total + 1):
		var table: MeddlingLessonTable = MeddlingLessonTable.new()
		table.at_note = at_note
		var harness: LessonHarness = _harness(table, false)
		var label: String = "restarted at registration %d" % at_note
		var guard: int = 0
		while harness.results.is_empty() and guard < 6:
			guard += 1
			harness.run()
			if harness.phase() == LessonObservation.Phase.LEARNER_INPUT:
				harness.play("5C")
		assert_bool(table.meddle.is_valid()).override_failure_message(label).is_false()
		assert_int(harness.results.size()).override_failure_message(label).is_equal(1)
		if harness.results.size() == 1:
			var result: LessonResult = harness.results[0]
			(
				assert_int(result.score_delta(Hearts.Seat.WILLIAM))
				. override_failure_message(label)
				. is_equal(13)
			)
		# One run's worth of cards on the table, however it was interrupted.
		(
			assert_array(harness.played_ids().slice(-4))
			. override_failure_message(label)
			. contains_exactly(["JC", "9C", "5C", "QS"])
		)
		assert_int(harness.session.observe().cards_in_hands).is_equal(12)
		table.meddle = Callable()


## U3 of the v0.3 review: the advance past the objective is recorded before
## the step that follows it is registered, so a restart from inside that
## registration starts a run that already knows the objective was read.
func test_an_objective_the_learner_answered_is_not_stated_again_by_a_restart() -> void:
	var total: int = _notes_of_a_whole_lesson()
	for at_note: int in range(1, total + 1):
		var table: MeddlingLessonTable = MeddlingLessonTable.new()
		table.at_note = at_note
		var harness: LessonHarness = _harness(table, false)
		var label: String = "restarted at registration %d" % at_note
		var answered: int = 0
		var guard: int = 0
		while harness.results.is_empty() and guard < 200:
			guard += 1
			match harness.phase():
				LessonObservation.Phase.INTRO_LINE:
					answered += 1
					harness.lines.advance()
				LessonObservation.Phase.LEARNER_INPUT:
					harness.play("5C")
				_:
					if not harness.step():
						break
		assert_int(harness.results.size()).override_failure_message(label).is_equal(1)
		assert_int(answered).override_failure_message(label).is_equal(1)
		table.meddle = Callable()
