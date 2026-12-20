# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## P10, headless part, and the groundwork for T02 and N02: a concealed run
## with identical choices plays the same game and sends the ports nothing
## about a card the learner could not know.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER
const SEEDS: Array[int] = [3, 7, 19, 40]


func _played(seed_value: int, visibility: Hearts.Visibility, hands: int = 1) -> HandHarness:
	var length: MatchLength = MatchLength.fixed_hands(hands)
	var harness: HandHarness = HandHarness.started(
		HandTestSupport.seeded(seed_value, length, visibility)
	)
	harness.play_out()
	return harness


## Every card the learner has held in one hand: dealt or received.
func _held_by_learner(record: HandRecord) -> Array[PlayingCard]:
	var held: Array[PlayingCard] = record.deal.hand(LEARNER)
	var direction: Hearts.PassDirection = HandTestSupport.rules().pass_direction(record.hand_number)
	for action: HandAction in record.actions:
		if action.kind != HandAction.Kind.PASS:
			continue
		if Hearts.pass_target(action.seat, direction) == LEARNER:
			held.append_array(action.cards)
	return held


func _plays(record: HandRecord) -> Array[PlayingCard]:
	var played: Array[PlayingCard] = []
	for action: HandAction in record.actions:
		if action.kind == HandAction.Kind.PLAY:
			played.append_array(action.cards)
	return played


func test_p10_concealed_and_open_runs_play_the_same_game() -> void:
	for seed_value: int in SEEDS:
		var open: HandHarness = _played(seed_value, Hearts.Visibility.OPEN)
		var concealed: HandHarness = _played(seed_value, Hearts.Visibility.CONCEALED)
		assert_str(concealed.played_ids()).is_equal(open.played_ids())
		var open_result: MatchResult = open.results[0]
		var concealed_result: MatchResult = concealed.results[0]
		assert_str(concealed_result.hands[0].fingerprint()).is_equal(
			open_result.hands[0].fingerprint()
		)
		assert_array(concealed_result.totals).is_equal(open_result.totals)
		assert_array(concealed_result.cue_ids).is_equal(open_result.cue_ids)
		assert_array(concealed.lines.keys()).is_equal(open.lines.keys())
		assert_int(concealed_result.boundary.visibility).is_equal(Hearts.Visibility.CONCEALED)
		assert_int(open_result.boundary.visibility).is_equal(Hearts.Visibility.OPEN)


func test_p10_hidden_seats_are_card_backs_with_a_count_and_no_card() -> void:
	var harness: HandHarness = _played(7, Hearts.Visibility.CONCEALED)
	var views: Array[TableSnapshot] = harness.table.shown.duplicate()
	for pass_view: PassView in harness.table.pass_views:
		views.append(pass_view.after)
	views.append(harness.session.observe().table)
	assert_int(views.size()).is_greater(2)
	for view: TableSnapshot in views:
		for seat_view: TableSeatView in view.seats:
			if seat_view.seat == LEARNER:
				assert_bool(seat_view.face_up).is_true()
				assert_int(seat_view.cards.size()).is_equal(seat_view.card_count)
			else:
				assert_bool(seat_view.face_up).is_false()
				assert_array(seat_view.cards).is_empty()
	assert_int(harness.table.shown[0].seats[Hearts.Seat.WILLIAM].card_count).is_equal(13)
	var pass_view: PassView = harness.table.pass_views[0]
	for seat: Hearts.Seat in HandSession.BOTS:
		assert_bool(pass_view.is_shown(seat)).is_false()
		assert_array(pass_view.given(seat)).is_empty()
		assert_array(pass_view.received(seat)).is_empty()
	assert_bool(pass_view.is_shown(LEARNER)).is_true()
	assert_int(pass_view.count).is_equal(3)


func test_p10_open_run_shows_every_hand_and_every_pass() -> void:
	var harness: HandHarness = _played(7, Hearts.Visibility.OPEN)
	for seat_view: TableSeatView in harness.table.shown[0].seats:
		assert_bool(seat_view.face_up).is_true()
		assert_int(seat_view.cards.size()).is_equal(13)
	for seat: Hearts.Seat in Hearts.seats():
		assert_int(harness.table.pass_views[0].given(seat).size()).is_equal(3)


func test_p10_nothing_sent_to_the_table_names_a_card_the_learner_could_not_know() -> void:
	for seed_value: int in SEEDS:
		var harness: HandHarness = _played(seed_value, Hearts.Visibility.CONCEALED)
		var record: HandRecord = harness.results[0].hands[0]
		var held: Array[PlayingCard] = _held_by_learner(record)
		var played: Array[PlayingCard] = _plays(record)
		assert_int(held.size()).is_equal(16)
		assert_int(harness.table.sent_cards.size()).is_greater(300)
		for index: int in range(harness.table.sent_cards.size()):
			var card: PlayingCard = harness.table.sent_cards[index]
			var public: Array[PlayingCard] = played.slice(0, harness.table.sent_after_plays[index])
			(
				assert_bool(held.has(card) or public.has(card))
				. override_failure_message(
					(
						"seed %d: %s reached %s after %d plays"
						% [
							seed_value,
							card,
							harness.table.sent_by[index],
							harness.table.sent_after_plays[index]
						]
					)
				)
				. is_true()
			)


