# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## K06, K07 and K08 over whole hands: thirteen tricks, the hand's 26
## points and both moon policies.

const WILLIAM: Hearts.Seat = Hearts.Seat.WILLIAM
const JAMES: Hearts.Seat = Hearts.Seat.JAMES


func _game(deal: HeartsDeal, ruleset: HeartsRuleset = null) -> HeartsGame:
	var rules: HeartsRuleset = ruleset if ruleset != null else HandTestSupport.standard_ruleset()
	return HandTestSupport.begun_game(HandSetup.from_deal(rules, deal, Hearts.Visibility.OPEN))


func test_k06_k07_a_seeded_hand_plays_thirteen_tricks_for_26_points() -> void:
	for seed_value: int in range(12):
		var game: HeartsGame = HandTestSupport.begun_game(HandTestSupport.seeded(seed_value))
		HandTestSupport.play_hand(game, HandTestSupport.william_high)
		var hand: HeartsRound = game.current_round
		assert_int(hand.phase).is_equal(HeartsRound.Phase.SCORED)
		assert_int(hand.tricks().size()).is_equal(13)
		assert_int(hand.score.raw_total()).is_equal(26)
		assert_int(hand.position().cards_in_hands()).is_equal(0)
		assert_int(hand.position().cards_captured()).is_equal(52)
		assert_int(hand.actions().size()).is_equal(56)
		assert_object(hand.capture()).is_null()


func test_k07_raw_total_follows_the_point_values_in_play() -> void:
	var ruleset: HeartsRuleset = HandTestSupport.ruleset_with(&"queen_of_spades_points", 7)
	ruleset.heart_points = 2
	var game: HeartsGame = HandTestSupport.begun_game(
		HandSetup.seeded(ruleset, 3, Hearts.Visibility.OPEN)
	)
	HandTestSupport.play_hand(game, HandTestSupport.william_high)
	assert_int(game.rules.snapshot.hand_total()).is_equal(33)
	assert_int(game.current_round.score.raw_total()).is_equal(33)


func test_k08_shooter_scores_nothing_and_the_others_26_each() -> void:
	var game: HeartsGame = _game(HandTestSupport.moon_deal())
	assert_int(game.current_round.phase).is_equal(HeartsRound.Phase.PLAYING)
	assert_int(game.current_round.turn).is_equal(Hearts.Seat.EMILY)
	HandTestSupport.play_hand(game, HandTestSupport.william_high)
	var score: HandScore = game.current_round.score
	assert_bool(score.has_shooter).is_true()
	assert_int(score.shooter).is_equal(WILLIAM)
	assert_array(score.raw).contains_exactly([26, 0, 0, 0])
	assert_array(score.points).contains_exactly([0, 26, 26, 26])
	assert_int(score.rule).is_equal(Hearts.RuleId.SHOOTING_THE_MOON)
	assert_int(game.current_round.position().penalty_cards_taken(WILLIAM)).is_equal(14)


func test_k08_other_policy_takes_26_off_the_shooter() -> void:
	var game: HeartsGame = _game(
		HandTestSupport.moon_deal(),
		HandTestSupport.ruleset_with(&"moon", HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER)
	)
	HandTestSupport.play_hand(game, HandTestSupport.william_high)
	var score: HandScore = game.current_round.score
	assert_bool(score.has_shooter).is_true()
	assert_array(score.raw).contains_exactly([26, 0, 0, 0])
	assert_array(score.points).contains_exactly([-26, 0, 0, 0])


func test_k08_moon_award_follows_the_point_values_in_play() -> void:
	var game: HeartsGame = _game(
		HandTestSupport.moon_deal(), HandTestSupport.ruleset_with(&"queen_of_spades_points", 7)
	)
	HandTestSupport.play_hand(game, HandTestSupport.william_high)
	assert_array(game.current_round.score.raw).contains_exactly([20, 0, 0, 0])
	assert_array(game.current_round.score.points).contains_exactly([0, 20, 20, 20])


