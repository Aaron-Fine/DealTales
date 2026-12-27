# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The lesson scene with the real Simple Cards table and the real balloon,
## driven by keyboard. P01, P03 to P09 at scene level. Pointer checks need a
## display and run under `just screenshot`.

const WILLIAM_PLAN: String = (
	"I’d normally lead my last club so I could throw a heart away next time " + "clubs come around."
)
const WILLIAM_REMARK: String = (
	"But look at James. That hand has no clubs, and it holds the queen of spades. "
	+ "Let’s see who takes it."
)
const EMILY_LINE: String = "Both clubs lose to the jack. I’ll keep the three for later."
const TABLE_PROMPT: String = "Clubs were led. You still have clubs, so you must play one."
const JAMES_LINE: String = (
	"No clubs here. I can discard any card, " + "and I want to get rid of the queen."
)
const WILLIAM_TAKES: String = "There goes my jack, and I get the queen with it."
const LEARNER_TAKES: String = "Your king beat my jack, so the queen landed with you."
const DESCRIPTIONS: Dictionary[String, String] = {
	"5C": "Five of clubs. Can play. Follows clubs.",
	"KC": "King of clubs. Can play. Follows clubs.",
	"4S": "Four of spades. Cannot play. Follow clubs.",
	"8H": "Eight of hearts. Cannot play. Follow clubs.",
}

var _driver: ExampleDriver
var _stage: LessonStage


func before_test() -> void:
	_driver = ExampleDriver.new(get_tree())


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await _driver.frames()


func test_table_shows_four_readable_hands_from_the_shared_fixture() -> void:
	_start()
	var fixture: HeartsFixture = LessonTestSupport.load_fixture()
	assert_str(String(_stage.session.observe().fixture_id)).is_equal("hearts.last_club")
	for seat: Hearts.Seat in Hearts.seats():
		var shown: Array[String] = _ids(_stage.board.hand_card_ids(seat))
		assert_array(shown).contains_exactly(Array(fixture.hands[seat]))
		for card_id: String in shown:
			var node: Card = _stage.board.card_node(StringName(card_id))
			var card: PlayingCard = LessonTestSupport.card(card_id)
			assert_str(node.accessibility_name).is_equal(HeartsRuleText.card_name(card))
			assert_object(node.get_layout() as LessonCardFace).is_not_null()
			assert_vector(node.size).is_equal(TableBoard.CARD_SIZE)
	assert_array(_stage.board.trick_card_ids()).is_empty()


func test_learner_cards_do_not_overlap() -> void:
	_start()
	await _driver.frames(6)
	var left_edges: Array[float] = []
	for card_id: StringName in _stage.board.hand_card_ids(Hearts.Seat.LEARNER):
		left_edges.append(_stage.board.card_node(card_id).global_position.x)
	for index: int in range(1, left_edges.size()):
		assert_float(left_edges[index] - left_edges[index - 1]).is_greater_equal(
			TableBoard.CARD_SIZE.x
		)


func test_npc_lines_are_authored_and_mark_their_cards_until_advance() -> void:
	_start()
	assert_str(_stage.balloon.speaker_text()).is_equal("William")
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	assert_array(_highlights()).contains_exactly(["JC"])
	await _driver.press(KEY_SPACE)
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_REMARK)
	assert_array(_highlights()).contains_exactly(["JC", "QS"])
	assert_array(_stage.board.trick_card_ids()).is_empty()
	await _driver.press(KEY_ENTER)
	assert_str(_stage.balloon.speaker_text()).is_equal("Emily")
	assert_str(_stage.balloon.line_text()).is_equal(EMILY_LINE)
	assert_array(_ids(_stage.board.trick_card_ids())).contains_exactly(["JC"])
	assert_array(_highlights()).contains_exactly(["JC", "3C", "9C"])
	# Nothing moves and nothing changes while the line waits.
	var earlier: String = _stage.session.observe().state_fingerprint
	await _driver.frames(10)
	assert_str(_stage.session.observe().state_fingerprint).is_equal(earlier)
	assert_array(_highlights()).contains_exactly(["JC", "3C", "9C"])
	await _driver.press(KEY_SPACE)
	assert_array(_ids(_stage.board.trick_card_ids())).contains_exactly(["JC", "9C"])
	assert_str(_stage.balloon.speaker_text()).is_equal("Table")
	assert_str(_stage.balloon.line_text()).is_equal(TABLE_PROMPT)
	assert_array(_highlights()).contains_exactly(["5C", "KC"])


