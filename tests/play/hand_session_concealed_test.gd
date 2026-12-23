# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## P10, headless part, and the groundwork for T02 and N02.
##
## The rule under test: in a concealed match, everything the audience is
## given is a function of what the learner may know. That is their own
## cards, the cards they received once the pass is shown, and the cards
## played so far. The tests read the whole of every payload through
## [AudienceLog], identifiers and nested objects included, and compare
## runs that differ only in what the learner cannot know.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER
const SEEDS: Array[int] = [3, 7, 19, 40]
const OPPONENTS: Array[Hearts.Seat] = [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]

## The N02 tests run their checks twice: as v0.2 played, and with a
## profile per character and every kind of commentary switched on.
var _talking: bool = false


func _with(setup: HandSetup) -> HandSetup:
	if _talking:
		setup.profiles = ProfileAssignment.teaching()
		setup.commentary = Commentary.Level.FULL
	return setup


func _played(seed_value: int, visibility: Hearts.Visibility, hands: int = 1) -> HandHarness:
	var length: MatchLength = MatchLength.fixed_hands(hands)
	var harness: HandHarness = HandHarness.started(
		_with(HandTestSupport.seeded(seed_value, length, visibility))
	)
	harness.play_out()
	return harness


func _played_deal(deal: HeartsDeal, visibility: Hearts.Visibility) -> HandHarness:
	var harness: HandHarness = HandHarness.started(
		_with(HandSetup.from_deal(HandTestSupport.standard_ruleset(), deal, visibility))
	)
	harness.play_out()
	return harness


func after_test() -> void:
	_talking = false


## The cards the learner was passed in one hand, read from its actions.
func _received(record: HandRecord) -> Array[PlayingCard]:
	var received: Array[PlayingCard] = []
	var cycle: Array[int] = [1, 3, 2, 0]
	var offset: int = cycle[(record.hand_number - 1) % 4]
	for action: HandAction in record.actions:
		if action.kind == HandAction.Kind.PASS and offset != 0:
			if (action.seat + offset) % 4 == LEARNER:
				received.append_array(action.cards)
	return received


func _plays(record: HandRecord) -> Array[PlayingCard]:
	var played: Array[PlayingCard] = []
	for action: HandAction in record.actions:
		if action.kind == HandAction.Kind.PLAY:
			played.append_array(action.cards)
	return played


## Every card in every entry that the learner could not know when the
## entry was sent. Knowledge is built per entry: the dealt hand, the
## received cards from the entry that shows the pass, and the plays so far.
func _unknown_cards(harness: HandHarness) -> Array[String]:
	var sent: AudienceLog = harness.audience
	var unknown: Array[String] = []
	var hand_index: int = -1
	for index: int in range(sent.entries.size()):
		if sent.sources[index] == "table.show_table":
			hand_index += 1
		var record: HandRecord = harness.results[0].hands[hand_index]
		var known: Array[PlayingCard] = record.deal.hand(LEARNER)
		if sent.pass_seen[index]:
			known.append_array(_received(record))
		known.append_array(_plays(record).slice(0, sent.plays_seen[index]))
		for card: PlayingCard in sent.cards[index].cards():
			if not known.has(card):
				unknown.append("%s in entry %d %s" % [card, index, sent.sources[index]])
	return unknown


## The entry that first shows the action at which two records part ways:
## the pass animation for a pass, or that play's own animation.
func _reveal_index(sent: AudienceLog, first: HandRecord, second: HandRecord) -> int:
	var actions: Array[HandAction] = first.actions
	var others: Array[HandAction] = second.actions
	var passes: int = 0
	for index: int in range(actions.size()):
		if actions[index].kind == HandAction.Kind.PASS:
			passes += 1
			if str(actions[index]) != str(others[index]):
				return sent.index_of("table.animate_pass")
		elif str(actions[index]) != str(others[index]):
			return sent.index_of("table.animate_play", index - passes + 1)
	return sent.entries.size()


func _holder(deal: HeartsDeal, card: PlayingCard) -> Hearts.Seat:
	for seat: Hearts.Seat in Hearts.seats():
		if deal.hand(seat).has(card):
			return seat
	return LEARNER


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
	for seat: Hearts.Seat in OPPONENTS:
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


