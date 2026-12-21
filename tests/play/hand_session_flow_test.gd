# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## A complete hand through the two fake ports: the order of port calls, the
## pass, thirteen tricks, the score and the one result.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER


func test_start_shows_the_table_then_asks_for_a_pass() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	assert_bool(harness.setup.is_ok()).is_true()
	assert_array(harness.table.calls).contains_exactly(
		["show_table", "raise_highlights", "enable_pass_input"]
	)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	var request: PassRequest = harness.table.pass_request
	assert_int(request.seat).is_equal(LEARNER)
	assert_int(request.direction).is_equal(Hearts.PassDirection.LEFT)
	assert_int(request.target).is_equal(Hearts.Seat.JAMES)
	assert_int(request.count).is_equal(3)
	assert_int(request.cards.size()).is_equal(13)
	var prompt: LessonLine = harness.lines.current
	assert_str(String(prompt.key)).is_equal("prompt_pass")
	assert_int(prompt.speaker).is_equal(Hearts.Speaker.TABLE)
	assert_bool(prompt.awaits_advance).is_false()
	assert_object(prompt.pass_request).is_same(request)
	assert_str(prompt.rule_text).is_equal("Choose 3 cards to pass to the left, to James.")
	var observation: HandObservation = harness.session.observe()
	assert_str(String(observation.hand_id)).is_equal("hearts.match/hand1")
	assert_int(observation.hand_number).is_equal(1)
	assert_bool(observation.input_enabled).is_true()
	assert_str(String(observation.phase_key())).is_equal("pass_input")


func test_an_accepted_pass_is_exchanged_then_animated_then_play_begins() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var offered: Array[PlayingCard] = harness.table.pass_request.cards.slice(0, 3)
	harness.table.calls.clear()
	harness.table.choose_pass(HandTestSupport.ids(offered))
	assert_array(harness.table.calls).contains_exactly(
		["lock_input", "clear_highlights", "animate_pass"]
	)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_ANIMATING)
	var view: PassView = harness.table.pass_views[0]
	assert_int(view.count).is_equal(3)
	assert_array(view.given(LEARNER)).is_equal(offered)
	assert_int(view.received(LEARNER).size()).is_equal(3)
	var held: Array[PlayingCard] = view.after.seats[LEARNER].cards
	assert_int(held.size()).is_equal(13)
	for card: PlayingCard in view.received(LEARNER):
		assert_bool(held.has(card)).is_true()
	for card: PlayingCard in offered:
		assert_bool(held.has(card)).is_false()
	harness.table.finish_pass()
	assert_int(harness.table.animations.size()).is_greater(0)
	assert_str(String(harness.table.animations[0].card.id)).is_equal("2C")


func test_a_hand_is_thirteen_collected_tricks_one_score_and_one_result() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var result: MatchResult = harness.play_out()
	assert_int(harness.results.size()).is_equal(1)
	assert_int(harness.table.animations.size()).is_equal(52)
	assert_int(harness.table.collected.size()).is_equal(13)
	assert_int(harness.table.count("show_table")).is_equal(1)
	assert_int(harness.table.count("animate_pass")).is_equal(1)
	assert_int(harness.table.boards.size()).is_equal(1)
	assert_int(harness.lines.count(LessonLine.RESULT_TRICK_TAKEN)).is_equal(13)
	assert_int(harness.lines.count(LessonLine.RESULT_MATCH_OVER)).is_equal(1)
	assert_int(harness.lines.count(LessonLine.RESULT_HAND_SCORED)).is_equal(0)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.FINISHED)
	assert_object(harness.session.result()).is_same(result)
	assert_int(result.hands_played).is_equal(1)
	assert_array(result.seats).contains_exactly(Hearts.seats())
	var total: int = 0
	for seat: Hearts.Seat in result.seats:
		total += result.hands[0].score.raw[seat]
		assert_int(result.score_delta(seat)).is_equal(result.total(seat))
	assert_int(total).is_equal(26)
	assert_int(result.hands[0].actions.size()).is_equal(56)
	assert_bool(result.hands[0].deal.is_complete()).is_true()
	assert_int(result.boundary.next_hand_number).is_equal(2)
	assert_int(result.boundary.hands_played).is_equal(1)
	assert_array(result.boundary.totals).is_equal(result.totals)
	assert_str(String(result.boundary.ruleset_id)).is_equal("hearts.standard")
	assert_bool(DealRandom.is_state(result.boundary.random_state)).is_true()
	assert_array(result.boundary.consumed_cue_ids).is_equal(result.cue_ids)
	assert_array(Array(result.boundary.settings)).contains(["moon=add_to_others"])
	assert_object(harness.lines.current).is_null()
	assert_array(harness.table.highlights).is_empty()
	assert_bool(harness.table.input_enabled).is_false()


