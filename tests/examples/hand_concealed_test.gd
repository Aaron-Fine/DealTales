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
	assert_str(_stage.hud.facts_text()).contains("Hands face down")
	assert_str(_stage.hud.facts_text()).not_contains("Seed")
	var played: Array[Hearts.Seat] = []
	var check: Callable = func(_id: StringName, seat: Hearts.Seat) -> void:
		if not Hearts.is_learner(seat) and not played.has(seat):
			played.append(seat)
			assert_int(_stage.board.hand_nodes(seat).size()).is_equal(12)
			assert_str(_stage.hud.plate_text(seat)).contains("12 cards")
	_stage.board.card_played.connect(check)
	await _driver.act()
	await _driver.to_input()
	await _driver.act()
	await _driver.to_input()
	assert_int(played.size()).is_equal(3)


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
	_stage.board.hand_nodes(Hearts.Seat.EMILY)[0].tooltip_text = ""
	assert_array(_driver.leaks()).is_empty()
	# A face an effect draws for a moment is a card on the table too.
	var planted: LessonCardFace = _plant(hidden)
	assert_array(_driver.leaks()).contains(["%s is drawn by a face" % hidden.id])
	planted.free()
	assert_array(_driver.leaks()).is_empty()
	# Put a scored session behind a live table, then expose its panel too.
	var setup: HandSetup = StandoutScript.setup(11, Hearts.Visibility.CONCEALED)
	setup.allow_review = true
	var scored: HandHarness = HandHarness.started(setup)
	StandoutScript.follow(scored, StandoutScript.learner_actions(StandoutScript.headless(setup)))
	var live: HandSession = _stage.session
	_stage._session = scored.session
	_stage.review_panel = HandStage.ReviewPanel.new()
	_stage.review_panel.review = scored.session.review()
	add_child(_stage.review_panel)
	assert_array(_driver.leaks()).contains_exactly(
		["review offered before the score", "review reachable during play"]
	)
	_stage.review_panel.free()
	_stage.review_panel = null
	_stage._session = live
	assert_array(_driver.leaks()).is_empty()


## V9 of the v0.3 review: the queen of spades is named by the rules, in
## lower case, whoever holds her. The scan lets a sentence of the rules
## stand and nothing else: a claim about where she is fails in any case.
func test_the_scan_tells_a_rule_about_the_queen_from_a_claim_about_her() -> void:
	var seed_value: int = 0
	for candidate: int in range(1, 40):
		var dealt: HeartsGame = HandTestSupport.begun_game(HandTestSupport.seeded(candidate))
		var held: bool = false
		for card: PlayingCard in dealt.current_round.hand(Hearts.Seat.LEARNER):
			held = held or card.is_queen_of_spades()
		if not held:
			seed_value = candidate
			break
	_begin(seed_value, Hearts.Visibility.CONCEALED)
	await _driver.to_input()
	var queen: StringName = &"QS"
	assert_array(_driver.leaks()).is_empty()
	assert_bool(_driver.seen.has(queen)).is_false()
	# The standing reminder names her, and may.
	assert_str(_stage.hud.rules_text()).contains("the queen of spades costs")
	var rule: String = HeartsRuleText.REASON_TEXTS[Hearts.RuleReason.HEARTS_OR_QUEEN_NOT_PLAYED]
	_stage.hud.set_line(rule)
	assert_array(_driver.leaks()).is_empty()
	for claim: String in [
		"Emily holds the queen of spades.",
		"emily was passed the QUEEN OF SPADES",
		"%s Emily keeps the queen of spades for later." % rule,
		"Lowest score wins. Hearts cost 1, the queen of spades costs 13, and James has her.",
		"James is short of spades. Q♠ is his.",
	]:
		_stage.hud.set_line(claim)
		assert_array(_driver.leaks()).override_failure_message("not found: %s" % claim).contains(
			["%s is named in text" % queen]
		)
	# In what an assistive tool reads and in a tooltip too.
	_stage.hud.set_line("")
	_stage.talk.tooltip_text = "the queen of spades is with William"
	assert_array(_driver.leaks()).contains(["%s is named in text" % queen])
	_stage.talk.tooltip_text = ""
	_stage.hud.tools.button(&"skip").accessibility_description = "Emily has the queen of spades"
	assert_array(_driver.leaks()).contains(["%s is named in text" % queen])
	_stage.hud.tools.button(&"skip").accessibility_description = ""
	assert_array(_driver.leaks()).is_empty()
	# Any other card has no rule that names it: lower case fails as well.
	var hidden: PlayingCard = _hidden_card()
	_stage.hud.set_line("someone holds the %s" % HeartsRuleText.card_name(hidden).to_lower())
	assert_array(_driver.leaks()).contains(["%s is named in text" % hidden.id])


