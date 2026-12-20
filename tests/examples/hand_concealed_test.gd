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


func test_h1_nothing_the_table_is_given_names_the_seed_or_the_deal() -> void:
	# The strip shows the seed because the host knows it. Nothing the
	# session hands the table or the lines may carry it, or the deal's ID.
	var seed_value: int = 987654321
	_begin(seed_value, Hearts.Visibility.CONCEALED)
	var private: Array[String] = [
		str(seed_value), "hearts.seed", str(DealRandom.from_seed(seed_value).state)
	]
	var points: int = 0
	while await _driver.to_input() and _driver.results.is_empty():
		points += 1
		var given: String = _given()
		for text: String in private:
			assert_str(given).not_contains(text)
		assert_str(String(_stage.session.observe().table.fixture_id)).is_equal("hearts.match/hand1")
		var shown: String = HandSceneDriver.all_text(_stage)
		assert_int(shown.count(str(seed_value))).is_equal(1)
		assert_str(shown).not_contains("hearts.seed")
		await _driver.act()
	assert_int(points).is_equal(15)
	# The host's result is where the private identity lives.
	var result: MatchResult = _driver.results[0]
	assert_str(String(result.hands[0].deal.deal_id)).is_equal("hearts.seed.987654321/hand1")
	assert_str(String(result.hands[0].hand_id)).is_equal("hearts.match/hand1")
	assert_str(_stage.hud.facts_text()).contains("Seed 987654321")


func test_h1_the_scan_finds_a_seed_that_is_given() -> void:
	_begin(987654321, Hearts.Visibility.CONCEALED)
	await _driver.to_input()
	assert_str(_given()).not_contains("hearts.seed")
	var none: Array[PlayingCard] = []
	var line: LessonLine = LessonLine.new(
		&"hearts.seed.987654321/hand1", Hearts.Speaker.TABLE, false, none
	)
	_driver.lines.append(line)
	assert_str(_given()).contains("hearts.seed.987654321")


func test_h2_the_table_knows_no_leader_until_the_pass_is_shown() -> void:
	# Two deals that differ only in which opponent holds the two of clubs.
	var two: PlayingCard = PlayingCard.from_id(&"2C")
	var deal: HeartsDeal = DealTestSupport.seed_deal(11)
	var holder: Hearts.Seat = Hearts.Seat.LEARNER
	var seed_value: int = 11
	while Hearts.is_learner(holder):
		seed_value += 1
		deal = DealTestSupport.seed_deal(seed_value)
		for seat: Hearts.Seat in Hearts.seats():
			if deal.hand(seat).has(two):
				holder = seat
	var other: Hearts.Seat = (
		Hearts.Seat.WILLIAM if holder != Hearts.Seat.WILLIAM else Hearts.Seat.EMILY
	)
	var twin: HeartsDeal = DealTestSupport.swapped_deal(
		deal, holder, two, other, deal.hand(other)[0]
	)
	var given: Array[String] = []
	var shown: Array[String] = []
	for dealt: HeartsDeal in [deal, twin]:
		_begin_deal(dealt)
		await _driver.to_input()
		assert_int(_driver.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
		var view: TableSnapshot = _stage.session.observe().table
		assert_bool(view.has_leader).is_false()
		assert_str(_turn_marks()).is_empty()
		assert_array(_driver.leaks()).is_empty()
		given.append(_given())
		shown.append(_hud_text())
		# Choosing cards and a refused offer tell nothing either.
		await _driver.press(KEY_P)
		assert_bool(_stage.session.observe().table.has_leader).is_false()
		assert_str(_turn_marks()).is_empty()
		given.append(_given())
		shown.append(_hud_text())
		_stage.free()
		await get_tree().process_frame
	assert_str(given[2]).is_equal(given[0])
	assert_str(given[3]).is_equal(given[1])
	assert_str(shown[2]).is_equal(shown[0])
	assert_str(shown[3]).is_equal(shown[1])
	# After the pass the leader is public, and the two tables differ.
	_begin_deal(deal)
	await _driver.to_input()
	await _driver.act()
	await _driver.to_input()
	assert_bool(_stage.session.observe().table.has_leader).is_true()


## Everything the session has handed the table and the lines, every field
## of every object written out.
func _given() -> String:
	var writer: AudienceLog = AudienceLog.new()
	var parts: PackedStringArray = PackedStringArray()
	parts.append(writer.describe(_stage.session.observe(), 0))
	for line: LessonLine in _driver.lines:
		parts.append(writer.describe(line, 0))
	return "\n".join(parts)


## The words on the strip, the plates and the line.
func _hud_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append(_stage.hud.facts_text())
	parts.append(_stage.hud.line_text())
	parts.append(_stage.hud.caption_text())
	for seat: Hearts.Seat in Hearts.seats():
		parts.append(_stage.hud.plate_text(seat))
	return "\n".join(parts)


## The plates that mark a seat as the one to play, joined.
func _turn_marks() -> String:
	var marked: PackedStringArray = PackedStringArray()
	for seat: Hearts.Seat in Hearts.seats():
		for mark: String in HandHud.TURN_TEXTS.values():
			if _stage.hud.plate_text(seat).contains(mark):
				marked.append(Hearts.seat_key(seat))
	return ",".join(marked)


func _begin_deal(dealt: HeartsDeal) -> void:
	_driver = HandSceneDriver.new(get_tree())
	_stage = _driver.make()
	add_child(_stage)
	var setup: HandSetup = HandSetup.from_deal(
		HeartsSettings.default_ruleset(), dealt, Hearts.Visibility.CONCEALED
	)
	assert_bool(_stage.begin(setup).is_ok()).is_true()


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