func test_k08_thirteen_hearts_without_the_queen_is_no_moon() -> void:
	var game: HeartsGame = _game(HandTestSupport.hearts_without_queen_deal())
	var picker: Callable = func(seat: Hearts.Seat, legal: Array[PlayingCard]) -> PlayingCard:
		var queen: PlayingCard = PlayingCard.from_id(&"QS")
		var two: PlayingCard = PlayingCard.from_id(&"2D")
		if seat == Hearts.Seat.LEARNER and legal.has(queen) and legal.size() > 8:
			return queen
		if seat == WILLIAM and legal.has(two) and legal.size() > 1:
			return two
		return HandTestSupport.william_high(seat, legal)
	HandTestSupport.play_hand(game, picker)
	var score: HandScore = game.current_round.score
	assert_bool(score.has_shooter).is_false()
	assert_array(score.raw).contains_exactly([13, 0, 0, 13])
	assert_array(score.points).contains_exactly([13, 0, 0, 13])
	assert_int(score.rule).is_equal(Hearts.RuleId.PENALTIES)
	assert_int(game.current_round.position().penalty_cards_taken(WILLIAM)).is_equal(13)
	assert_str(String(game.scored.cues[0].id)).is_equal("hearts.match/hand4/trick2/queen_taken")
	assert_int(game.scored.cues.size()).is_equal(1)
	assert_int(game.scored.cues[0].recipient).is_equal(JAMES)


func test_k08_worked_fixture_from_58_42_64_70() -> void:
	var setup: HandSetup = HandSetup.from_deal(
		HandTestSupport.standard_ruleset(), HandTestSupport.moon_deal(), Hearts.Visibility.OPEN
	)
	setup.starting_totals = [58, 42, 64, 70]
	var game: HeartsGame = HandTestSupport.begun_game(setup)
	HandTestSupport.play_hand(game, HandTestSupport.william_high)
	assert_array(game.totals()).contains_exactly([58, 42, 64, 70])
	assert_array(game.projected_totals()).contains_exactly([58, 68, 90, 96])
	var result: MatchResult = game.result()
	assert_array(result.totals).contains_exactly([58, 68, 90, 96])
	assert_array(result.score_deltas).contains_exactly([0, 26, 26, 26])
	assert_array(result.winners).contains_exactly([WILLIAM])
	assert_bool(result.is_tie).is_false()


func test_mid_hand_scenario_plays_to_its_end_with_no_pass_and_no_moon() -> void:
	var game: HeartsGame = HandTestSupport.begun_game(
		HandSetup.from_fixture(LessonTestSupport.load_fixture(), Hearts.Visibility.OPEN)
	)
	assert_int(game.current_round.phase).is_equal(HeartsRound.Phase.PLAYING)
	assert_object(game.current_round.deal).is_null()
	HandTestSupport.play_hand(game, HandTestSupport.william_high)
	assert_int(game.current_round.tricks().size()).is_equal(4)
	assert_int(game.current_round.score.raw_total()).is_equal(17)
	assert_bool(game.current_round.score.has_shooter).is_false()
	assert_str(String(game.hand_id)).is_equal("hearts.last_club")


func test_refused_plays_change_nothing_at_any_point_of_a_hand() -> void:
	var game: HeartsGame = HandTestSupport.begun_game(HandTestSupport.seeded(11))
	var hand: HeartsRound = game.current_round
	var checked: Array[int] = [0]
	var picker: Callable = func(seat: Hearts.Seat, legal: Array[PlayingCard]) -> PlayingCard:
		var untouched: String = game.fingerprint()
		for option: RuleResult in hand.evaluate(seat):
			if not option.allowed:
				assert_bool(hand.play(seat, option.card).allowed).is_false()
				checked[0] += 1
		var other: Hearts.Seat = Hearts.next_seat(seat)
		if not hand.hand(other).is_empty():
			assert_bool(hand.play(other, hand.hand(other)[0]).allowed).is_false()
		assert_bool(hand.play(seat, null).allowed).is_false()
		assert_str(game.fingerprint()).is_equal(untouched)
		return HandTestSupport.lowest(legal)
	HandTestSupport.play_hand(game, picker)
	assert_int(checked[0]).is_greater(100)
	assert_int(hand.score.raw_total()).is_equal(26)