func test_the_scan_holds_while_cards_are_in_the_air() -> void:
	# Every duration this test turns on is one no test outlives. Each
	# checkpoint is reached by a condition and left by a restart.
	_make(11, Hearts.Visibility.CONCEALED)
	var board: HandBoard = _stage.board
	# The deal, with the cards still arriving.
	board.deal_stagger = ExampleDriver.LONG_FLIGHT
	assert_bool(_stage.begin().is_ok()).is_true()
	await _driver.frames()
	assert_bool(board.dealing).is_true()
	assert_array(_driver.leaks()).is_empty()
	assert_int(_driver.seen.size()).is_equal(13)
	board.deal_stagger = 0.0
	await _driver.press(KEY_R)
	# The exchange, with the learner's cards and the card backs in flight.
	await _driver.to_input()
	assert_array(_driver.leaks()).is_empty()
	board.sweep_seconds = ExampleDriver.LONG_FLIGHT
	await _driver.pass_cards(HandSceneDriver.highest(_driver.learner_cards(), 3))
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.PASS_ANIMATING)
	assert_int(board.fx.get_child_count()).is_equal(12)
	assert_array(_driver.leaks(false)).is_empty()
	assert_int(_driver.seen.size()).is_equal(13)
	var hidden: PlayingCard = _hidden_card()
	var planted: LessonCardFace = _plant(hidden)
	assert_array(_driver.leaks(false)).contains(["%s is drawn by a face" % hidden.id])
	planted.free()
	# A restart in the middle of it, with the new deal arriving slowly.
	board.deal_stagger = ExampleDriver.LONG_FLIGHT
	await _driver.press(KEY_R)
	assert_bool(board.dealing).is_true()
	assert_bool(board.fx.is_idle()).is_true()
	assert_array(_driver.leaks()).is_empty()
	assert_int(_driver.seen.size()).is_equal(13)
	board.deal_stagger = 0.0
	board.sweep_seconds = 0.0
	await _driver.press(KEY_R)
	# The sweep of a finished trick to its taker.
	await _driver.to_input()
	await _driver.act()
	await _driver.to_input()
	board.sweep_seconds = ExampleDriver.LONG_FLIGHT
	await _driver.act()
	await _driver.until(func() -> bool: return not board.fx.is_idle())
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.COLLECTING)
	assert_int(board.fx.get_child_count()).is_equal(4)
	assert_array(_driver.leaks()).is_empty()
	# And a restart in the middle of that. The swept cards are unknown again.
	board.deal_stagger = ExampleDriver.LONG_FLIGHT
	await _driver.press(KEY_R)
	assert_bool(board.dealing).is_true()
	assert_bool(board.fx.is_idle()).is_true()
	assert_array(_driver.leaks()).is_empty()
	assert_int(_driver.seen.size()).is_equal(13)


func test_a_two_hand_concealed_match_is_scanned_hand_by_hand() -> void:
	_make(21, Hearts.Visibility.CONCEALED, 2)
	assert_bool(_stage.begin().is_ok()).is_true()
	var points: int = 0
	var first_of_second: int = -1
	while await _driver.to_input() and _driver.results.is_empty():
		points += 1
		assert_array(_driver.leaks()).is_empty()
		_check_payloads()
		if _stage.session.observe().hand_number == 2 and first_of_second < 0:
			# The ledger starts again with the deal: thirteen cards are known.
			first_of_second = _driver.seen.size()
		await _driver.act()
	assert_int(first_of_second).is_equal(13)
	# Two passes or one, thirteen turns and a score for each hand.
	assert_bool(points >= 29).is_true()
	assert_int(_driver.results[0].hands_played).is_equal(2)