func test_p10_no_payload_holds_a_card_the_learner_could_not_know_yet() -> void:
	_check_p10_no_payload_holds_a_card_the_learner_could_not_know_yet()


func test_n02_no_payload_holds_a_card_the_learner_could_not_know_yet_with_full_commentary() -> void:
	_talking = true
	_check_p10_no_payload_holds_a_card_the_learner_could_not_know_yet()
	_check_moon_visibility(HandTestSupport.moon_deal(), "reason_keep_control")
	# Give William a sixth ace or king to make the moon pass worth trying.
	var hands: Array[String] = HandTestSupport.MOON_HANDS.duplicate()
	hands[0] = hands[0].replace("7H", "KD")
	hands[3] = hands[3].replace("KD", "7H")
	_check_moon_visibility(HandTestSupport.deal(hands), "reason_try_moon")


func _check_moon_visibility(deal: HeartsDeal, expected: String) -> void:
	var setup: HandSetup = _with(
		HandSetup.from_deal(HandTestSupport.standard_ruleset(), deal, Hearts.Visibility.CONCEALED)
	)
	setup.profiles = ProfileAssignment.uniform(StrategyProfile.Kind.STRATEGIST)
	var harness: HandHarness = HandHarness.started(setup)
	harness.play_out()
	if deal.hand_number == 4:
		var score: HandScore = harness.results[0].hands[0].score
		assert_bool(score.has_shooter).is_true()
		assert_int(score.shooter).is_equal(Hearts.Seat.WILLIAM)
	assert_array(_unknown_cards(harness)).is_empty()
	for key: String in ["reason_keep_control", "reason_try_moon", "reason_abandon_moon"]:
		assert_array(harness.audience.entries_containing(key)).is_empty()
	setup.visibility = Hearts.Visibility.OPEN
	var open: HandHarness = HandHarness.started(setup)
	open.play_out()
	assert_array(open.audience.entries_containing(expected)).is_not_empty()
	assert_str(open.played_ids()).is_equal(harness.played_ids())


func _check_p10_no_payload_holds_a_card_the_learner_could_not_know_yet() -> void:
	for seed_value: int in SEEDS:
		var harness: HandHarness = _played(seed_value, Hearts.Visibility.CONCEALED)
		assert_int(harness.audience.entries.size()).is_greater(150)
		assert_array(_unknown_cards(harness)).is_empty()
	var two_hands: HandHarness = _played(40, Hearts.Visibility.CONCEALED, 2)
	assert_int(two_hands.table.shown.size()).is_equal(2)
	assert_array(_unknown_cards(two_hands)).is_empty()


func test_p10_refusals_and_foreign_offers_add_nothing_the_learner_could_not_know() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(19))
	var own: Array[PlayingCard] = harness.table.pass_request.cards
	var foreign: Array[PlayingCard] = []
	for card: PlayingCard in PlayingCard.deck():
		if not own.has(card):
			foreign.append(card)
	harness.table.choose_pass("%s %s %s" % [own[0], own[1], foreign[0]])
	harness.table.choose_pass(HandTestSupport.ids(foreign.slice(0, 3)))
	harness.table.choose_pass("%s ZZ %s" % [own[0], foreign[5]])
	assert_int(harness.lines.count(LessonLine.REFUSAL_PASS)).is_equal(3)
	var guard: int = 0
	while harness.phase() != HandObservation.Phase.FINISHED and guard < 200:
		guard += 1
		harness.run()
		if harness.phase() == HandObservation.Phase.LEARNER_INPUT:
			for option: RuleResult in harness.table.options:
				if not option.allowed:
					harness.table.choose(String(option.card.id))
			harness.table.choose(String(foreign[guard % foreign.size()].id))
		harness.act()
	assert_int(harness.session.observe().refusal_count).is_greater(10)
	assert_array(_unknown_cards(harness)).is_empty()


