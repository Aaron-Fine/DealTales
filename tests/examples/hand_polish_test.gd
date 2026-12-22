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
	assert_int(_stage.board.fx.count_of(TableFx.Kind.PRAISE)).is_equal(1)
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


## P1 of the v0.3 fix list: the heart breaks beside the line that says
## hearts are broken, level with it, and over no word, button or card.
func test_the_heart_breaks_beside_its_line_and_covers_nothing() -> void:
	await _driver.to_input()
	var hud: HandHud = _stage.hud
	var board: HandBoard = _stage.board
	hud.hearts_broke.emit()
	var points: PackedVector2Array = board.fx.points_of(TableFx.Kind.HEART)
	assert_int(points.size()).is_equal(1)
	var box: Rect2 = TableFx.heart_box(points[0] + board.global_position, HandBoard.HEART_REACH)
	var line: Rect2 = hud.words.hearts_fact_box()
	var words: Rect2 = hud.words.facts_box()
	assert_str(hud.facts_text()).contains("Hearts")
	assert_float(line.size.x).is_greater(80.0)
	assert_float(absf(box.get_center().y - line.get_center().y)).is_less(1.0)
	assert_float(box.end.x).is_less_equal(words.position.x)
	assert_float(words.position.x - box.end.x).is_less(24.0)
	assert_bool(Rect2(0, 0, 1280, 720).encloses(box)).is_true()
	# The trick and its felt, every card on the table, the buttons and
	# the words under each name stay clear of it.
	assert_bool(box.intersects(Rect2(446, 134, 388, 340))).is_false()
	for node: Node in _stage.find_children("*", "Card", true, false):
		var card: Card = node as Card
		assert_bool(box.intersects(card.get_global_rect())).is_false()
	for node: Node in hud.tools.find_children("*", "Button", true, false):
		var button: Button = node as Button
		assert_bool(box.intersects(button.get_global_rect())).is_false()
	for seat: Hearts.Seat in Hearts.seats():
		assert_bool(box.intersects(hud.words.plate_points_box(seat))).is_false()
	board.fx.advance(2.0)
	assert_bool(board.fx.is_idle()).is_true()


## P3: a back in flight keeps off the names and counts round the table,
## whichever way the pass goes. The flights carry no card, open or not.
func test_passing_backs_bow_inward_and_cross_no_count_of_cards() -> void:
	await _driver.to_input()
	var board: HandBoard = _stage.board
	var hud: HandHud = _stage.hud
	assert_str(hud.plate_text(Hearts.Seat.JAMES)).contains("13 cards")
	var bots: Array[Hearts.Seat] = [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]
	# The old path rose 26 px above the straight line at its height: the
	# one that crossed James's count on its way to William.
	var from: Vector2 = HandBoard.SEAT_ANCHORS[Hearts.Seat.JAMES]
	var to: Vector2 = HandBoard.SEAT_ANCHORS[Hearts.Seat.WILLIAM]
	var raised: Vector2 = (from + to) * 0.5 + Vector2.UP * TableFx.BOW / TableFx.INWARD_PULL
	board.fx.backs(from, to, 3, 0.5, raised)
	assert_int(await _crossings(bots)).is_greater(0)
	for giver: Hearts.Seat in bots:
		for taker: Hearts.Seat in Hearts.seats():
			if taker == giver:
				continue
			board.fx.backs(
				HandBoard.SEAT_ANCHORS[giver],
				HandBoard.SEAT_ANCHORS[taker],
				3,
				0.5,
				HandBoard.TRICK_CENTER
			)
			for node: Node in board.fx.get_children():
				assert_object((node as LessonCardFace).card_resource).is_null()
			(
				assert_int(await _crossings(bots))
				. override_failure_message("seat %d to seat %d crosses a count" % [giver, taker])
				. is_zero()
			)


## P4: nothing an effect started outlives a restart, reduced motion or the
## close of the table. Reduced motion still permits a stationary glow.
func test_restart_reduced_motion_and_close_leave_no_effect_running() -> void:
	await _driver.to_input()
	var bubble: Control = _stage.hud.get_node("RemarkBubble") as Control
	var remark: LessonLine = LessonLine.new(&"remark_out_1_emily", Hearts.Speaker.EMILY, false, [])
	remark.kind = LessonLine.Kind.REMARK
	for way: String in ["reduce", "restart", "close"]:
		await _stage.lines.present_line(_stage.session.observe().step_id, remark)
		assert_bool(bubble.visible).is_true()
		assert_bool(_stage.lines.is_waiting()).is_false()
		if way == "reduce":
			assert_bool(_stage.session.skip_to_learner()).is_true()
			assert_bool(bubble.visible).is_false()
		_start_every_effect()
		assert_int(_running().size()).is_greater(3)
		match way:
			"reduce":
				_stage.reduced_motion = true
			"restart":
				_stage.restart()
			"close":
				_stage.session.close()
		assert_bool(bubble.visible).is_false()
		assert_array(_running()).override_failure_message("%s: %s" % [way, _running()]).is_empty()
		assert_bool(_stage.is_overlay_open() and way != "reduce").is_false()
		if way == "reduce":
			_stage.close_overlay()
			_start_every_effect(false)
			assert_int(_stage.board.fx.count_of(TableFx.Kind.PRAISE)).is_equal(1)
			_stage.board.fx.advance(TableFx.LIFE[TableFx.Kind.PRAISE])
			assert_array(_running()).is_empty()
			_stage.close_overlay()
			_stage.reduced_motion = false
		elif way == "restart":
			await _driver.to_input()
	assert_int(_stage.board.sound.active_voices()).is_zero()


