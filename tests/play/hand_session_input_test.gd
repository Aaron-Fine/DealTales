# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Learner input through the session: refused passes and plays change
## nothing, the input stays open, and duplicate or stale reports are
## ignored.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER


## A started hand at the learner's first turn to play.
func _at_first_play(seed_value: int) -> HandHarness:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(seed_value))
	harness.act()
	harness.run()
	return harness


func test_refused_passes_change_nothing_and_keep_the_input_open() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var own: Array[PlayingCard] = harness.table.pass_request.cards
	var untouched: String = harness.digest()
	var step_id: int = harness.session.observe().step_id
	var offers: Dictionary[String, String] = {
		"": "Choose exactly 3 cards to pass.",
		HandTestSupport.ids(own.slice(0, 2)): "Choose exactly 3 cards to pass.",
		HandTestSupport.ids(own.slice(0, 4)): "Choose exactly 3 cards to pass.",
		"%s %s %s" % [own[0], own[1], own[0]]: "Choose 3 different cards to pass.",
		"%s %s ZZ" % [own[0], own[1]]: "Choose 3 cards from your own hand.",
	}
	var refused: int = 0
	for offer: String in offers:
		harness.table.choose_pass(offer)
		refused += 1
		var line: LessonLine = harness.lines.current
		assert_str(String(line.key)).is_equal("refusal_pass")
		assert_bool(line.awaits_advance).is_false()
		assert_str(line.rule_text).is_equal(offers[offer])
		assert_bool(line.pass_result.allowed).is_false()
		assert_str(harness.digest()).is_equal(untouched)
		assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
		assert_int(harness.session.observe().step_id).is_equal(step_id)
		assert_int(harness.session.observe().refusal_count).is_equal(refused)
	assert_int(harness.table.count("animate_pass")).is_equal(0)
	assert_int(harness.table.count("lock_input")).is_equal(0)
	harness.act()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_ANIMATING)
	assert_str(harness.digest()).is_not_equal(untouched)


func test_a_bots_card_offered_in_a_pass_is_refused_without_naming_it() -> void:
	var harness: HandHarness = HandHarness.started(
		HandTestSupport.seeded(7, MatchLength.one_hand(), Hearts.Visibility.OPEN)
	)
	var own: Array[PlayingCard] = harness.table.pass_request.cards
	var foreign: PlayingCard = harness.table.shown[0].seats[Hearts.Seat.WILLIAM].cards[0]
	var untouched: String = harness.digest()
	harness.table.choose_pass("%s %s %s" % [own[0], own[1], foreign])
	var shown: PassResult = harness.lines.current.pass_result
	assert_int(shown.reason).is_equal(Hearts.RuleReason.NOT_IN_HAND)
	assert_int(shown.required_count).is_equal(3)
	assert_array(shown.cards).contains_exactly([own[0], own[1]])
	assert_str(harness.digest()).is_equal(untouched)
	var payload: String = AudienceLog.new().describe(harness.lines.current, 0)
	assert_str(payload).not_contains(String(foreign.id))
	assert_str(payload).contains(String(own[0].id))
	harness.table.choose_pass("%s ZZ %s" % [own[0], own[0]])
	assert_array(harness.lines.current.pass_result.cards).contains_exactly([own[0]])


