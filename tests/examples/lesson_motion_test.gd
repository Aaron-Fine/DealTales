# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Motion, effects and sound on the lesson table: what an interruption
## leaves behind, and that none of it changes what is reported or shown.
##
## Nothing here guesses how long an animation takes. A flight that must
## still be in the air is [constant ExampleDriver.LONG_FLIGHT] long and the
## test waits for it to start. The trick effect is stopped as it enters
## the tree and stepped by hand.

const WILLIAM_PLAN: String = (
	"I’d normally lead my last club so I could throw a heart away next time " + "clubs come around."
)
const WILLIAM_REMARK: String = (
	"But look at James. That hand has no clubs, and it holds the queen of spades. "
	+ "Let’s see who takes it."
)
const NEAR: Vector2 = Vector2(0.01, 0.01)

var _driver: ExampleDriver
var _stage: LessonStage
var _baseline: Array[Tween] = []
var _effects: Array[TrickEffect] = []
var _reports: Array[int] = []
var _started_at_close: Array[int] = []
var _sweeps: Array[int] = []


func before_test() -> void:
	_driver = ExampleDriver.new(get_tree())
	_baseline = get_tree().get_processed_tweens()
	_effects.clear()
	_reports.clear()
	_started_at_close.clear()
	_sweeps.clear()


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await _driver.frames()


#region Interrupted flights


func test_restart_during_flight_cancels_the_report_and_restores_the_table() -> void:
	_start_with_long_flights()
	var jack: Card = await _driver.launch(_stage, &"JC")
	assert_object(jack).is_not_null()
	var face: LessonCardFace = jack.get_layout() as LessonCardFace
	assert_bool(await _driver.until(func() -> bool: return face.trail.length() > 0.0)).is_true()
	assert_float(face.trail.length()).is_greater(0.0)
	var pending: Array[Tween] = _driver.tweens_since(_baseline)
	assert_bool(pending.is_empty()).is_false()
	# The lambda holds the ID, because the card is freed while it waits.
	var jack_id: int = jack.get_instance_id()
	_stage.restart()
	var all_ended: bool = await _driver.until(
		func() -> bool: return not is_instance_id_valid(jack_id) and not pending.any(_is_running)
	)
	assert_bool(all_ended).is_true()
	assert_bool(is_instance_valid(jack)).is_false()
	for tween: Tween in pending:
		assert_bool(tween.is_valid()).is_false()
	assert_array(_reports).is_empty()
	_assert_clean_start()


func test_close_during_flight_puts_the_card_down_without_a_report() -> void:
	_start_with_long_flights()
	var jack: Card = await _driver.launch(_stage, &"JC")
	assert_object(jack).is_not_null()
	var face: LessonCardFace = jack.get_layout() as LessonCardFace
	assert_bool(await _driver.until(func() -> bool: return face.trail.length() > 0.0)).is_true()
	# In the air: above every other card, away from its slot.
	assert_int(jack.z_index).is_equal(50)
	assert_bool(jack.global_position.is_equal_approx(TableBoard.TRICK_ORIGIN)).is_false()
	_stage.session.close()
	# The stage stays in the tree. The card must not hang where it was.
	assert_int(_stage.session.observe().phase).is_equal(LessonObservation.Phase.CLOSED)
	_assert_jack_is_down(jack, face)
	assert_array(_reports).is_empty()
	assert_array(_driver.tweens_since(_baseline).filter(_is_running)).is_empty()
	await _driver.seconds(0.3)
	_assert_jack_is_down(jack, face)
	assert_array(_reports).is_empty()
	for seat: Hearts.Seat in Hearts.seats():
		for card_id: StringName in _stage.board.hand_card_ids(seat):
			var card: Card = _stage.board.card_node(card_id)
			assert_int(card.z_index).is_equal(card.get_index())
			assert_float(card.rotation).is_equal_approx(0.0, 0.001)
			assert_bool(card.scale.is_equal_approx(Vector2.ONE)).is_true()


