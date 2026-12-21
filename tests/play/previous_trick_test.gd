# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Looking back at the previous trick: its plays, winner, cost and
## reasons, without moving the session or showing a hidden hand. S02.

const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const CONCEALED: Hearts.Visibility = Hearts.Visibility.CONCEALED
const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER


## Plays until the learner must play a card with [param settled] tricks
## behind them.
func _at_turn(setup: HandSetup, settled: int) -> HandHarness:
	var harness: HandHarness = HandHarness.started(setup)
	var guard: int = 0
	while guard < 2000:
		guard += 1
		var seen: HandObservation = harness.session.observe()
		var waiting: bool = seen.phase == HandObservation.Phase.LEARNER_INPUT
		if waiting and seen.tricks_settled >= settled:
			break
		if not harness.step():
			harness.act()
	return harness


func _picture(harness: HandHarness) -> String:
	var seen: HandObservation = harness.session.observe()
	return (
		"%d %d %s %s %s %s %s %s %s %d %d %d"
		% [
			seen.phase,
			seen.step_id,
			seen.totals,
			seen.points_taken,
			HandTestSupport.ids(seen.legal_cards),
			HandTestSupport.ids(seen.highlights),
			seen.input_enabled,
			seen.line_key,
			seen.cue_ids,
			harness.table.calls.size(),
			harness.lines.calls.size(),
			harness.audience.entries.size(),
		]
	)


func test_s02_the_previous_trick_shows_its_plays_winner_and_cost() -> void:
	var harness: HandHarness = _at_turn(HandTestSupport.seeded(4, MatchLength.one_hand(), OPEN), 3)
	var settled: int = harness.session.observe().tricks_settled
	var view: TrickView = harness.session.previous_trick()
	assert_int(view.number).is_equal(settled)
	assert_str(String(view.hand_id)).is_equal("hearts.match/hand1")
	# The four cards in the order the table animated them.
	var last_four: Array[TrickPlay] = []
	var open_plays: int = harness.session.observe().trick.size()
	var animated: Array[TrickPlay] = harness.table.animations
	last_four = animated.slice(animated.size() - open_plays - 4, animated.size() - open_plays)
	assert_int(view.plays.size()).is_equal(4)
	for index: int in range(4):
		assert_object(view.plays[index].card).is_same(last_four[index].card)
		assert_int(view.plays[index].seat).is_equal(last_four[index].seat)
	var collected: TrickResult = harness.table.collected[settled - 1]
	assert_object(view.result).is_same(collected)
	assert_int(view.winner).is_equal(collected.winner)
	assert_object(view.winning_card).is_same(collected.winning_card)
	assert_int(view.points).is_equal(collected.points)
	assert_array(view.penalty_cards).is_equal(collected.penalty_cards)
	assert_str(view.summary).is_equal(HeartsRuleText.trick_summary(collected))
	assert_int(view.rule_reasons.size()).is_equal(4)


func test_s02_looking_back_changes_nothing() -> void:
	for visibility: Hearts.Visibility in [OPEN, CONCEALED]:
		var setup: HandSetup = TeachingTestSupport.setup(9, visibility)
		var harness: HandHarness = _at_turn(setup, 2)
		var digest: String = harness.digest()
		var picture: String = _picture(harness)
		var boards: int = harness.table.boards.size()
		var first: TrickView = harness.session.previous_trick()
		for look: int in range(5):
			assert_object(harness.session.previous_trick()).is_same(first)
		assert_str(first.fingerprint()).is_not_empty()
		assert_str(harness.digest()).is_equal(digest)
		assert_str(_picture(harness)).is_equal(picture)
		assert_int(harness.table.boards.size()).is_equal(boards)
		assert_bool(harness.table.input_enabled).is_true()
		# The turn that was open is still open: the learner plays on.
		var settled: int = harness.session.observe().tricks_settled
		assert_bool(harness.act()).is_true()
		harness.run()
		assert_int(harness.session.observe().tricks_settled).is_greater_equal(settled)
		assert_object(harness.play_out()).is_not_null()


func test_s02_there_is_no_previous_trick_before_one_is_settled() -> void:
	var harness: HandHarness = HandHarness.new()
	assert_object(harness.session.previous_trick()).is_null()
	harness.setup = harness.session.start(HandTestSupport.seeded(4, MatchLength.fixed_hands(2)))
	assert_object(harness.session.previous_trick()).is_null()
	harness = _at_turn(HandTestSupport.seeded(4, MatchLength.fixed_hands(2)), 5)
	assert_int(harness.session.previous_trick().number).is_greater_equal(5)
	# A restart and a new hand both start with nothing to look back at.
	harness.session.restart()
	assert_object(harness.session.previous_trick()).is_null()
	while harness.boundaries.is_empty():
		if not harness.step():
			harness.act()
	assert_int(harness.session.observe().hand_number).is_equal(2)
	assert_object(harness.session.previous_trick()).is_null()


func test_s02_with_hands_concealed_the_view_holds_only_what_everyone_saw() -> void:
	var views: int = 0
	for seed_value: int in [3, 12, 27]:
		var harness: HandHarness = HandHarness.started(
			TeachingTestSupport.setup(seed_value, CONCEALED)
		)
		var guard: int = 0
		var seen_tricks: int = 0
		while harness.phase() != HandObservation.Phase.FINISHED and guard < 3000:
			guard += 1
			var view: TrickView = harness.session.previous_trick()
			if view != null and view.number > seen_tricks:
				seen_tricks = view.number
				views += 1
				assert_array(view.decisions).is_empty()
				assert_str(view.fingerprint()).not_contains("reason")
				var led: PlayingCard.Suit = view.plays[0].card.suit
				for index: int in range(4):
					var card: PlayingCard = view.plays[index].card
					var why: Hearts.RuleReason = view.rule_reasons[index]
					# Each reason follows from the card and the rules.
					if index > 0 and card.suit == led:
						assert_int(why).is_equal(Hearts.RuleReason.FOLLOWS_SUIT)
					elif index > 0:
						(
							assert_array(
								[
									Hearts.RuleReason.VOID_IN_LED_SUIT,
									Hearts.RuleReason.ONLY_PENALTY_CARDS
								]
							)
							. contains([why])
						)
					elif card.is_two_of_clubs() and view.number == 1:
						assert_int(why).is_equal(Hearts.RuleReason.LEADS_TWO_OF_CLUBS)
					else:
						(
							assert_array(
								[
									Hearts.RuleReason.OPEN_LEAD,
									Hearts.RuleReason.OPEN_LEAD_NOT_HEARTS,
									Hearts.RuleReason.ONLY_HEARTS_TO_LEAD
								]
							)
							. contains([why])
						)
			if not harness.step():
				harness.act()
	assert_int(views).is_greater(30)


func test_s02_with_hands_open_each_bot_play_keeps_its_reason() -> void:
	var harness: HandHarness = _at_turn(TeachingTestSupport.setup(9, OPEN), 4)
	var view: TrickView = harness.session.previous_trick()
	assert_int(view.decisions.size()).is_equal(4)
	for index: int in range(4):
		var play: TrickPlay = view.plays[index]
		var decision: PlayDecision = view.decisions[index]
		if play.seat == LEARNER:
			assert_object(decision).is_null()
		else:
			assert_object(decision.card).is_same(play.card)
			assert_int(decision.seat).is_equal(play.seat)
			assert_object(ReasonCatalogue.strategy(decision.reason)).is_not_null()
