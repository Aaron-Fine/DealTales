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
	var rules: HeartsRules = HandTestSupport.rules()
	for seed_value: int in [3, 12, 27]:
		var harness: HandHarness = HandHarness.started(
			TeachingTestSupport.setup(seed_value, CONCEALED)
		)
		var guard: int = 0
		var seen_tricks: int = 0
		var hearts_open: bool = false
		while harness.phase() != HandObservation.Phase.FINISHED and guard < 3000:
			guard += 1
			var view: TrickView = harness.session.previous_trick()
			if view != null and view.number > seen_tricks:
				seen_tricks = view.number
				views += 1
				assert_array(view.decisions).is_empty()
				# No bot's reason: every play's fourth field is empty.
				for part: String in view.fingerprint().split(" "):
					if part.count(":") == 3:
						assert_str(part).ends_with(":")
				var led: PlayingCard.Suit = view.plays[0].card.suit
				for index: int in range(4):
					var card: PlayingCard = view.plays[index].card
					# Each reason is exactly the one the card and the public
					# course of the hand give. No hand is consulted.
					var expected: Hearts.RuleReason = rules.played_reason(
						card, index > 0, led, view.number == 1, hearts_open
					)
					assert_int(view.rule_reasons[index]).is_equal(expected)
					hearts_open = hearts_open or card.is_heart()
			if not harness.step():
				harness.act()
	assert_int(views).is_greater(30)


## Plays the given cards in turn order through a concealed game and
## returns the look back at each settled trick.
func _concealed_views(dealt: HeartsDeal, card_ids: String) -> Array[TrickView]:
	var setup: HandSetup = HandSetup.from_deal(HandTestSupport.standard_ruleset(), dealt, CONCEALED)
	var game: HeartsGame = HandTestSupport.begun_game(setup)
	var views: Array[TrickView] = []
	for card: PlayingCard in HandTestSupport.cards(card_ids):
		var hand: HeartsRound = game.current_round
		assert_bool(game.play(hand.turn, card).allowed).is_true()
		if hand.is_trick_complete():
			game.settle_trick()
			views.append(game.previous_trick())
	return views


func _assert_same_views(first: Array[TrickView], second: Array[TrickView], tricks: int) -> void:
	assert_int(first.size()).is_equal(tricks)
	assert_int(second.size()).is_equal(tricks)
	for index: int in range(mini(first.size(), second.size())):
		assert_str(second[index].fingerprint()).is_equal(first[index].fingerprint())
		assert_array(second[index].rule_reasons).is_equal(first[index].rule_reasons)


## H1 of the v0.3 review. Two deals that differ only in cards nobody has
## seen, played with the same cards face up, give the same look back.
func test_h1_a_void_discard_on_the_first_trick_tells_nothing_of_the_hand_it_left() -> void:
	# Hand 4, so nobody passes. Emily leads 2C, the learner and James are
	# void. James holds no penalty card in the first deal and the queen
	# of spades, swapped for his 3D with William, in the second.
	var hands: Array[String] = HandTestSupport.MOON_HANDS.duplicate()
	var first: Array[TrickView] = _concealed_views(HandTestSupport.deal(hands, 4), "2C 4S KD AC")
	hands[0] = hands[0].replace("QS", "3D")
	hands[3] = hands[3].replace("3D", "QS")
	var second: Array[TrickView] = _concealed_views(HandTestSupport.deal(hands, 4), "2C 4S KD AC")
	_assert_same_views(first, second, 1)
	assert_array(first[0].rule_reasons).is_equal(
		[
			Hearts.RuleReason.LEADS_TWO_OF_CLUBS,
			Hearts.RuleReason.VOID_IN_LED_SUIT,
			Hearts.RuleReason.VOID_IN_LED_SUIT,
			Hearts.RuleReason.FOLLOWS_SUIT
		]
	)


func test_h1_a_lead_before_hearts_are_broken_tells_nothing_of_the_hand_it_left() -> void:
	# Emily takes the first trick and leads 2D. In the first deal she has
	# no heart. In the second her unseen 9D is William's unseen 2H.
	var hands: Array[String] = [
		"2C 5C 6C 7C 8C 3D 4D 5D 2S 3S 4S 2H 3H",
		"AC KC QC JC TC 9C 2D 9D TD JD QD KD AD",
		"3C 6D 7D 8D 5S 6S 7S 8S 4H 5H 6H 7H 8H",
		"4C 9S TS JS QS KS AS 9H TH JH QH KH AH",
	]
	var played: String = "2C AC 3C 4C 2D 6D AS 3D"
	var first: Array[TrickView] = _concealed_views(HandTestSupport.deal(hands, 4), played)
	hands[0] = hands[0].replace("2H", "9D")
	hands[1] = hands[1].replace("9D", "2H")
	var second: Array[TrickView] = _concealed_views(HandTestSupport.deal(hands, 4), played)
	_assert_same_views(first, second, 2)
	assert_array(first[1].rule_reasons).is_equal(
		[
			Hearts.RuleReason.OPEN_LEAD_NOT_HEARTS,
			Hearts.RuleReason.FOLLOWS_SUIT,
			Hearts.RuleReason.VOID_IN_LED_SUIT,
			Hearts.RuleReason.FOLLOWS_SUIT
		]
	)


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