func test_one_report_per_landing_even_when_motion_changes_in_flight() -> void:
	_start_with_long_flights()
	var landed: Array[StringName] = []
	_stage.board.play_landed.connect(
		func(card: Card, _seat: Hearts.Seat) -> void:
			landed.append(card.card_id)
			assert_bool(card.scale.is_equal_approx(Vector2.ONE)).is_true()
			assert_float(card.rotation).is_equal_approx(0.0, 0.001)
			assert_int(_reports.size()).is_equal(landed.size() - 1)
	)
	var jack: Card = await _driver.launch(_stage, &"JC")
	assert_object(jack).is_not_null()
	var face: LessonCardFace = jack.get_layout() as LessonCardFace
	assert_bool(await _driver.until(func() -> bool: return face.trail.length() > 0.0)).is_true()
	assert_array(_reports).is_empty()
	# Reduced motion, switched on while the jack is in the air, lands it now.
	await _driver.press(KEY_V)
	assert_bool(_stage.reduced_motion).is_true()
	assert_bool(await _driver.until(func() -> bool: return _reports.size() == 1)).is_true()
	assert_array(landed).contains_exactly([&"JC"])
	await _driver.press(KEY_V)
	assert_bool(_stage.reduced_motion).is_false()
	# The rest of the trick flies for real, briefly.
	_stage.board.move_seconds = 0.05
	await _driver.play_through(_stage, "KC")
	assert_bool(await _driver.until(func() -> bool: return _reports.size() >= 4)).is_true()
	await _driver.frames(4)
	assert_array(landed).contains_exactly([&"JC", &"9C", &"KC", &"QS"])
	assert_int(_reports.size()).is_equal(4)
	for token: int in _reports:
		assert_int(_reports.count(token)).is_equal(1)


#endregion

#region Effects


func test_restart_clears_burst_and_sweep_and_close_stops_sound() -> void:
	_start()
	_catch_effects()
	await _driver.advance_to_input(_stage)
	await _driver.press(KEY_ENTER)
	await _driver.press(KEY_SPACE)
	await _driver.frames(3)
	var effect: TrickEffect = _effect()
	assert_object(effect).is_not_null()
	assert_array(_effects).contains_exactly([effect])
	# The burst is really running: sparks and count are up and the table shakes.
	effect.advance(0.05)
	assert_bool(effect.is_burst_active()).is_true()
	assert_str(effect.count_text()).is_equal("+2")
	assert_float(_stage.board.position.length()).is_greater(0.5)
	_stage.restart()
	assert_bool(is_instance_valid(effect)).is_false()
	_assert_clean_start()
	_stage.run_finished.connect(_note_sweep)
	await _driver.play_through(_stage, "KC")
	effect = _effect()
	assert_object(effect).is_not_null()
	# Counted as the result appeared, while all four copies were on their way.
	assert_array(_sweeps).contains_exactly([4])
	assert_bool(_driver.tweens_since(_baseline).any(_is_running)).is_true()
	_stage.restart()
	assert_bool(is_instance_valid(effect)).is_false()
	_assert_clean_start()
	# A restart with motion on deals again and starts the fan sound, so a
	# voice is really sounding when the session closes.
	var sound: TableSound = _stage.board.sound
	_stage.board.settle_seconds = 0.1
	var before_deal: int = sound.started
	_stage.restart()
	var before_close: int = sound.started
	assert_int(before_close).is_greater(before_deal)
	assert_int(sound.active_voices()).is_greater(0)
	_stage.session.close()
	assert_int(sound.active_voices()).is_equal(0)
	for node: Node in sound.get_children():
		var voice: AudioStreamPlayer = node as AudioStreamPlayer
		assert_bool(voice.playing).is_false()
	assert_bool(_stage.balloon.visible).is_false()
	await _driver.frames(4)
	assert_int(sound.started).is_equal(before_close)
	assert_int(sound.active_voices()).is_equal(0)


func test_the_count_and_the_score_show_the_points_of_the_ruleset_in_play() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.ruleset.queen_of_spades_points = 7
	_start(0.0, 0.0, fixture)
	_catch_effects()
	# Full motion: the count runs up to seven, not to the default thirteen.
	await _play_to_the_result_line("KC")
	var effect: TrickEffect = _effect()
	assert_object(effect).is_not_null()
	effect.advance(0.05)
	assert_str(effect.count_text()).is_equal("+1")
	effect.advance(TrickEffect.COUNT_SECONDS)
	assert_bool(effect.is_burst_active()).is_true()
	assert_str(effect.count_text()).is_equal("+7")
	effect.advance(TrickEffect.LIFETIME)
	assert_bool(effect.is_burst_active()).is_false()
	assert_str(effect.count_text()).is_empty()
	assert_bool(_stage.balloon.footer_text().contains("adds 7 points.")).is_true()
	await _driver.press(KEY_SPACE)
	_assert_seven_points_shown()
	# Reduced motion: no effect at all, and the same figures.
	await _driver.press(KEY_V)
	assert_bool(_stage.reduced_motion).is_true()
	_stage.restart()
	await _play_to_the_result_line("KC")
	assert_object(_effect()).is_null()
	assert_bool(_stage.balloon.footer_text().contains("adds 7 points.")).is_true()
	await _driver.press(KEY_SPACE)
	_assert_seven_points_shown()
	assert_int(_effects.size()).is_equal(1)


