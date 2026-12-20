# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The port-free game: one source of rules, one hand number, a clean
## start on reuse, and a public hand identity apart from the private one.

const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN


func _errors(setup: HandSetup) -> Array[Hearts.SetupError]:
	return HeartsGame.new().prepare(setup).errors


func test_m1_a_fixture_setup_has_one_ruleset_and_a_second_one_is_refused() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	var setup: HandSetup = HandSetup.from_fixture(fixture, OPEN)
	assert_object(setup.ruleset).is_same(fixture.ruleset)
	assert_array(_errors(setup)).is_empty()
	var other: HeartsRuleset = fixture.ruleset.duplicate(true)
	other.queen_of_spades_points = 7
	setup.ruleset = other
	assert_array(_errors(setup)).contains_exactly([Hearts.SetupError.RULESET_MISMATCH])
	setup.ruleset = null
	assert_array(_errors(setup)).contains_exactly([Hearts.SetupError.RULESET_MISMATCH])
	assert_array(_errors(HandSetup.from_fixture(null, OPEN))).contains_exactly(
		[Hearts.SetupError.MISSING_FIXTURE]
	)


func test_m1_the_game_plays_under_the_snapshot_the_report_validated() -> void:
	var ruleset: HeartsRuleset = HandTestSupport.ruleset_with(&"queen_of_spades_points", 7)
	var setup: HandSetup = HandSetup.seeded(ruleset, 3, OPEN)
	var game: HeartsGame = HeartsGame.new()
	var report: SetupReport = game.prepare(setup)
	assert_object(game.rules.snapshot).is_same(report.rules)
	assert_int(report.rules.queen_of_spades_points).is_equal(7)
	ruleset.queen_of_spades_points = 99
	ruleset.moon = HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	game.begin_hand()
	HandTestSupport.play_hand(game, HandTestSupport.william_high)
	assert_int(game.scored.score.raw_total()).is_equal(13 + 7)
	assert_int(game.rules.snapshot.policies.moon).is_equal(HeartsPolicies.Moon.ADD_TO_OTHERS)
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	var scenario: HeartsGame = HeartsGame.new()
	var scenario_report: SetupReport = scenario.prepare(HandSetup.from_fixture(fixture, OPEN))
	assert_object(scenario.rules.snapshot).is_same(scenario_report.rules)
	assert_object(HandSetup.seeded(null, 1, OPEN).validate().rules).is_null()


func test_m2_a_deal_and_its_setup_must_agree_on_the_hand_number() -> void:
	var rules: HeartsRuleset = HandTestSupport.standard_ruleset()
	var third: HeartsDeal = HandTestSupport.deal(HandTestSupport.MOON_HANDS, 3)
	var setup: HandSetup = HandSetup.from_deal(rules, third, OPEN)
	assert_int(setup.first_hand_number).is_equal(3)
	assert_array(_errors(setup)).is_empty()
	var game: HeartsGame = HandTestSupport.begun_game(setup)
	assert_int(game.current_round.hand_number).is_equal(3)
	assert_int(game.current_round.pass_direction).is_equal(Hearts.PassDirection.ACROSS)
	assert_str(String(game.hand_id)).is_equal("hearts.match/hand3")
	setup.first_hand_number = 4
	assert_array(_errors(setup)).contains_exactly([Hearts.SetupError.INVALID_HAND_NUMBER])
	setup.first_hand_number = 3
	assert_array(_errors(setup)).is_empty()
	for number: int in [0, -1]:
		var bad: HeartsDeal = HandTestSupport.deal(HandTestSupport.MOON_HANDS, number)
		assert_bool(bad.is_complete()).is_false()
		assert_array(_errors(HandSetup.from_deal(rules, bad, OPEN))).contains(
			[Hearts.SetupError.INVALID_DEAL]
		)