func test_character_lines_are_the_ones_in_the_teaching_document() -> void:
	var document: String = FileAccess.get_file_as_string("res://docs/teaching.md")
	assert_str(document).is_not_empty()
	var lines: Array[String] = [
		WILLIAM_PLAN,
		WILLIAM_REMARK,
		EMILY_LINE,
		TABLE_PROMPT,
		JAMES_LINE,
		WILLIAM_TAKES,
		LEARNER_TAKES
	]
	for line: String in lines:
		(
			assert_bool(document.contains(line))
			. override_failure_message("docs/teaching.md does not contain: %s" % line)
			. is_true()
		)


func test_input_is_locked_while_an_npc_speaks() -> void:
	_start()
	assert_bool(_stage.board.is_input_enabled()).is_false()
	assert_object(get_viewport().gui_get_focus_owner()).is_null()
	var earlier: String = _stage.session.observe().state_fingerprint
	var king: Card = _stage.board.card_node(&"KC")
	king.card_clicked.emit(king)
	await _driver.press(KEY_RIGHT)
	assert_str(_stage.session.observe().state_fingerprint).is_equal(earlier)
	assert_int(_ids(_stage.board.hand_card_ids(Hearts.Seat.LEARNER)).size()).is_equal(4)
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)


func test_keyboard_reads_name_playability_and_restriction_of_every_card() -> void:
	_start()
	await _driver.advance_to_input(_stage)
	assert_str(String(_stage.board.focused_card_id())).is_equal("5C")
	var order: Array[String] = ["5C", "KC", "4S", "8H"]
	for index: int in range(order.size()):
		if index > 0:
			await _driver.press(KEY_RIGHT)
		var card_id: String = order[index]
		assert_str(String(_stage.board.focused_card_id())).is_equal(card_id)
		assert_str(_stage.board.caption_text()).is_equal(DESCRIPTIONS[card_id])
		var node: Card = _stage.board.card_node(StringName(card_id))
		# Name and description together are the caption, for assistive tools.
		assert_str("%s. %s" % [node.accessibility_name, node.accessibility_description]).is_equal(
			DESCRIPTIONS[card_id]
		)
		assert_str(node.tooltip_text).is_empty()
		assert_str("%s. %s" % [node.accessibility_name, node.accessibility_description]).is_equal(
			DESCRIPTIONS[card_id]
		)
		var face: LessonCardFace = node.get_layout() as LessonCardFace
		assert_bool(face.focus_ring).is_true()
	# Focus and the teaching highlight are separate marks.
	var four: LessonCardFace = _stage.board.card_node(&"4S").get_layout() as LessonCardFace
	var five: LessonCardFace = _stage.board.card_node(&"5C").get_layout() as LessonCardFace
	assert_bool(four.highlighted).is_false()
	assert_bool(five.highlighted).is_true()
	assert_bool(five.focus_ring).is_false()


func test_keyboard_refusal_explains_and_changes_nothing() -> void:
	_start()
	await _driver.advance_to_input(_stage)
	var earlier: LessonObservation = _stage.session.observe()
	var refusals: int = 0
	for card_id: String in ["4S", "8H"]:
		await _driver.focus_card(_stage, card_id)
		await _driver.press(KEY_ENTER)
		refusals += 1
		var later: LessonObservation = _stage.session.observe()
		assert_int(later.refusal_count).is_equal(refusals)
		assert_str(later.state_fingerprint).is_equal(earlier.state_fingerprint)
		assert_int(later.phase).is_equal(LessonObservation.Phase.LEARNER_INPUT)
		assert_array(_ids(_stage.board.hand_card_ids(Hearts.Seat.LEARNER))).contains_exactly(
			["5C", "KC", "4S", "8H"]
		)
		assert_array(_ids(_stage.board.trick_card_ids())).contains_exactly(["JC", "9C"])
		assert_array(_highlights()).contains_exactly(["5C", "KC"])
		assert_str(_stage.balloon.line_text()).is_equal(
			(
				"%s cannot be played. Clubs were led. Play one of your clubs."
				% ("The four of spades" if card_id == "4S" else "The eight of hearts")
			)
		)
		# The refused card keeps focus, so the learner can go on from it.
		assert_str(String(_stage.board.focused_card_id())).is_equal(card_id)
	assert_bool(_stage.board.is_input_enabled()).is_true()