func test_reduced_motion_and_mute_survive_both_routes() -> void:
	_start(0.35)
	await _driver.press(KEY_M)
	await _driver.press(KEY_V)
	var started_before: int = _stage.board.sound.started
	for club: String in ["5C", "KC"]:
		_stage.restart()
		await _driver.play_through(_stage, club)
		assert_bool(_stage.is_result_shown()).is_true()
		assert_bool(_stage.board.sound.muted).is_true()
		assert_bool(_stage.board.reduced_motion).is_true()
		assert_object(_effect()).is_null()
		var expected: Hearts.Seat = Hearts.Seat.LEARNER if club == "KC" else Hearts.Seat.WILLIAM
		assert_int(_stage.session.result().queen_recipient).is_equal(expected)
		assert_int(_stage.session.result().score_delta(expected)).is_equal(13)
	# Muted, the table started no clip on either route.
	assert_int(_stage.board.sound.started).is_equal(started_before)


#endregion

#region Sound after a close


func test_a_listener_that_closes_as_a_card_leaves_gets_no_later_sound() -> void:
	_start()
	_stage.board.play_started.connect(_close_from_play_started, CONNECT_ONE_SHOT)
	await _driver.press(KEY_SPACE)
	assert_array(_started_at_close).is_empty()
	# This press advances the line, the jack leaves and the listener closes.
	# The click that answers the same press is connected after it.
	await _driver.press(KEY_SPACE)
	_assert_silent_since_close()


func test_a_listener_that_closes_on_the_result_gets_no_later_sound() -> void:
	_start()
	_stage.run_finished.connect(_close_from_run_finished, CONNECT_ONE_SHOT)
	await _driver.play_through(_stage, "5C")
	assert_bool(_stage.is_result_shown()).is_true()
	_assert_silent_since_close()


#endregion

#region Keys and the hit region


func test_mute_and_motion_keys_ignore_echo_and_leave_the_line_alone() -> void:
	_start()
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	# A held key repeats. A repeat toggles nothing.
	await _driver.key_echo(KEY_M)
	await _driver.key_echo(KEY_V)
	assert_bool(_stage.muted).is_false()
	assert_bool(_stage.reduced_motion).is_false()
	_assert_line_untouched()
	await _driver.press(KEY_M)
	assert_bool(_stage.muted).is_true()
	_assert_line_untouched()
	await _driver.key_echo(KEY_M)
	assert_bool(_stage.muted).is_true()
	await _driver.press(KEY_V)
	assert_bool(_stage.reduced_motion).is_true()
	_assert_line_untouched()
	await _driver.key_echo(KEY_V)
	assert_bool(_stage.reduced_motion).is_true()
	_assert_line_untouched()
	# The line still answers to exactly one press.
	await _driver.press(KEY_SPACE)
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_REMARK)
	assert_array(_stage.board.trick_card_ids()).is_empty()
	# On the learner's turn neither key plays or refuses a card.
	await _driver.advance_to_input(_stage)
	var earlier: LessonObservation = _stage.session.observe()
	var focused: StringName = _stage.board.focused_card_id()
	for key: Key in [KEY_M, KEY_V]:
		await _driver.press(key)
		await _driver.key_echo(key)
	assert_bool(_stage.muted).is_false()
	assert_bool(_stage.reduced_motion).is_false()
	var later: LessonObservation = _stage.session.observe()
	assert_str(later.state_fingerprint).is_equal(earlier.state_fingerprint)
	assert_int(later.refusal_count).is_equal(earlier.refusal_count)
	assert_int(later.phase).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	assert_bool(_stage.board.is_input_enabled()).is_true()
	assert_int(_stage.board.hand_card_ids(Hearts.Seat.LEARNER).size()).is_equal(4)
	assert_int(_stage.board.trick_card_ids().size()).is_equal(2)
	assert_str(String(_stage.board.focused_card_id())).is_equal(String(focused))


func test_focus_and_highlight_never_draw_a_card_off_its_hit_region() -> void:
	_start()
	await _driver.advance_to_input(_stage)
	# Focus sits on the five, a highlighted club, and its marks are animating.
	for card_id: String in ["5C", "KC", "4S"]:
		await _driver.focus_card(_stage, card_id)
		var card: Card = _stage.board.card_node(StringName(card_id))
		var face: LessonCardFace = card.get_layout() as LessonCardFace
		assert_bool(face.focus_ring).is_true()
		assert_bool(face.still).is_false()
		var furthest: Array[float] = [0.0]
		var sample: Callable = func() -> void:
			furthest[0] = maxf(furthest[0], face.art_shift().length())
		get_tree().process_frame.connect(sample)
		await _driver.seconds(0.45)
		get_tree().process_frame.disconnect(sample)
		assert_float(furthest[0]).is_equal(0.0)
		assert_float(face.art_shift().length()).is_equal(0.0)
		# The decoration did animate, so the stillness is not a frozen face.
		assert_float(face.focus_amount()).is_equal(1.0)


#endregion