## P4: mute silences every sound the polish added, and motion goes on.
func test_mute_silences_every_added_sound() -> void:
	await _driver.to_input()
	var sound: TableSound = _stage.board.sound
	_start_every_effect()
	_stage.close_overlay()
	_stage.cycle_commentary()
	assert_int(sound.started).is_greater(2)
	_stage.board.fx.clear()
	_stage.muted = true
	var heard: int = sound.started
	_start_every_effect()
	_stage.close_overlay()
	_stage.cycle_commentary()
	_stage.show_previous_trick()
	_stage.close_overlay()
	assert_int(sound.started).is_equal(heard)
	assert_int(_running().size()).is_greater(3)


## Starts the praise, the breaking heart, the queen's pulse, a running
## count, the turn light and the glint of an opening overlay.
## [param direct] also asks the effect layer itself for the queen's pulse
## and a count, which the table only does while motion is wanted.
func _start_every_effect(direct: bool = true) -> void:
	var line: LessonLine = LessonLine.new(LessonLine.praise_key(1), Hearts.Speaker.EMILY, true, [])
	line.variant = 1
	_stage.board.react(1, line)
	_stage.hud.hearts_broke.emit()
	if direct:
		_stage.board.fx.burst(HandBoard.TRICK_CENTER)
		_stage.board.fx.count(HandBoard.TRICK_CENTER, 13)
	_stage.hud.show_turn(Hearts.Seat.EMILY)
	_stage.talk.show_text("Emily", "A line.", "", "", true)
	_stage.open_rules()


## What is still moving: the table's marks and copies, every edge light
## under the stage and the balloon's entrance.
func _running() -> Array[String]:
	var found: Array[String] = []
	var fx: TableFx = _stage.board.fx
	for kind: TableFx.Kind in TableFx.LIFE:
		if fx.count_of(kind) > 0:
			found.append("fx kind %d" % kind)
	if fx.get_child_count() > 0 or fx.is_processing():
		found.append("fx copies")
	for node: Node in _stage.find_children("*", "EdgeLight", true, false):
		if not (node as EdgeLight).is_idle():
			found.append("light under %s" % node.get_parent().name)
	for node: Node in _stage.talk.find_children("*", "SpeakerBadge", true, false):
		if (node as SpeakerBadge).arrival != Vector2.ZERO:
			found.append("balloon entrance")
	return found


## Flies what is in the air to its end and counts the frames in which a
## back that can be seen lay over the words under a bot's name.
func _crossings(seats: Array[Hearts.Seat]) -> int:
	var fx: TableFx = _stage.board.fx
	var crossed: int = 0
	while fx.get_child_count() > 0:
		for node: Node in fx.get_children():
			var copy: LessonCardFace = node as LessonCardFace
			if copy.modulate.a < 0.5:
				continue
			var box: Rect2 = Rect2(copy.global_position, copy.size * copy.scale)
			for seat: Hearts.Seat in seats:
				if box.intersects(_stage.hud.words.plate_points_box(seat)):
					crossed += 1
		await get_tree().process_frame
	return crossed


## A capture can stop the effects at one moment, and they run on after.
func test_effects_can_be_held_at_one_moment_and_released() -> void:
	var fx: TableFx = _stage.board.fx
	fx.praise(Vector2(100, 600))
	fx.count(HandBoard.TRICK_CENTER, 13)
	fx.advance(0.5)
	fx.hold_at(TableFx.Kind.PRAISE, 0.3)
	assert_bool(fx.is_processing()).is_false()
	await _driver.seconds(0.2)
	assert_int(fx.count_of(TableFx.Kind.PRAISE)).is_equal(1)
	# The other kinds are ended, so nothing half-way stands in the frame.
	assert_int(fx.count_of(TableFx.Kind.COUNT)).is_zero()
	fx.release()
	assert_bool(fx.is_processing()).is_true()
	fx.advance(TableFx.LIFE[TableFx.Kind.PRAISE] - 0.3)
	assert_bool(fx.is_idle()).is_true()
	# Held with nothing on screen, nothing runs; a close still clears all.
	fx.praise(Vector2(100, 600))
	fx.hold_at(TableFx.Kind.PRAISE, 0.3)
	_stage.session.close()
	assert_bool(fx.is_idle()).is_true()
	fx.release()
	assert_bool(fx.is_processing()).is_false()


func test_remark_never_blocks_the_waiting_reason() -> void:
	await _driver.to_input()
	var bubble: Control = _stage.hud.get_node("RemarkBubble") as Control
	var remark: LessonLine = LessonLine.new(&"remark_out_1_emily", Hearts.Speaker.EMILY, false, [])
	remark.kind = LessonLine.Kind.REMARK
	var reason: LessonLine = LessonLine.new(&"fallback", Hearts.Speaker.JAMES, true, [])
	reason.decision = PlayDecision.new(
		Hearts.Seat.JAMES, PlayingCard.from_id(&"2C"), Hearts.StrategyReason.FORCED_PLAY, []
	)
	reason.about_seat(Hearts.Seat.JAMES)
	reason.rule_text = "James has only one legal card."
	for action: String in ["skip", "off", "advance"]:
		_stage.set_commentary(Commentary.Level.FULL)
		await _stage.lines.present_line(1, remark)
		_stage.lines.present_line(2, reason)
		await get_tree().process_frame
		assert_bool(bubble.visible).is_true()
		assert_str(_stage.lines.text_shown).is_equal(reason.rule_text)
		if action == "skip":
			_stage.skip_to_turn()
		elif action == "off":
			_stage.set_commentary(Commentary.Level.OFF)
		if action != "advance":
			assert_bool(bubble.visible).is_false()
			assert_str(_stage.lines.text_shown).is_equal(reason.rule_text)
		_stage.lines.advance()
		assert_bool(bubble.visible).is_false()
		_stage.lines.dismiss()