func test_each_trick_is_announced_collected_and_cleared_in_order() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	harness.act()
	harness.run()
	var guard: int = 0
	while harness.table.collected.is_empty() and guard < 20:
		guard += 1
		harness.act()
		harness.run_until(HandObservation.Phase.COLLECTING)
	var trick: TrickResult = harness.table.collected[0]
	var line: LessonLine = harness.lines.current
	assert_str(String(line.key)).is_equal("result_trick_taken")
	assert_bool(line.awaits_advance).is_false()
	assert_object(line.trick_result).is_same(trick)
	assert_str(line.rule_text).is_equal(HeartsRuleText.trick_summary(trick))
	assert_array(harness.table.highlights).contains([trick.winning_card])
	assert_int(harness.session.observe().tricks_settled).is_equal(1)
	assert_array(harness.session.observe().trick).is_empty()
	harness.table.calls.clear()
	harness.lines.calls.clear()
	harness.table.finish_collect()
	assert_str(harness.lines.calls[0]).is_equal("dismiss")
	assert_str(harness.table.calls[0]).is_equal("clear_highlights")
	assert_int(harness.table.count("clear_trick")).is_equal(0)


func test_exactly_one_queen_cue_per_hand_names_who_took_her() -> void:
	for seed_value: int in [1, 2, 3]:
		var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(seed_value))
		var result: MatchResult = harness.play_out()
		assert_int(result.cues_of(NarrativeCue.QUEEN_TAKEN).size()).is_equal(1)
		var cue: NarrativeCue = result.cues_of(NarrativeCue.QUEEN_TAKEN)[0]
		assert_str(String(cue.kind)).is_equal("queen_taken")
		assert_str(String(cue.id)).starts_with("hearts.match/hand1/trick")
		assert_str(String(cue.id)).ends_with("/queen_taken")
		var queen: PlayingCard = PlayingCard.from_id(&"QS")
		var taken_by: Array[Hearts.Seat] = []
		for trick: TrickResult in result.hands[0].tricks:
			if trick.penalty_cards.has(queen):
				taken_by.append(trick.winner)
		assert_array(taken_by).contains_exactly([cue.recipient])
		assert_bool(result.has_cue(NarrativeCue.QUEEN_TAKEN)).is_true()


func test_score_board_and_line_report_the_hand_before_the_result() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	harness.play_to_score()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.HAND_RESULT_LINE)
	assert_int(harness.results.size()).is_equal(0)
	var board: ScoreBoard = harness.table.boards[0]
	var line: LessonLine = harness.lines.current
	assert_bool(line.awaits_advance).is_true()
	assert_object(line.score_board).is_same(board)
	assert_bool(board.match_over).is_true()
	assert_int(board.hand_number).is_equal(1)
	assert_array(board.totals_before).contains_exactly([0, 0, 0, 0])
	assert_array(board.totals_after).is_equal(board.points)
	assert_str(line.rule_text).starts_with("Hand 1. William ")
	assert_str(line.rule_text).contains(HandText.match_result(board))
	harness.lines.advance()
	assert_int(harness.results.size()).is_equal(1)
	assert_array(harness.results[0].totals).is_equal(board.totals_after)
	assert_array(harness.results[0].winners).is_equal(board.leaders)