func _start(
	move_seconds: float = 0.0, read_seconds: float = 0.0, fixture: HeartsFixture = null
) -> void:
	_stage = ExampleDriver.make_stage(move_seconds, read_seconds)
	add_child(_stage)
	var report: SetupReport = _stage.begin(fixture)
	assert_bool(report.is_ok()).is_true()
	assert_bool(ExampleDriver.read_objective(_stage)).is_true()
	_stage.board.play_finished.connect(_note_report)


## Only the flight to the trick is long. Everything else is instant.
func _start_with_long_flights() -> void:
	_start()
	_stage.board.move_seconds = ExampleDriver.LONG_FLIGHT


## Stops every trick effect as it enters the tree, so the test steps it.
func _catch_effects() -> void:
	_stage.board.child_entered_tree.connect(_on_board_child)


func _on_board_child(node: Node) -> void:
	var effect: TrickEffect = node as TrickEffect
	if effect != null:
		# The engine switches processing on when the node becomes ready.
		effect.ready.connect(effect.set_process.bind(false), CONNECT_ONE_SHOT)
		_effects.append(effect)


func _play_to_the_result_line(card_id: String) -> void:
	await _driver.advance_to_input(_stage)
	await _driver.focus_card(_stage, card_id)
	await _driver.press(KEY_ENTER)
	await _driver.press(KEY_SPACE)
	await _driver.frames(3)
	assert_str(String(_stage.session.observe().line_key)).is_equal("result_queen_taken")


func _note_report(token: int) -> void:
	_reports.append(token)


func _note_sweep(_result: LessonResult) -> void:
	_sweeps.append(_effect().sweep_count())


func _close_from_play_started(_card: Card, _seat: Hearts.Seat) -> void:
	_stage.session.close()
	_started_at_close.append(_stage.board.sound.started)


func _close_from_run_finished(_result: LessonResult) -> void:
	_stage.session.close()
	_started_at_close.append(_stage.board.sound.started)


func _is_running(tween: Tween) -> bool:
	return tween.is_valid()


func _effect() -> TrickEffect:
	for child: Node in _stage.board.get_children():
		if child is TrickEffect:
			return child as TrickEffect
	return null


func _highlights() -> Array[String]:
	var texts: Array[String] = []
	for card_id: StringName in _stage.board.highlighted_ids():
		texts.append(String(card_id))
	return texts


func _assert_jack_is_down(jack: Card, face: LessonCardFace) -> void:
	assert_bool(is_instance_valid(jack)).is_true()
	assert_array(_stage.board.trick_card_ids()).contains_exactly([&"JC"])
	assert_vector(jack.global_position).is_equal_approx(TableBoard.TRICK_ORIGIN, NEAR)
	assert_int(jack.z_index).is_equal(jack.get_index())
	assert_int(jack.z_index).is_less(50)
	assert_float(jack.rotation).is_equal_approx(0.0, 0.001)
	assert_bool(jack.scale.is_equal_approx(Vector2.ONE)).is_true()
	assert_vector(face.trail).is_equal(Vector2.ZERO)
	assert_vector(_stage.board.position).is_equal(Vector2.ZERO)


func _assert_silent_since_close() -> void:
	var sound: TableSound = _stage.board.sound
	assert_int(_started_at_close.size()).is_equal(1)
	assert_int(_stage.session.observe().phase).is_equal(LessonObservation.Phase.CLOSED)
	assert_int(sound.started).is_equal(_started_at_close[0])
	assert_int(sound.active_voices()).is_equal(0)
	for node: Node in sound.get_children():
		var voice: AudioStreamPlayer = node as AudioStreamPlayer
		assert_bool(voice.playing).is_false()


func _assert_line_untouched() -> void:
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	assert_bool(_stage.balloon.is_waiting()).is_true()
	assert_int(_stage.session.observe().phase).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_array(_stage.board.trick_card_ids()).is_empty()
	assert_int(_stage.session.observe().cards_in_hands).is_equal(16)


func _assert_seven_points_shown() -> void:
	assert_bool(_stage.is_result_shown()).is_true()
	assert_bool(_stage.result_text().contains("You +7")).is_true()
	assert_bool(_stage.result_text().contains("adds 7 points.")).is_true()
	assert_bool(_stage.result_text().contains("13")).is_false()
	assert_str(_stage.board.score_text(Hearts.Seat.LEARNER)).is_equal("7 points")
	assert_int(_stage.session.result().score_delta(Hearts.Seat.LEARNER)).is_equal(7)


func _assert_clean_start() -> void:
	assert_object(_effect()).is_null()
	assert_vector(_stage.board.position).is_equal(Vector2.ZERO)
	assert_int(_stage.session.observe().cards_in_hands).is_equal(16)
	assert_array(_stage.board.trick_card_ids()).is_empty()
	assert_array(_highlights()).contains_exactly(["JC"])
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