func test_n02_a_praised_standout_sends_the_audience_no_unplayed_card() -> void:
	# Concealed, full commentary, and the learner earns praise. A presenter
	# may show every argument of a line, so the praise line carries the
	# judgment without the cards it was compared with: those are still in
	# the learner's hand. Every card in the line has been played face up.
	# J4 of the judge review.
	var praised: int = 0
	for seed_value: int in [6, 16, 19]:
		var harness: HandHarness = StandoutScript.played(
			seed_value, Hearts.Visibility.CONCEALED, Commentary.Level.FULL
		)
		praised += StandoutScript.praise_lines(harness).size()
		assert_array(_unknown_cards(harness)).is_empty()
		var sent: AudienceLog = harness.audience
		var played: Array[PlayingCard] = _plays(harness.results[0].hands[0])
		var found: int = 0
		for index: int in range(sent.entries.size()):
			if not sent.entries[index].contains("praise_standout_1"):
				continue
			found += 1
			assert_str(sent.sources[index]).is_equal("lines.present_line")
			assert_int(sent.cards[index].size()).is_greater(1)
			var shown: Array[PlayingCard] = played.slice(0, sent.plays_seen[index])
			for card: PlayingCard in sent.cards[index].cards():
				(
					assert_bool(shown.has(card))
					. override_failure_message("seed %d: the line carries %s" % [seed_value, card])
					. is_true()
				)
		assert_int(found).is_equal(1)
		var line: LessonLine = StandoutScript.praise_lines(harness)[0]
		assert_object(line.standout.alternative).is_null()
		assert_array(line.standout.alternatives).is_empty()
		assert_int(line.standout.compared_count).is_greater(0)
		assert_int(line.standout.points).is_greater_equal(3)
		for cue: NarrativeCue in line.cues:
			if cue.has_skill_credit:
				assert_array(cue.verdict.alternatives).is_empty()
		# The host's own cue keeps the whole evidence.
		var kept: NarrativeCue = harness.results[0].cues_of(NarrativeCue.STANDOUT_PLAY)[0]
		assert_array(kept.verdict.alternatives).is_not_empty()
		assert_int(kept.verdict.compared_count).is_equal(kept.verdict.alternatives.size())
	assert_int(praised).is_equal(3)


func test_the_detector_fires_on_an_open_run() -> void:
	var harness: HandHarness = _played(3, Hearts.Visibility.OPEN)
	assert_int(_unknown_cards(harness).size()).is_greater(100)


func test_the_detector_counts_received_cards_as_unknown_before_the_pass_is_shown() -> void:
	var harness: HandHarness = _played(3, Hearts.Visibility.CONCEALED)
	var sent: AudienceLog = harness.audience
	var received: PlayingCard = _received(harness.results[0].hands[0])[0]
	var early: int = sent.index_of("table.enable_pass_input")
	sent.cards[early] = CardList.new([received])
	assert_array(_unknown_cards(harness)).contains_exactly(
		["%s in entry %d table.enable_pass_input" % [received, early]]
	)


func test_p10_h1_no_private_replay_identity_reaches_the_audience() -> void:
	_check_p10_h1_no_private_replay_identity_reaches_the_audience()


func test_n02_h1_no_private_replay_identity_reaches_the_audience_with_full_commentary() -> void:
	_talking = true
	_check_p10_h1_no_private_replay_identity_reaches_the_audience()


func _check_p10_h1_no_private_replay_identity_reaches_the_audience() -> void:
	for seed_value: int in [987654321, 123456789, 55555555]:
		var seeded: HandHarness = _played(seed_value, Hearts.Visibility.CONCEALED, 2)
		var result: MatchResult = seeded.results[0]
		var private_texts: Array[String] = ["seed", str(seed_value)]
		for record: HandRecord in result.hands:
			private_texts.append(String(record.deal.deal_id))
			private_texts.append(str(record.deal.random_before))
			private_texts.append(str(record.deal.random_after))
		for text: String in private_texts:
			(
				assert_array(seeded.audience.entries_containing(text))
				. override_failure_message(
					(
						"seed %d: the audience was sent %s: %s"
						% [seed_value, text, seeded.audience.entries_containing(text).slice(0, 2)]
					)
				)
				. is_empty()
			)
		assert_bool(result.hands[0].deal.is_seeded).is_true()
		assert_str(String(result.hands[0].deal.deal_id)).contains(str(seed_value))


