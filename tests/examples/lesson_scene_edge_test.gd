# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The lesson scene when a listener interferes or the position differs from
## the shipped fixture. Real table, real balloon, keyboard.

const WILLIAM_PLAN: String = (
	"I’d normally lead my last club so I could throw a heart away next time " + "clubs come around."
)
const WILLIAM_REMARK: String = (
	"But look at James. He has no clubs, and he is holding the queen of spades. "
	+ "Let’s see who takes it."
)
const TABLE_PROMPT: String = "Clubs were led. You still have clubs, so you must play one."

var _driver: ExampleDriver
var _stage: LessonStage


func before_test() -> void:
	_driver = ExampleDriver.new(get_tree())


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await _driver.frames()


func test_restart_from_the_highlight_hook_never_shows_the_interrupted_line() -> void:
	_start()
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	# A listener, such as an effect, restarts while the next line's cards rise.
	_stage.board.highlights_changed.connect(_restart_stage, CONNECT_ONE_SHOT)
	await _driver.press(KEY_SPACE)
	await _driver.frames(4)
	assert_bool(_stage.board.highlights_changed.is_connected(_restart_stage)).is_false()
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	assert_str(String(_stage.session.observe().line_key)).is_equal("reason_create_void")
	assert_array(_highlights()).contains_exactly(["JC"])
	assert_array(_stage.board.trick_card_ids()).is_empty()
	# The restarted line answers to its own step: one press moves on.
	await _driver.press(KEY_SPACE)
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_REMARK)
	assert_array(_stage.board.trick_card_ids()).is_empty()
	await _driver.play_through(_stage, "KC")
	assert_bool(_stage.is_result_shown()).is_true()
	assert_int(_stage.session.result().queen_recipient).is_equal(Hearts.Seat.LEARNER)
	assert_array(_stage.session.result().score_deltas).contains_exactly([0, 0, 13, 0])
	assert_int(_stage.session.result().cue_ids.size()).is_equal(1)


func test_a_genuine_void_prompt_names_the_led_suit() -> void:
	var fixture: HeartsFixture = LessonTestSupport.fixture_with_hands(
		["JC", "4D", "7D", "KH"],
		["3C", "9C", "8D", "5H"],
		["5D", "KD", "4S", "8H"],
		["QS", "AD", "6D", "2H"]
	)
	_start(0.0, 0.0, fixture)
	await _driver.advance_to_input(_stage)
	assert_bool(_stage.board.is_input_enabled()).is_true()
	assert_str(String(_stage.session.observe().line_key)).is_equal("prompt_void")
	assert_str(_stage.balloon.speaker_text()).is_equal("Table")
	assert_str(_stage.balloon.line_text()).is_equal("You have no clubs. You may discard any card.")


func test_a_learner_with_only_clubs_is_told_to_follow() -> void:
	var fixture: HeartsFixture = LessonTestSupport.fixture_with_hands(
		["JC", "4D", "7D", "KH"],
		["3C", "9C", "8D", "5H"],
		["5C", "KC", "2C", "7C"],
		["QS", "AD", "6D", "2H"]
	)
	_start(0.0, 0.0, fixture)
	await _driver.advance_to_input(_stage)
	assert_str(_stage.balloon.line_text()).is_equal(TABLE_PROMPT)


func _start(
	move_seconds: float = 0.0, read_seconds: float = 0.0, fixture: HeartsFixture = null
) -> void:
	_stage = ExampleDriver.make_stage(move_seconds, read_seconds)
	add_child(_stage)
	var report: SetupReport = _stage.begin(fixture)
	assert_bool(report.is_ok()).is_true()


func _restart_stage(_cards: Array[Card]) -> void:
	_stage.restart()


func _highlights() -> Array[String]:
	var texts: Array[String] = []
	for card_id: StringName in _stage.board.highlighted_ids():
		texts.append(String(card_id))
	return texts


func test_restart_during_flight_cancels_the_report_and_restores_the_table() -> void:
	_start(0.35)
	var reports: Array[int] = []
	_stage.board.play_finished.connect(func(token: int) -> void: reports.append(token))
	await _driver.press(KEY_SPACE)
	await _driver.press(KEY_SPACE)
	await _driver.seconds(0.1)
	var jack: Card = _stage.board.card_node(&"JC")
	var face: LessonCardFace = jack.get_layout() as LessonCardFace
	assert_float(face.trail.length()).is_greater(0.0)
	var pending: Array[Tween] = get_tree().get_processed_tweens()
	assert_bool(pending.is_empty()).is_false()
	_stage.restart()
	await _driver.seconds(0.55)
	assert_bool(is_instance_valid(jack)).is_false()
	for tween: Tween in pending:
		assert_bool(tween.is_valid()).is_false()
	assert_array(reports).is_empty()
	_assert_clean_start()


func test_restart_clears_burst_and_sweep_and_close_stops_sound() -> void:
	_start()
	await _driver.advance_to_input(_stage)
	await _driver.press(KEY_ENTER)
	await _driver.press(KEY_SPACE)
	await _driver.frames(3)
	var effect: TrickEffect = _effect()
	assert_object(effect).is_not_null()
	_stage.restart()
	assert_bool(is_instance_valid(effect)).is_false()
	_assert_clean_start()
	await _driver.play_through(_stage, "KC")
	effect = _effect()
	assert_int(effect.get_child_count()).is_equal(4)
	_stage.restart()
	assert_bool(is_instance_valid(effect)).is_false()
	_assert_clean_start()
	_stage.session.close()
	for node: Node in _stage.board.sound.get_children():
		var voice: AudioStreamPlayer = node as AudioStreamPlayer
		assert_bool(voice.playing).is_false()
	assert_bool(_stage.balloon.visible).is_false()


func test_one_report_per_landing_even_when_motion_changes_in_flight() -> void:
	_start(0.24)
	var reports: Array[int] = []
	var landed: Array[StringName] = []
	_stage.board.play_finished.connect(func(token: int) -> void: reports.append(token))
	_stage.board.play_landed.connect(
		func(card: Card, _seat: Hearts.Seat) -> void:
			landed.append(card.card_id)
			assert_bool(card.scale.is_equal_approx(Vector2.ONE)).is_true()
			assert_float(card.rotation).is_equal_approx(0.0, 0.001)
			assert_int(reports.size()).is_equal(landed.size() - 1)
	)
	await _driver.press(KEY_SPACE)
	await _driver.press(KEY_SPACE)
	assert_array(reports).is_empty()
	await _driver.press(KEY_V)
	assert_bool(_stage.reduced_motion).is_true()
	await _driver.press(KEY_V)
	await _driver.play_through(_stage, "KC")
	await _driver.seconds(0.45)
	assert_array(landed).contains_exactly([&"JC", &"9C", &"KC", &"QS"])
	assert_int(reports.size()).is_equal(4)
	for token: int in reports:
		assert_int(reports.count(token)).is_equal(1)


func test_reduced_motion_and_mute_survive_both_routes() -> void:
	_start(0.35)
	await _driver.press(KEY_M)
	await _driver.press(KEY_V)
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


func _effect() -> TrickEffect:
	for child: Node in _stage.board.get_children():
		if child is TrickEffect:
			return child as TrickEffect
	return null


func _assert_clean_start() -> void:
	assert_object(_effect()).is_null()
	assert_vector(_stage.board.position).is_equal(Vector2.ZERO)
	assert_int(_stage.session.observe().cards_in_hands).is_equal(16)
	assert_array(_stage.board.trick_card_ids()).is_empty()
	assert_array(_highlights()).contains_exactly(["JC"])
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