func test_the_leak_check_does_fire_on_an_open_run() -> void:
	var harness: HandHarness = _played(3, Hearts.Visibility.OPEN)
	var record: HandRecord = harness.results[0].hands[0]
	var held: Array[PlayingCard] = _held_by_learner(record)
	var played: Array[PlayingCard] = _plays(record)
	var unknown: int = 0
	for index: int in range(harness.table.sent_cards.size()):
		var card: PlayingCard = harness.table.sent_cards[index]
		var public: Array[PlayingCard] = played.slice(0, harness.table.sent_after_plays[index])
		if not held.has(card) and not public.has(card):
			unknown += 1
	assert_int(unknown).is_greater(100)


func test_p10_no_line_names_or_raises_a_card_the_learner_could_not_know() -> void:
	for seed_value: int in SEEDS:
		var harness: HandHarness = _played(seed_value, Hearts.Visibility.CONCEALED)
		var record: HandRecord = harness.results[0].hands[0]
		var held: Array[PlayingCard] = _held_by_learner(record)
		var played: Array[PlayingCard] = _plays(record)
		for index: int in range(harness.lines.lines.size()):
			var line: LessonLine = harness.lines.lines[index]
			var public: Array[PlayingCard] = played.slice(0, harness.lines.plays_before[index])
			var mentioned: Array[PlayingCard] = line.cards
			if line.card != null:
				mentioned.append(line.card)
			if line.rule_result != null:
				mentioned.append(line.rule_result.card)
				mentioned.append_array(line.rule_result.relevant_cards)
			var text: String = line.rule_text.to_lower()
			for card: PlayingCard in PlayingCard.deck():
				if text.contains(HeartsRuleText.card_phrase(card)):
					mentioned.append(card)
			for card: PlayingCard in mentioned:
				(
					assert_bool(held.has(card) or public.has(card))
					. override_failure_message("%s names %s too early" % [line.key, card])
					. is_true()
				)
			assert_object(line.decision).is_null()
			assert_bool(line.speaker == Hearts.Speaker.TABLE).is_true()


func test_p10_focus_text_is_built_from_the_learners_own_cards_only() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(19))
	var checked: int = 0
	var guard: int = 0
	while harness.phase() != HandObservation.Phase.FINISHED and guard < 200:
		guard += 1
		harness.run()
		if harness.phase() == HandObservation.Phase.LEARNER_INPUT:
			var own: Array[PlayingCard] = harness.session.observe().table.seats[LEARNER].cards
			assert_int(harness.table.options.size()).is_equal(own.size())
			for option: RuleResult in harness.table.options:
				assert_bool(own.has(option.card)).is_true()
				assert_int(option.seat).is_equal(LEARNER)
				for evidence: PlayingCard in option.relevant_cards:
					assert_bool(own.has(evidence)).is_true()
				assert_str(HeartsRuleText.card_description(option)).starts_with(
					HeartsRuleText.card_name(option.card)
				)
				checked += 1
		harness.act()
	assert_int(checked).is_equal(91)


func test_p10_observation_is_filtered_like_the_table() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(19))
	harness.act()
	harness.run()
	var observation: HandObservation = harness.session.observe()
	assert_int(observation.visibility).is_equal(Hearts.Visibility.CONCEALED)
	for seat_view: TableSeatView in observation.table.seats:
		assert_bool(seat_view.face_up).is_equal(seat_view.seat == LEARNER)
	assert_int(observation.state_digest.length()).is_equal(64)
	for card: PlayingCard in PlayingCard.deck():
		assert_bool(observation.state_digest.contains(String(card.id) + " ")).is_false()


func test_p10_two_hands_stay_concealed_across_the_boundary() -> void:
	var harness: HandHarness = _played(40, Hearts.Visibility.CONCEALED, 2)
	assert_int(harness.table.shown.size()).is_equal(2)
	for view: TableSnapshot in harness.table.shown:
		for seat_view: TableSeatView in view.seats:
			if seat_view.seat != LEARNER:
				assert_array(seat_view.cards).is_empty()
				assert_int(seat_view.card_count).is_equal(13)
	assert_int(harness.table.shown[1].hand_number).is_equal(2)
	assert_array(harness.table.shown[1].totals).is_equal(harness.results[0].hands[0].totals_after)
