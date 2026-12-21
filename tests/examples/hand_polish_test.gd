# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite

const ShownFaces := preload("res://tools/drive/shown_faces.gd")
var _driver: HandSceneDriver
var _stage: HandStage


func before_test() -> void:
	_driver = HandSceneDriver.new(get_tree())
	var settings: PlaySettings = PlaySettings.plain()
	settings.seed_text = "11"
	settings.visibility = Hearts.Visibility.CONCEALED
	_stage = _driver.make(settings)
	add_child(_stage)
	_stage.begin()


func after_test() -> void:
	_stage.free()
	await get_tree().process_frame


func test_reward_needs_a_praise_line_and_expires_without_moving_the_board() -> void:
	var fx: TableFx = _stage.board.fx
	var sound: TableSound = _stage.board.sound
	var started_before: int = sound.started
	var line: LessonLine = LessonLine.new(LessonLine.praise_key(1), Hearts.Speaker.JAMES, true, [])
	_stage.board.react(1, line)
	assert_bool(fx.is_idle()).is_true()
	line.variant = 1
	_stage.board.react(2, line)
	assert_int(fx.count_of(TableFx.Kind.PRAISE)).is_equal(1)
	assert_int(sound.started).is_greater(started_before)
	fx.burst(HandBoard.TRICK_CENTER)
	fx.advance(0.1)
	assert_vector(_stage.board.position).is_equal(Vector2.ZERO)
	fx.advance(0.8)
	assert_bool(fx.is_idle()).is_true()
	assert_bool(fx.is_processing()).is_false()


func test_motion_and_audio_switches_are_independent() -> void:
	var line: LessonLine = LessonLine.new(LessonLine.praise_key(2), Hearts.Speaker.EMILY, true, [])
	line.variant = 2
	var sound: TableSound = _stage.board.sound
	var started_before: int = sound.started
	_stage.muted = true
	_stage.fast = true
	_stage.board.react(1, line)
	assert_int(sound.started).is_equal(started_before)
	assert_int(_stage.board.fx.count_of(TableFx.Kind.PRAISE)).is_equal(1)
	_stage.board.fx.advance(0.4)
	assert_bool(_stage.board.fx.is_idle()).is_true()
	_stage.fast = false
	_stage.board.react(2, line)
	_stage.reduced_motion = true
	_stage.muted = false
	_stage.board.react(3, line)
	assert_bool(_stage.board.fx.is_idle()).is_true()
	assert_int(sound.started).is_greater(started_before)
	_stage.session.close()
	assert_int(sound.active_voices()).is_zero()


func test_close_during_exchange_removes_trails_and_all_copies() -> void:
	await _driver.to_input()
	assert_array(_driver.leaks()).is_empty()
	var board: HandBoard = _stage.board
	board.sweep_seconds = 2.0
	await _driver.pass_cards(HandSceneDriver.highest(_driver.learner_cards(), 3))
	assert_int(board.fx.get_child_count()).is_equal(12)
	var copy: LessonCardFace = board.fx.get_child(0) as LessonCardFace
	assert_bool(await _driver.until(func() -> bool: return copy.trail.length() > 1.0)).is_true()
	assert_array(_driver.leaks(false)).is_empty()
	_stage.session.close()
	await _driver.frames()
	assert_bool(is_instance_valid(copy)).is_false()
	assert_bool(board.fx.is_idle()).is_true()
	assert_int(board.sound.active_voices()).is_zero()


func test_line_can_advance_during_arrival_and_reduce_motion_finishes_it() -> void:
	var talk: LessonBalloon = _stage.talk
	var advances: Array[int] = []
	talk.advance_requested.connect(func() -> void: advances.append(1))
	talk.show_text("Emily", "A full line.", "", "", true)
	var badge: SpeakerBadge = (
		talk.find_children("*", "SpeakerBadge", true, false)[0] as SpeakerBadge
	)
	assert_float(badge.arrival.x).is_greater(0.0)
	assert_str(talk.line_text()).is_equal("A full line.")
	await _driver.press(KEY_ENTER)
	assert_int(advances.size()).is_equal(1)
	talk.show_text("James", "Another line.", "", "", true)
	assert_float(badge.arrival.x).is_less(0.0)
	_stage.reduced_motion = true
	assert_vector(badge.arrival).is_equal(Vector2.ZERO)
	talk.show_text("William", "One more.", "", "", true)
	assert_vector(badge.arrival).is_equal(Vector2.ZERO)
	_stage.session.close()
	assert_bool(talk.visible).is_false()


func test_received_faces_count_only_while_the_artwork_is_visible() -> void:
	await _driver.to_input()
	var board: HandBoard = _stage.board
	board.received_seconds = ExampleDriver.LONG_FLIGHT
	await _driver.pass_cards(HandSceneDriver.highest(_driver.learner_cards(), 3))
	var screen: Rect2 = Rect2(0, 0, 1280, 720)
	var arrivals: int = 0
	for card: Card in board.hand_nodes(Hearts.Seat.LEARNER):
		var face: LessonCardFace = card.get_layout() as LessonCardFace
		if face.tag != HandBoard.TAG_NEW:
			continue
		arrivals += 1
		assert_str(ShownFaces.why_hidden(card, screen)).is_empty()
		face.self_modulate.a = 0.0
		assert_str(ShownFaces.why_hidden(card, screen)).is_equal("transparent")
		face.self_modulate.a = 1.0
		card.modulate.a = 0.0
		assert_str(ShownFaces.why_hidden(card, screen)).is_equal("transparent")
		card.modulate.a = 1.0
		face.hide()
		assert_str(ShownFaces.why_hidden(card, screen)).is_not_empty()
	assert_int(arrivals).is_equal(3)