func test_every_illegal_card_is_refused_with_its_reason_and_changes_nothing() -> void:
	var refused_keys: Dictionary[String, bool] = {}
	for seed_value: int in range(8):
		var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(seed_value))
		var guard: int = 0
		while harness.phase() != HandObservation.Phase.FINISHED and guard < 200:
			guard += 1
			harness.run()
			if harness.phase() == HandObservation.Phase.LEARNER_INPUT:
				var untouched: String = harness.digest()
				var plays: int = harness.table.animations.size()
				var step_id: int = harness.session.observe().step_id
				for option: RuleResult in harness.table.options:
					if option.allowed:
						continue
					harness.table.choose(String(option.card.id))
					var line: LessonLine = harness.lines.current
					refused_keys[String(line.key)] = true
					assert_str(String(line.key)).is_equal(
						String(LessonLine.refusal_key(option.reason))
					)
					assert_object(line.card).is_same(option.card)
					assert_str(line.rule_text).is_equal(HeartsRuleText.restriction_text(option))
					assert_array(line.cards).is_equal(option.relevant_cards)
					assert_array(harness.table.highlights).is_equal(option.relevant_cards)
					assert_bool(line.awaits_advance).is_false()
				assert_str(harness.digest()).is_equal(untouched)
				assert_int(harness.table.animations.size()).is_equal(plays)
				assert_int(harness.session.observe().step_id).is_equal(step_id)
				assert_int(harness.phase()).is_equal(HandObservation.Phase.LEARNER_INPUT)
				assert_bool(harness.table.input_enabled).is_true()
			harness.act()
		assert_int(harness.results.size()).is_equal(1)
	assert_bool(refused_keys.has("refusal_must_follow")).is_true()
	assert_bool(refused_keys.has("refusal_hearts_not_broken")).is_true()


func test_opening_lead_refusal_reaches_the_learner_who_holds_the_two() -> void:
	var deal: HeartsDeal = (
		HandTestSupport
		. deal(
			[
				"4S 5S 6S 7S 8S 9S TS JS 2H 3H 4H 5H 6H",
				"3C 4C 5C 6C 7C 8C 9C TC JC QC KC 2D AC",
				"2C AD AS KS QS AH KH QH JH TH 9H 8H 7H",
				"3D 4D 5D 6D 7D 8D 9D TD JD QD KD 2S 3S",
			],
			4
		)
	)
	var harness: HandHarness = HandHarness.started(
		HandSetup.from_deal(HandTestSupport.standard_ruleset(), deal, Hearts.Visibility.CONCEALED)
	)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.LEARNER_INPUT)
	assert_str(String(harness.lines.current.key)).is_equal("prompt_opening_lead")
	assert_array(harness.table.legal_ids()).contains_exactly(["2C"])
	var untouched: String = harness.digest()
	harness.table.choose("AD")
	assert_str(String(harness.lines.current.key)).is_equal("refusal_opening_lead")
	assert_str(harness.lines.current.rule_text).is_equal(
		"The two of clubs starts the hand. Play it."
	)
	assert_str(HandTestSupport.ids(harness.table.highlights)).is_equal("2C")
	assert_str(harness.digest()).is_equal(untouched)
	harness.table.choose("2C")
	assert_str(harness.played_ids()).is_equal("learner:2C")


func test_first_trick_refusal_reaches_a_void_learner() -> void:
	var deal: HeartsDeal = (
		HandTestSupport
		. deal(
			[
				"2C 5S 6S 7S 8S 9S TS JS 2H 3H 4H 5H 6H",
				"3C 4C 5C 6C 7C 8C 9C TC JC QC KC 2D AC",
				"4S AD AS KS QS AH KH QH JH TH 9H 8H 7H",
				"3D 4D 5D 6D 7D 8D 9D TD JD QD KD 2S 3S",
			],
			4
		)
	)
	var harness: HandHarness = HandHarness.started(
		HandSetup.from_deal(HandTestSupport.standard_ruleset(), deal, Hearts.Visibility.CONCEALED)
	)
	harness.run()
	assert_str(String(harness.lines.current.key)).is_equal("prompt_void")
	assert_array(harness.table.legal_ids()).contains_exactly(["AD", "4S", "KS", "AS"])
	var untouched: String = harness.digest()
	for refused: String in ["QS", "AH"]:
		harness.table.choose(refused)
		assert_str(String(harness.lines.current.key)).is_equal("refusal_first_trick")
		assert_str(harness.digest()).is_equal(untouched)
	harness.table.choose("AS")
	assert_int(harness.table.animations.size()).is_equal(3)