func test_keyboard_plays_the_five_and_william_takes_the_queen() -> void:
	_start()
	await _driver.advance_to_input(_stage)
	await _driver.focus_card(_stage, "5C")
	await _driver.press(KEY_ENTER)
	assert_str(_stage.balloon.speaker_text()).is_equal("James")
	assert_str(_stage.balloon.line_text()).is_equal(JAMES_LINE)
	assert_array(_highlights()).contains_exactly(["QS"])
	await _driver.press(KEY_SPACE)
	assert_str(_stage.balloon.speaker_text()).is_equal("William")
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_TAKES)
	assert_str(_stage.balloon.footer_text()).is_equal(
		(
			"William takes the trick. The jack of clubs was the highest club. "
			+ "The queen of spades adds 13 points. Points count against whoever takes them."
		)
	)
	assert_array(_highlights()).contains_exactly(["JC", "QS"])
	assert_array(_stage.board.trick_label_texts()).contains_exactly(
		["William wins", "Emily", "You", "James"]
	)
	await _driver.press(KEY_SPACE)
	_assert_result(Hearts.Seat.WILLIAM, "William takes the trick and the queen of spades")


func test_keyboard_plays_the_king_and_the_learner_takes_the_queen() -> void:
	_start()
	await _driver.advance_to_input(_stage)
	await _driver.focus_card(_stage, "KC")
	await _driver.press(KEY_SPACE)
	await _driver.press(KEY_SPACE)
	assert_str(_stage.balloon.line_text()).is_equal(LEARNER_TAKES)
	assert_str(_stage.balloon.footer_text()).is_equal(
		(
			"You take the trick. The king of clubs was the highest club. "
			+ "The queen of spades adds 13 points. Points count against whoever takes them."
		)
	)
	assert_array(_highlights()).contains_exactly(["KC", "QS"])
	await _driver.press(KEY_SPACE)
	_assert_result(Hearts.Seat.LEARNER, "You take the trick and the queen of spades")


func test_one_advance_press_cannot_also_play_a_card() -> void:
	# With no animation the learner's turn begins inside the very press that
	# advances Emily's line. That press and its release must not reach a card.
	_start()
	await _driver.press(KEY_ENTER)
	await _driver.press(KEY_ENTER)
	assert_str(_stage.balloon.line_text()).is_equal(EMILY_LINE)
	await _driver.key_down(KEY_ENTER)
	assert_bool(_stage.board.is_input_enabled()).is_true()
	assert_str(String(_stage.board.focused_card_id())).is_equal("5C")
	await _driver.key_up(KEY_ENTER)
	await _driver.frames(4)
	assert_int(_stage.session.observe().phase).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	assert_array(_ids(_stage.board.trick_card_ids())).contains_exactly(["JC", "9C"])
	assert_int(_stage.board.hand_card_ids(Hearts.Seat.LEARNER).size()).is_equal(4)
	assert_int(_stage.session.observe().refusal_count).is_equal(0)


func test_double_presses_and_stale_reports_commit_once() -> void:
	_start(0.15)
	await _driver.advance_to_input(_stage)
	assert_bool(_stage.board.is_input_enabled()).is_true()
	var input_step: int = _stage.session.observe().step_id
	# A double activation of one card plays it once.
	var five: Card = _stage.board.card_node(&"5C")
	five.card_clicked.emit(five)
	five.card_clicked.emit(five)
	var king: Card = _stage.board.card_node(&"KC")
	king.card_clicked.emit(king)
	assert_int(_stage.session.observe().phase).is_equal(LessonObservation.Phase.ANIMATING)
	var james_spoke: bool = await _driver.until(
		func() -> bool: return _stage.balloon.line_text() == JAMES_LINE
	)
	assert_bool(james_spoke).is_true()
	assert_int(_stage.session.observe().phase).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_int(_stage.session.observe().active_seat).is_equal(Hearts.Seat.JAMES)
	assert_array(_ids(_stage.board.trick_card_ids())).contains_exactly(["JC", "9C", "5C"])
	assert_array(_ids(_stage.board.hand_card_ids(Hearts.Seat.LEARNER))).contains_exactly(
		["KC", "4S", "8H"]
	)
	# Reports that answer an earlier step are ignored.
	var earlier: LessonObservation = _stage.session.observe()
	_stage.board.card_picked.emit(&"KC")
	_stage.board.play_finished.emit(input_step)
	_stage.board.play_finished.emit(earlier.step_id - 1)
	var later: LessonObservation = _stage.session.observe()
	assert_int(later.step_id).is_equal(earlier.step_id)
	assert_str(later.state_fingerprint).is_equal(earlier.state_fingerprint)
	await _driver.advance_to_input(_stage)
	assert_bool(_stage.is_result_shown()).is_true()
	assert_array(_stage.session.result().score_deltas).contains_exactly([13, 0, 0, 0])
	assert_int(_stage.session.result().cue_ids.size()).is_equal(1)