func test_a_hand_plays_the_same_open_and_concealed() -> void:
	var records: Array[String] = []
	var totals: Array[Array] = []
	var cues: Array[Array] = []
	for visibility: Hearts.Visibility in [Hearts.Visibility.OPEN, Hearts.Visibility.CONCEALED]:
		_begin(11, visibility)
		var result: MatchResult = await _driver.play_out()
		assert_object(result).is_not_null()
		assert_int(_driver.plays_started.size()).is_equal(52)
		assert_bool(_stage.hud.is_score_shown()).is_true()
		assert_array(_stage.board.trick_card_ids()).is_empty()
		assert_array(_stage.board.highlighted_ids()).is_empty()
		for seat: Hearts.Seat in Hearts.seats():
			assert_array(_stage.board.hand_nodes(seat)).is_empty()
		records.append(str(result.hands[0].actions))
		totals.append(result.totals)
		cues.append(result.cue_ids)
		_stage.free()
		await get_tree().process_frame
	assert_str(records[1]).is_equal(records[0])
	assert_array(totals[1]).is_equal(totals[0])
	assert_array(cues[1]).is_equal(cues[0])


func test_h1_nothing_the_table_is_given_names_the_seed_or_the_deal() -> void:
	# Nothing the session hands the table or the lines may carry the seed or
	# the deal's ID. The host knows the seed, and a concealed table keeps it
	# to itself while a hand is in play: it is given once, with the score.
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
		var at_score: bool = _driver.phase() == HandObservation.Phase.HAND_RESULT_LINE
		assert_int(shown.count(str(seed_value))).is_equal(1 if at_score else 0)
		assert_str(_stage.hud.score_seed_text).is_equal("Seed 987654321" if at_score else "")
		assert_str(shown).not_contains("hearts.seed")
		assert_str(_stage.hud.facts_text()).not_contains("Seed")
		await _driver.act()
	assert_int(points).is_equal(15)
	# The host's result is where the private identity lives.
	var result: MatchResult = _driver.results[0]
	assert_str(String(result.hands[0].deal.deal_id)).is_equal("hearts.seed.987654321/hand1")
	assert_str(String(result.hands[0].hand_id)).is_equal("hearts.match/hand1")
	# The match is over and its score is still up: the seed is there, once.
	assert_str(_stage.hud.score_seed_text).is_equal("Seed 987654321")
	assert_int(HandSceneDriver.all_text(_stage).count(str(seed_value))).is_equal(1)
	assert_str(_stage.hud.facts_text()).not_contains("Seed")
	# "Play again" deals: the seed is off the table again.
	await _driver.press(KEY_ENTER)
	await _driver.to_input()
	assert_int(_stage.session.observe().tricks_settled).is_equal(0)
	assert_int(HandSceneDriver.all_text(_stage).count(str(seed_value))).is_equal(0)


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
	# The lines of this deal. A card of an earlier deal is unknown again.
	for line: LessonLine in _driver.lines.slice(_driver.lines_before_deal):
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


## A face as an effect makes one: a bare drawing with a card's data, under
## the board's effect layer.
func _plant(card: PlayingCard) -> LessonCardFace:
	var face: LessonCardFace = LessonCardFace.new()
	face.card_resource = LessonCardData.new().show_card(card)
	_stage.board.fx.add_child(face)
	return face


func _begin(seed_value: int, visibility: Hearts.Visibility) -> void:
	_make(seed_value, visibility)
	assert_bool(_stage.begin().is_ok()).is_true()


## A stage in the tree that has not begun, so a test can set its pace.
func _make(seed_value: int, visibility: Hearts.Visibility, hands: int = 1) -> void:
	_driver = HandSceneDriver.new(get_tree())
	var settings: PlaySettings = PlaySettings.plain()
	settings.seed_text = str(seed_value)
	settings.visibility = visibility
	if hands > 1:
		settings.length_kind = MatchLength.Kind.FIXED_HANDS
		settings.hand_count = hands
	_stage = _driver.make(settings)
	add_child(_stage)