func test_p10_h1_the_same_cards_under_another_private_identity_look_the_same() -> void:
	for seed_value: int in SEEDS:
		var seeded: HandHarness = _played(seed_value, Hearts.Visibility.CONCEALED)
		var dealt: HeartsDeal = seeded.results[0].hands[0].deal
		var twin: HandHarness = _played_deal(
			DealTestSupport.renamed_deal(dealt, &"another.private.name"),
			Hearts.Visibility.CONCEALED
		)
		assert_int(seeded.audience.entries.size()).is_greater(150)
		var differs_at: int = seeded.audience.first_difference(twin.audience)
		(
			assert_int(differs_at)
			. override_failure_message(
				(
					"entry %d differs:\n%s\n%s"
					% [
						differs_at,
						seeded.audience.entries[maxi(differs_at, 0)].left(300),
						twin.audience.entries[maxi(differs_at, 0)].left(300),
					]
				)
			)
			. is_equal(-1)
		)
		assert_array(twin.results[0].cue_ids).is_equal(seeded.results[0].cue_ids)


func test_cue_ids_are_unique_within_a_match_and_name_no_seed() -> void:
	var harness: HandHarness = _played(42, Hearts.Visibility.CONCEALED, 3)
	var result: MatchResult = harness.results[0]
	var ids: Array[StringName] = result.cue_ids
	var distinct: Dictionary[StringName, bool] = {}
	for id: StringName in ids:
		distinct[id] = true
		assert_str(String(id)).not_contains("42")
		assert_str(String(id)).starts_with("hearts.match/hand")
	assert_int(distinct.size()).is_equal(ids.size())
	var queens: Array[NarrativeCue] = result.cues_of(NarrativeCue.QUEEN_TAKEN)
	assert_int(queens.size()).is_equal(3)
	for cue: NarrativeCue in queens:
		assert_str(String(cue.id)).ends_with("/queen_taken")
	assert_str(String(queens[1].id)).starts_with("hearts.match/hand2/trick")