func test_a_press_right_after_a_line_appears_is_swallowed() -> void:
	# A long guard, so a slow machine still presses within it.
	_start(0.0, 1.5)
	await _driver.press(KEY_SPACE)
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	await _driver.seconds(1.6)
	await _driver.press(KEY_SPACE)
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_REMARK)
	# The double press that follows at once does not skip the new line.
	await _driver.press(KEY_SPACE)
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_REMARK)
	assert_array(_stage.board.trick_card_ids()).is_empty()
	# Two presses that arrive in one frame advance one line, not two.
	await _driver.seconds(1.6)
	Input.parse_input_event(_key_event(KEY_SPACE, true))
	Input.parse_input_event(_key_event(KEY_SPACE, false))
	Input.parse_input_event(_key_event(KEY_SPACE, true))
	Input.parse_input_event(_key_event(KEY_SPACE, false))
	await _driver.frames(4)
	assert_str(_stage.balloon.line_text()).is_equal(EMILY_LINE)
	assert_array(_ids(_stage.board.trick_card_ids())).contains_exactly(["JC"])


func test_restart_restores_the_fixture_and_allows_the_other_choice() -> void:
	_start()
	await _driver.play_through(_stage, "5C")
	_assert_result(Hearts.Seat.WILLIAM, "William takes the trick and the queen of spades")
	var first: LessonResult = _stage.session.result()
	await _driver.press(KEY_R)
	assert_bool(_stage.is_result_shown()).is_false()
	var restarted: LessonObservation = _stage.session.observe()
	assert_int(restarted.cards_in_hands).is_equal(16)
	assert_array(restarted.cue_ids).is_empty()
	assert_array(restarted.scores).contains_exactly([0, 0, 0, 0])
	var fixture: HeartsFixture = LessonTestSupport.load_fixture()
	for seat: Hearts.Seat in Hearts.seats():
		assert_array(_ids(_stage.board.hand_card_ids(seat))).contains_exactly(
			Array(fixture.hands[seat])
		)
		assert_str(_stage.board.score_text(seat)).is_equal("0 points")
	assert_array(_stage.board.trick_card_ids()).is_empty()
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	await _driver.play_through(_stage, "KC")
	_assert_result(Hearts.Seat.LEARNER, "You take the trick and the queen of spades")
	assert_object(_stage.session.result()).is_not_same(first)
	assert_array(first.score_deltas).contains_exactly([13, 0, 0, 0])


func test_the_result_button_restarts_by_keyboard() -> void:
	_start()
	await _driver.play_through(_stage, "KC")
	assert_bool(_stage.is_result_shown()).is_true()
	await _driver.press(KEY_ENTER)
	assert_bool(_stage.is_result_shown()).is_false()
	assert_int(_stage.session.observe().cards_in_hands).is_equal(16)
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	# The press that restarted did not also advance the first line.
	assert_array(_highlights()).contains_exactly(["JC"])


func test_restart_during_an_animation_leaves_no_stale_card_or_callback() -> void:
	_start()
	_stage.board.move_seconds = ExampleDriver.LONG_FLIGHT
	assert_object(await _driver.launch(_stage, &"JC")).is_not_null()
	assert_int(_stage.session.observe().phase).is_equal(LessonObservation.Phase.ANIMATING)
	await _driver.press(KEY_R)
	await _driver.frames(4)
	var later: LessonObservation = _stage.session.observe()
	assert_int(later.phase).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_str(String(later.line_key)).is_equal("reason_create_void")
	assert_int(later.cards_in_hands).is_equal(16)
	assert_array(_stage.board.trick_card_ids()).is_empty()
	assert_array(_ids(_stage.board.hand_card_ids(Hearts.Seat.WILLIAM))).contains_exactly(
		["JC", "4D", "7D", "KH"]
	)
	assert_array(_highlights()).contains_exactly(["JC"])
	assert_array(_stage.board.trick_label_texts()).contains_exactly(["", "", "", ""])


func test_a_line_nobody_authored_falls_back_to_the_rule_text() -> void:
	# James holds a club here, so he is forced and has no authored line.
	_start(0.0, 0.0, LessonTestSupport.fixture_with_james_club())
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	await _driver.press(KEY_SPACE)
	# William's remark about James is withheld, so Emily speaks next.
	assert_str(_stage.balloon.line_text()).is_equal(EMILY_LINE)
	await _driver.advance_to_input(_stage)
	await _driver.focus_card(_stage, "KC")
	await _driver.press(KEY_ENTER)
	assert_str(String(_stage.session.observe().line_key)).is_equal("reason_forced_play")
	assert_str(_stage.balloon.speaker_text()).is_equal("Table")
	assert_str(_stage.balloon.line_text()).is_equal("Two of clubs. Can play. Follows clubs.")
	await _driver.advance_to_input(_stage)
	assert_bool(_stage.session.result().queen_taken).is_false()
	assert_array(_stage.session.result().cue_ids).is_empty()