func test_a_learner_who_shoots_the_moon_is_scored_through_the_session() -> void:
	var deal: HeartsDeal = (
		HandTestSupport
		. deal(
			[
				"4S 5S 6S 7S 8S 9S TS JS 2H 3H 4H 5H 6H",
				"2C 3C 4C 5C 6C 7C 8C 9C TC JC QC KC 2D",
				"AC AD AS KS QS AH KH QH JH TH 9H 8H 7H",
				"3D 4D 5D 6D 7D 8D 9D TD JD QD KD 2S 3S",
			],
			4
		)
	)
	var harness: HandHarness = HandHarness.started(
		HandSetup.from_deal(HandTestSupport.standard_ruleset(), deal, Hearts.Visibility.OPEN)
	)
	assert_int(harness.table.count("enable_pass_input")).is_equal(0)
	var guard: int = 0
	while harness.phase() != HandObservation.Phase.HAND_RESULT_LINE and guard < 100:
		guard += 1
		harness.run_until(HandObservation.Phase.HAND_RESULT_LINE)
		if harness.phase() == HandObservation.Phase.LEARNER_INPUT:
			var legal: Array[PlayingCard] = harness.session.observe().legal_cards
			harness.table.choose(String(HandTestSupport.highest(legal).id))
	var board: ScoreBoard = harness.table.boards[0]
	assert_bool(board.has_shooter).is_true()
	assert_int(board.shooter).is_equal(LEARNER)
	assert_array(board.taken).contains_exactly([0, 0, 26, 0])
	assert_array(board.points).contains_exactly([26, 26, 0, 26])
	assert_str(harness.lines.current.rule_text).is_equal(
		(
			"Hand 4. William 0, Emily 0, You 26, James 0."
			+ " You took every heart and the queen of spades."
			+ " The hand scores William 26, Emily 26, You 0, James 26."
			+ " You win with 0. Lowest score wins."
		)
	)
	harness.lines.advance()
	assert_array(harness.results[0].winners).contains_exactly([LEARNER])
	assert_bool(harness.results[0].is_tie).is_false()
	var result: MatchResult = harness.results[0]
	assert_int(result.cues_of(NarrativeCue.QUEEN_TAKEN)[0].recipient).is_equal(LEARNER)
	var moon: Array[NarrativeCue] = result.cues_of(NarrativeCue.MOON_SHOT)
	assert_int(moon.size()).is_equal(1)
	assert_int(moon[0].subject).is_equal(LEARNER)
	assert_str(String(moon[0].id)).is_equal("hearts.match/hand4/settle/moon_shot/learner")


func test_prompt_keys_follow_the_evaluation() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var wanted: Array[String] = ["prompt_lead", "prompt_follow_suit", "prompt_void"]
	var seen: Dictionary[String, bool] = {}
	for seed_value: int in range(6):
		harness = HandHarness.started(HandTestSupport.seeded(seed_value))
		var guard: int = 0
		while harness.phase() != HandObservation.Phase.FINISHED and guard < 200:
			guard += 1
			harness.run()
			if harness.phase() == HandObservation.Phase.LEARNER_INPUT:
				var key: String = String(harness.lines.current.key)
				var reasons: Array[int] = []
				for option: RuleResult in harness.table.options:
					reasons.append(option.reason)
				seen[key] = true
				if key == "prompt_follow_suit":
					assert_bool(reasons.has(Hearts.RuleReason.FOLLOWS_SUIT)).is_true()
					assert_bool(harness.lines.current.has_led_suit).is_true()
				elif key == "prompt_opening_lead":
					assert_bool(reasons.has(Hearts.RuleReason.LEADS_TWO_OF_CLUBS)).is_true()
				elif key == "prompt_lead":
					assert_bool(harness.lines.current.has_led_suit).is_false()
				assert_array(harness.lines.current.cards).is_equal(
					harness.session.observe().legal_cards
				)
			harness.act()
	for key: String in wanted:
		assert_bool(seen.has(key)).override_failure_message("never saw %s" % key).is_true()