func test_p10_h2_who_holds_the_two_of_clubs_is_unknown_until_the_pass_is_shown() -> void:
	var two: PlayingCard = PlayingCard.from_id(&"2C")
	var compared: int = 0
	for seed_value: int in range(12):
		var deal: HeartsDeal = DealTestSupport.seed_deal(seed_value)
		var holder: Hearts.Seat = _holder(deal, two)
		if holder == LEARNER:
			continue
		for other: Hearts.Seat in OPPONENTS:
			if other == holder:
				continue
			var moved: HeartsDeal = DealTestSupport.swapped_deal(
				deal, holder, two, other, deal.hand(other)[12]
			)
			var first: HandHarness = HandHarness.started(
				HandSetup.from_deal(
					HandTestSupport.standard_ruleset(), deal, Hearts.Visibility.CONCEALED
				)
			)
			var second: HandHarness = HandHarness.started(
				HandSetup.from_deal(
					HandTestSupport.standard_ruleset(), moved, Hearts.Visibility.CONCEALED
				)
			)
			first.audience.note("observe", [first.session.observe()])
			second.audience.note("observe", [second.session.observe()])
			assert_int(first.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
			assert_int(first.audience.entries.size()).is_greater(3)
			assert_array(second.audience.entries).is_equal(first.audience.entries)
			assert_bool(first.table.shown[0].has_leader).is_false()
			compared += 1
	assert_int(compared).is_greater(15)


func test_p10_h2_the_leader_is_published_with_the_pass_and_at_once_on_a_hold_hand() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	assert_bool(harness.session.observe().table.has_leader).is_false()
	harness.act()
	var dealt_view: TableSnapshot = harness.table.pass_views[0].after
	assert_bool(dealt_view.has_leader).is_true()
	assert_bool(harness.session.observe().table.has_leader).is_true()
	harness.table.finish_pass()
	assert_int(harness.table.animations[0].seat).is_equal(dealt_view.leader)
	assert_str(String(harness.table.animations[0].card.id)).is_equal("2C")
	var hold: HandHarness = HandHarness.started(
		HandSetup.from_deal(
			HandTestSupport.standard_ruleset(),
			HandTestSupport.moon_deal(),
			Hearts.Visibility.CONCEALED
		)
	)
	assert_bool(hold.table.shown[0].has_leader).is_true()
	assert_int(hold.table.shown[0].leader).is_equal(Hearts.Seat.EMILY)


func test_p10_runs_that_differ_only_in_hidden_cards_look_alike_until_play_shows_it() -> void:
	_check_hidden_twins_look_alike()


func test_n02_hidden_twins_look_alike_until_play_shows_it_with_full_commentary() -> void:
	_talking = true
	_check_hidden_twins_look_alike()


func _check_hidden_twins_look_alike() -> void:
	var two: PlayingCard = PlayingCard.from_id(&"2C")
	var remarks: int = 0
	var compared_entries: int = 0
	var pairs: int = 0
	var late: int = 0
	var reason_pairs: Array[int] = [88, 536, 966]
	var seeds: Array[int] = []
	seeds.assign(range(36))
	if _talking:
		# Hold hands where a bot gives different reasons for the same
		# public play just before a remark. See the pending-decision probe.
		seeds.append_array(reason_pairs)
	for seed_value: int in seeds:
		var hand_number: int = 4 if reason_pairs.has(seed_value) or seed_value % 3 == 0 else 1
		var deal: HeartsDeal = DealTestSupport.seed_deal(seed_value, hand_number)
		var random: DealRandom = DealRandom.from_seed(seed_value + 500)
		var first_seat: Hearts.Seat = OPPONENTS[random.next_below(3)]
		var second_seat: Hearts.Seat = OPPONENTS[(OPPONENTS.find(first_seat) + 1) % 3]
		var first_card: PlayingCard = deal.hand(first_seat)[random.next_below(13)]
		var second_card: PlayingCard = deal.hand(second_seat)[random.next_below(13)]
		if first_card == two or second_card == two:
			continue
		var other: HeartsDeal = DealTestSupport.swapped_deal(
			deal, first_seat, first_card, second_seat, second_card
		)
		assert_array(other.hand(LEARNER)).is_equal(deal.hand(LEARNER))
		assert_array(other.hand(first_seat)).is_not_equal(deal.hand(first_seat))
		assert_bool(other.is_complete()).is_true()
		var first: HandHarness = _played_deal(deal, Hearts.Visibility.CONCEALED)
		var second: HandHarness = _played_deal(other, Hearts.Visibility.CONCEALED)
		var reveal: int = _reveal_index(
			first.audience, first.results[0].hands[0], second.results[0].hands[0]
		)
		assert_int(reveal).is_greater(0)
		assert_int(reveal).is_less(first.audience.entries.size())
		var differs_at: int = first.audience.first_difference(second.audience)
		(
			assert_bool(differs_at == -1 or differs_at >= reveal)
			. override_failure_message(
				(
					"seed %d: entry %d differs before entry %d shows a difference:\n%s\n%s"
					% [
						seed_value,
						differs_at,
						reveal,
						first.audience.entries[maxi(differs_at, 0)].left(400),
						second.audience.entries[maxi(differs_at, 0)].left(400),
					]
				)
			)
			. is_true()
		)
		pairs += 1
		compared_entries += reveal
		var remarks_before: int = remarks
		for index: int in range(reveal):
			if first.audience.entries[index].contains("remark_"):
				remarks += 1
		if reason_pairs.has(seed_value):
			assert_int(remarks).is_greater(remarks_before)
		if reveal > 40:
			late += 1
	if _talking:
		assert_int(remarks).is_greater(15)
	assert_int(pairs).is_greater(18)
	assert_int(late).is_greater(5)
	# The three profiles part ways sooner than four casual seats do.
	assert_int(compared_entries).is_greater(600 if _talking else 800)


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


func test_p10_rule_text_names_no_card_the_learner_could_not_know() -> void:
	var harness: HandHarness = _played(19, Hearts.Visibility.CONCEALED)
	var record: HandRecord = harness.results[0].hands[0]
	var named: int = 0
	for index: int in range(harness.lines.lines.size()):
		var line: LessonLine = harness.lines.lines[index]
		var known: Array[PlayingCard] = record.deal.hand(LEARNER)
		known.append_array(_received(record))
		known.append_array(_plays(record).slice(0, harness.lines.plays_before[index]))
		var text: String = line.rule_text.to_lower()
		for card: PlayingCard in PlayingCard.deck():
			if text.contains(HeartsRuleText.card_phrase(card)):
				named += 1
				assert_bool(known.has(card)).is_true()
		assert_object(line.decision).is_null()
		assert_int(line.speaker).is_equal(Hearts.Speaker.TABLE)
	assert_int(named).is_greater(13)