func test_displayed_points_come_from_the_ruleset_in_play() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.ruleset.queen_of_spades_points = 7
	_start(0.0, 0.0, fixture)
	await _driver.advance_to_input(_stage)
	await _driver.focus_card(_stage, "KC")
	await _driver.press(KEY_ENTER)
	await _driver.press(KEY_SPACE)
	(
		assert_bool(_stage.balloon.footer_text().contains("The queen of spades adds 7 points."))
		. is_true()
	)
	await _driver.press(KEY_SPACE)
	assert_bool(_stage.result_text().contains("You +7")).is_true()
	assert_str(_stage.board.score_text(Hearts.Seat.LEARNER)).is_equal("7 points")


func test_a_concealed_hand_is_built_from_backs_only() -> void:
	_start()
	var hidden: Array[PlayingCard] = LessonTestSupport.cards(["QS", "AD", "6D", "2H"])
	var open: Array[PlayingCard] = LessonTestSupport.cards(["5C", "KC"])
	var seats: Array[TableSeatView] = [
		TableSeatView.new(Hearts.Seat.WILLIAM, true, open),
		TableSeatView.new(Hearts.Seat.EMILY, true, [] as Array[PlayingCard]),
		TableSeatView.new(Hearts.Seat.LEARNER, true, [] as Array[PlayingCard]),
		TableSeatView.new(Hearts.Seat.JAMES, false, hidden),
	]
	var view: TableSnapshot = TableSnapshot.new(
		&"test.concealed", seats, [] as Array[TrickPlay], Hearts.Seat.WILLIAM, [0, 0, 0, 0]
	)
	_stage.board.rebuild(view)
	await _driver.frames(3)
	assert_array(_stage.board.hand_card_ids(Hearts.Seat.JAMES)).is_empty()
	assert_object(_stage.board.card_node(&"QS")).is_null()
	var backs: Array[Node] = _stage.board.find_child("HandJames", true, false).find_children(
		"*", "Card", true, false
	)
	var live: int = 0
	for node: Node in backs:
		var back: Card = node as Card
		if back.is_queued_for_deletion():
			continue
		live += 1
		assert_object(back.card_data).is_null()
		assert_str(back.accessibility_name).is_equal("Face-down card")
		assert_str(back.tooltip_text).is_empty()
	assert_int(live).is_equal(4)


func _start(
	move_seconds: float = 0.0, read_seconds: float = 0.0, fixture: HeartsFixture = null
) -> void:
	_stage = ExampleDriver.make_stage(move_seconds, read_seconds)
	add_child(_stage)
	var report: SetupReport = _stage.begin(fixture)
	assert_bool(report.is_ok()).is_true()
	assert_bool(ExampleDriver.read_objective(_stage)).is_true()


func _assert_result(taker: Hearts.Seat, title: String) -> void:
	assert_bool(_stage.is_result_shown()).is_true()
	var result: LessonResult = _stage.session.result()
	assert_object(result).is_not_null()
	assert_bool(result.queen_taken).is_true()
	assert_int(result.queen_recipient).is_equal(taker)
	var expected: Array[int] = [0, 0, 0, 0]
	expected[taker] = 13
	assert_array(result.score_deltas).contains_exactly(expected)
	assert_array(result.cue_ids).contains_exactly([&"hearts.last_club/trick1/queen_taken"])
	assert_bool(_stage.result_text().begins_with(title)).is_true()
	assert_bool(_stage.result_text().contains("The queen of spades adds 13 points.")).is_true()
	assert_bool(_stage.result_text().contains("was the highest club.")).is_true()
	for seat: Hearts.Seat in Hearts.seats():
		assert_str(_stage.board.score_text(seat)).is_equal(
			"13 points" if seat == taker else "0 points"
		)
	assert_array(_stage.board.trick_card_ids()).is_empty()
	assert_array(_highlights()).is_empty()
	assert_str(_stage.balloon.line_text()).is_empty()


func _highlights() -> Array[String]:
	return _ids(_stage.board.highlighted_ids())


func _ids(card_ids: Array[StringName]) -> Array[String]:
	var texts: Array[String] = []
	for card_id: StringName in card_ids:
		texts.append(String(card_id))
	return texts


func _key_event(keycode: Key, pressed: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	return event