func test_m3_preparing_a_finished_game_again_clears_the_old_match() -> void:
	var game: HeartsGame = HandTestSupport.begun_game(HandTestSupport.seeded(7))
	HandTestSupport.play_hand(game, HandTestSupport.william_high)
	assert_object(game.result()).is_not_null()
	assert_int(game.hand_cues().size()).is_equal(1)
	(
		assert_bool(game.prepare(HandTestSupport.seeded(8, MatchLength.fixed_hands(2))).is_ok())
		. is_true()
	)
	assert_object(game.result()).is_null()
	assert_object(game.scored).is_null()
	assert_object(game.current_round).is_null()
	assert_bool(game.is_match_over()).is_false()
	assert_array(game.hand_cues()).is_empty()
	assert_str(String(game.hand_id)).is_empty()
	assert_array(game.totals()).contains_exactly([0, 0, 0, 0])
	game.begin_hand()
	assert_str(game.current_round.deal.fingerprint()).is_equal(
		HandTestSupport.begun_game(HandTestSupport.seeded(8)).current_round.deal.fingerprint()
	)
	HandTestSupport.play_hand(game, HandTestSupport.william_high)
	assert_object(game.result()).is_null()
	game.advance()
	HandTestSupport.play_hand(game, HandTestSupport.william_high)
	assert_int(game.result().hands_played).is_equal(2)


func test_m3_a_refused_setup_leaves_a_game_as_it_was() -> void:
	var game: HeartsGame = HandTestSupport.begun_game(HandTestSupport.seeded(7))
	HandTestSupport.play_hand(game, HandTestSupport.william_high)
	var untouched: String = game.fingerprint()
	var kept: MatchResult = game.result()
	(
		assert_bool(game.prepare(HandTestSupport.seeded(8, MatchLength.fixed_hands(0))).is_ok())
		. is_false()
	)
	assert_bool(game.prepare(null).is_ok()).is_false()
	assert_str(game.fingerprint()).is_equal(untouched)
	assert_str(game.result().fingerprint()).is_equal(kept.fingerprint())
	var fresh: HeartsGame = HeartsGame.new()
	assert_object(fresh.result()).is_null()
	assert_bool(fresh.is_match_over()).is_false()


func test_h1_the_public_hand_id_names_the_match_and_never_the_deal() -> void:
	var setup: HandSetup = HandTestSupport.seeded(4242, MatchLength.fixed_hands(2))
	var game: HeartsGame = HandTestSupport.begun_game(setup)
	assert_str(String(game.hand_id)).is_equal("hearts.match/hand1")
	assert_str(String(game.current_round.position().fixture_id)).is_equal("hearts.match/hand1")
	assert_str(String(game.current_round.deal.deal_id)).is_equal("hearts.seed.4242/hand1")
	HandTestSupport.play_hand(game, HandTestSupport.william_high)
	assert_str(String(game.scored.hand_id)).is_equal("hearts.match/hand1")
	assert_str(String(game.scored.cues[0].id)).starts_with("hearts.match/hand1/trick")
	game.advance()
	assert_str(String(game.hand_id)).is_equal("hearts.match/hand2")
	assert_str(String(game.current_round.deal.deal_id)).is_equal("hearts.seed.4242/hand2")
	var named: HandSetup = HandTestSupport.seeded(4242)
	named.match_id = &"story.evening_two"
	assert_str(String(HandTestSupport.begun_game(named).hand_id)).is_equal(
		"story.evening_two/hand1"
	)
	named.match_id = &""
	assert_array(_errors(named)).contains_exactly([Hearts.SetupError.MISSING_MATCH_ID])
	var scenario: HeartsGame = HandTestSupport.begun_game(
		HandSetup.from_fixture(LessonTestSupport.load_fixture(), OPEN)
	)
	assert_str(String(scenario.hand_id)).is_equal("hearts.last_club")


func test_h2_a_passing_round_names_no_leader_until_the_exchange() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var two: PlayingCard = PlayingCard.from_id(&"2C")
	for seed_value: int in range(8):
		var deal: HeartsDeal = DealTestSupport.seed_deal(seed_value)
		var hand: HeartsRound = HeartsRound.from_deal(rules, deal)
		assert_bool(hand.has_leader).is_false()
		assert_int(hand.position().leader).is_equal(Hearts.Seat.WILLIAM)
		for seat: Hearts.Seat in Hearts.seats():
			hand.submit_pass(seat, hand.hand(seat).slice(10, 13))
			assert_bool(hand.has_leader).is_false()
		hand.exchange()
		assert_bool(hand.has_leader).is_true()
		assert_bool(hand.hand(hand.turn).has(two)).is_true()
		assert_int(hand.position().leader).is_equal(hand.turn)
	var hold: HeartsRound = HeartsRound.from_deal(rules, HandTestSupport.moon_deal())
	assert_bool(hold.has_leader).is_true()
	assert_int(hold.turn).is_equal(Hearts.Seat.EMILY)