func test_cards_the_learner_does_not_hold_are_dropped_in_silence() -> void:
	var harness: HandHarness = _at_first_play(7)
	var untouched: String = harness.digest()
	var line: LessonLine = harness.lines.current
	var plays: int = harness.table.animations.size()
	for card_id: String in ["ZZ", "", "2c"]:
		harness.table.choose(card_id)
	for card: PlayingCard in PlayingCard.deck():
		if not harness.session.observe().table.seats[LEARNER].cards.has(card):
			harness.table.choose(String(card.id))
	assert_str(harness.digest()).is_equal(untouched)
	assert_object(harness.lines.current).is_same(line)
	assert_int(harness.table.animations.size()).is_equal(plays)
	assert_int(harness.session.observe().refusal_count).is_equal(0)


func test_rapid_duplicate_reports_commit_exactly_once() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var offer: String = HandTestSupport.ids(harness.table.pass_request.cards.slice(0, 3))
	for _repeat: int in range(3):
		harness.table.choose_pass(offer)
	assert_int(harness.table.count("animate_pass")).is_equal(1)
	for _repeat: int in range(3):
		harness.table.finish_pass()
	harness.run()
	var card_id: String = harness.table.legal_ids()[0]
	var plays: int = harness.table.animations.size()
	for _repeat: int in range(3):
		harness.table.choose(card_id)
	assert_int(harness.table.animations.size()).is_equal(plays + 1)
	for _repeat: int in range(3):
		harness.table.finish_animation()
	harness.run_until(HandObservation.Phase.COLLECTING)
	var collected: int = harness.table.collected.size()
	var settled: String = harness.digest()
	for _repeat: int in range(3):
		harness.table.finish_collect()
	assert_int(harness.table.collected.size()).is_equal(collected)
	assert_int(harness.session.observe().tricks_settled).is_equal(collected)
	if harness.phase() == HandObservation.Phase.LEARNER_INPUT:
		assert_str(harness.digest()).is_equal(settled)
	harness.play_to_score()
	for _repeat: int in range(3):
		harness.lines.advance()
	assert_int(harness.results.size()).is_equal(1)
	assert_int(harness.table.animations.size()).is_equal(52)
	assert_int(harness.table.collected.size()).is_equal(13)


func test_reports_for_the_wrong_step_or_phase_are_ignored() -> void:
	var harness: HandHarness = _at_first_play(7)
	var untouched: String = harness.digest()
	var step_id: int = harness.session.observe().step_id
	var legal: StringName = StringName(harness.table.legal_ids()[0])
	harness.table.report_card_chosen(step_id - 1, legal)
	harness.table.report_card_chosen(step_id + 1, legal)
	harness.table.report_play_animated(step_id)
	harness.table.report_pass_animated(step_id)
	harness.table.report_trick_collected(step_id)
	harness.lines.report_advanced(step_id)
	var ids: Array[StringName] = [legal]
	harness.table.report_pass_chosen(step_id, ids)
	harness.table.finish_pass()
	assert_str(harness.digest()).is_equal(untouched)
	assert_int(harness.session.observe().step_id).is_equal(step_id)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.LEARNER_INPUT)


func test_reading_the_observation_changes_nothing() -> void:
	var harness: HandHarness = _at_first_play(7)
	var calls: int = harness.table.calls.size()
	var first: HandObservation = harness.session.observe()
	first.legal_cards.clear()
	first.options.clear()
	first.highlights.clear()
	first.totals.clear()
	var digest: String = harness.digest()
	var second: HandObservation = harness.session.observe()
	assert_str(harness.digest()).is_equal(digest)
	assert_int(digest.length()).is_equal(64)
	assert_int(second.step_id).is_equal(first.step_id)
	assert_int(second.legal_cards.size()).is_greater(0)
	assert_int(second.totals.size()).is_equal(4)
	assert_int(harness.table.calls.size()).is_equal(calls)
