# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## POC-P10 on the rendered tree: a concealed table holds card backs only
## and says nothing about a card nobody has seen, at every point of a hand,
## and the hand plays out exactly as it does face up.

var _driver: HandSceneDriver
var _stage: HandStage


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await get_tree().process_frame


func test_a_concealed_table_never_holds_or_names_a_hidden_card() -> void:
	for seed_value: int in [5, 11]:
		_begin(seed_value, Hearts.Visibility.CONCEALED)
		var points: int = 0
		while await _driver.to_input() and _driver.results.is_empty():
			points += 1
			assert_array(_driver.leaks()).is_empty()
			_check_payloads()
			await _driver.act()
		assert_array(_driver.leaks()).is_empty()
		assert_int(points).is_equal(15)
		_stage.free()
		await get_tree().process_frame


func test_hidden_seats_hold_card_backs_and_a_count() -> void:
	_begin(11, Hearts.Visibility.CONCEALED)
	await _driver.to_input()
	for seat: Hearts.Seat in [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]:
		var nodes: Array[Card] = _stage.board.hand_nodes(seat)
		assert_int(nodes.size()).is_equal(13)
		for node: Card in nodes:
			assert_bool(node is CardTable.CardBack).is_true()
			assert_object(node.card_data).is_null()
			assert_str(node.accessibility_name).is_equal("Face-down card")
			assert_int(node.get_focus_mode_with_override()).is_equal(Control.FOCUS_NONE)
			assert_int(node.get_mouse_filter_with_override()).is_equal(Control.MOUSE_FILTER_IGNORE)
		assert_array(_stage.board.hand_card_ids(seat)).is_empty()
		assert_str(_stage.hud.plate_text(seat)).contains("13 cards")
	assert_int(_stage.board.hand_card_ids(Hearts.Seat.LEARNER).size()).is_equal(13)
	assert_str(_stage.hud.facts_text()).contains("hands concealed")


func test_the_scan_finds_a_card_that_is_shown_or_named() -> void:
	# The scan itself must be able to fail: an open table leaks by design.
	_begin(11, Hearts.Visibility.OPEN)
	await _driver.to_input()
	var open_leaks: PackedStringArray = _driver.leaks()
	assert_bool(open_leaks.size() >= 39).is_true()
	_stage.free()
	await get_tree().process_frame
	_begin(11, Hearts.Visibility.CONCEALED)
	await _driver.to_input()
	assert_array(_driver.leaks()).is_empty()
	var hidden: PlayingCard = _hidden_card()
	_stage.hud.set_caption("%s." % HeartsRuleText.card_name(hidden))
	assert_array(_driver.leaks()).contains(["%s is named in text" % hidden.id])
	_stage.hud.set_caption("")
	_stage.board.hand_nodes(Hearts.Seat.EMILY)[0].tooltip_text = "x"
	assert_array(_driver.leaks()).contains(["a card back of seat 1 is described"])


func test_a_hand_plays_the_same_open_and_concealed() -> void:
	var records: Array[String] = []
	var totals: Array[Array] = []
	var cues: Array[Array] = []
	for visibility: Hearts.Visibility in [Hearts.Visibility.OPEN, Hearts.Visibility.CONCEALED]:
		_begin(11, visibility)
		var result: MatchResult = await _driver.play_out()
		assert_object(result).is_not_null()
		records.append(str(result.hands[0].actions))
		totals.append(result.totals)
		cues.append(result.cue_ids)
		_stage.free()
		await get_tree().process_frame
	assert_str(records[1]).is_equal(records[0])
	assert_array(totals[1]).is_equal(totals[0])
	assert_array(cues[1]).is_equal(cues[0])


## No line and no highlight carries a card the audience has not seen.
func _check_payloads() -> void:
	var observation: HandObservation = _stage.session.observe()
	for card: PlayingCard in observation.highlights:
		assert_bool(_driver.seen.has(card.id)).is_true()
	for seat_view: TableSeatView in observation.table.seats:
		if not Hearts.is_learner(seat_view.seat):
			assert_bool(seat_view.face_up).is_false()
			assert_array(seat_view.cards).is_empty()
	for line: LessonLine in _driver.lines:
		for card: PlayingCard in line.cards:
			assert_bool(_driver.seen.has(card.id)).is_true()
		if line.card != null:
			assert_bool(_driver.seen.has(line.card.id)).is_true()
	for card_id: StringName in _stage.board.highlighted_ids():
		assert_bool(_driver.seen.has(card_id)).is_true()


func _hidden_card() -> PlayingCard:
	for card: PlayingCard in PlayingCard.deck():
		if not _driver.seen.has(card.id) and not card.is_queen_of_spades():
			return card
	return null


func _begin(seed_value: int, visibility: Hearts.Visibility) -> void:
	_driver = HandSceneDriver.new(get_tree())
	var settings: PlaySettings = PlaySettings.new()
	settings.seed_text = str(seed_value)
	settings.visibility = visibility
	_stage = _driver.make(settings)
	add_child(_stage)
	assert_bool(_stage.begin().is_ok()).is_true()
