# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The one ordered strategy every bot plays in a full hand, rule by rule,
## and the pass choice. Each decision is made from a seat observation.

const WILLIAM: Hearts.Seat = Hearts.Seat.WILLIAM
const EMILY: Hearts.Seat = Hearts.Seat.EMILY
const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER
const JAMES: Hearts.Seat = Hearts.Seat.JAMES


## William leads. [param plays] are committed in turn order, then the seat
## to act decides.
func _decide(hands: Array[String], plays: String, opening: bool = false) -> PlayDecision:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(hands, WILLIAM, true, opening)
	HandTestSupport.commit(rules, state, plays)
	var hand_round: HeartsRound = HeartsRound.from_position(rules, state, 2)
	return HeartsStrategy.for_full_hand().choose(hand_round.observation(state.turn))


func _expect(decision: PlayDecision, card_id: String, reason: Hearts.StrategyReason) -> void:
	assert_str(String(decision.card.id)).is_equal(card_id)
	assert_str(String(Hearts.strategy_reason_key(decision.reason))).is_equal(
		String(Hearts.strategy_reason_key(reason))
	)


func test_a_single_legal_card_is_a_forced_play() -> void:
	var decision: PlayDecision = _decide(["5C 2D", "9C QS AH", "3C 4C", "6C 7C"], "5C")
	_expect(decision, "9C", Hearts.StrategyReason.FORCED_PLAY)


func test_void_seat_sheds_the_queen_first() -> void:
	var decision: PlayDecision = _decide(["5C 2D 3D", "QS AH 5D", "3C 4C 6D", "6C 7C 7D"], "5C")
	_expect(decision, "QS", Hearts.StrategyReason.DISCARD_QUEEN)


func test_void_seat_without_the_queen_sheds_its_highest_heart() -> void:
	var decision: PlayDecision = _decide(["5C 2D 3D", "AH 5H KD", "3C 4C 6D", "6C 7C 7D"], "5C")
	_expect(decision, "AH", Hearts.StrategyReason.DISCARD_HEART)


func test_void_seat_without_penalty_cards_sheds_its_highest_card() -> void:
	var decision: PlayDecision = _decide(["5C 2D 3D", "KD 5D 3S", "3C 4C 6D", "6C 7C 7D"], "5C")
	_expect(decision, "KD", Hearts.StrategyReason.DISCARD_HIGH)


func test_first_trick_policy_limits_what_a_void_seat_may_shed() -> void:
	var decision: PlayDecision = _decide(
		["2C 2D 3D 4D", "QS AH KD 5D", "3C 4C 6D 8D", "6C 7C 7D 9D"], "2C", true
	)
	_expect(decision, "KD", Hearts.StrategyReason.DISCARD_HIGH)


func test_following_seat_ducks_with_its_highest_losing_card() -> void:
	var decision: PlayDecision = _decide(["JC 2D 3D", "3C 9C KC", "4C 5C 6D", "6C 7C 7D"], "JC")
	_expect(decision, "9C", Hearts.StrategyReason.DUCK_UNDER)
	assert_str(HandTestSupport.ids(decision.supporting_cards)).is_equal("JC 9C")


func test_ducking_under_a_high_spade_unloads_the_queen() -> void:
	var decision: PlayDecision = _decide(["AS 2D 3D", "QS JS 2S", "4C 5C 6D", "6C 7C 7D"], "AS")
	_expect(decision, "QS", Hearts.StrategyReason.DUCK_UNDER)


func test_last_seat_takes_a_harmless_trick_with_its_highest_card() -> void:
	var decision: PlayDecision = _decide(["5C 2D", "6C 3D", "7C 4D", "9C KC"], "5C 6C 7C")
	_expect(decision, "KC", Hearts.StrategyReason.TAKE_SAFE_TRICK)


func test_last_seat_does_not_reach_for_a_trick_that_holds_a_heart() -> void:
	var decision: PlayDecision = _decide(["5C 2D", "6C 3D", "7H 4D", "9C KC"], "5C 6C 7H")
	_expect(decision, "9C", Hearts.StrategyReason.LOWEST_LEGAL)


func test_a_seat_that_is_not_last_wins_as_cheaply_as_it_can() -> void:
	var decision: PlayDecision = _decide(["5C 2D", "9C KC", "7C 4D", "6C 8C"], "5C")
	_expect(decision, "9C", Hearts.StrategyReason.LOWEST_LEGAL)


func test_seat_forced_to_win_a_spade_trick_keeps_the_queen_back() -> void:
	var decision: PlayDecision = _decide(["5S 2D", "QS AS", "7C 4D", "6C 8C"], "5S")
	_expect(decision, "AS", Hearts.StrategyReason.KEEP_QUEEN)


func test_leader_keeps_the_queen_and_leads_low() -> void:
	_expect(
		_decide(["QS 4D 9C", "6C 3D 2C", "7C 5D 3C", "8C 6D 4C"], ""),
		"4D",
		Hearts.StrategyReason.KEEP_QUEEN
	)
	_expect(
		_decide(["5C 9D KH", "6C 3D 2C", "7C 5D 3C", "8C 6D 4C"], ""),
		"5C",
		Hearts.StrategyReason.LOWEST_LEGAL
	)


func test_every_decision_is_one_of_the_cards_the_rules_allow() -> void:
	var strategy: HeartsStrategy = HeartsStrategy.for_full_hand()
	for seed_value: int in range(8):
		var game: HeartsGame = HandTestSupport.begun_game(HandTestSupport.seeded(seed_value))
		var hand: HeartsRound = game.current_round
		var picker: Callable = func(seat: Hearts.Seat, legal: Array[PlayingCard]) -> PlayingCard:
			var decision: PlayDecision = strategy.choose(hand.observation(seat))
			assert_bool(legal.has(decision.card)).is_true()
			assert_int(decision.seat).is_equal(seat)
			if legal.size() == 1:
				assert_int(decision.reason).is_equal(Hearts.StrategyReason.FORCED_PLAY)
			else:
				assert_int(decision.reason).is_not_equal(Hearts.StrategyReason.FORCED_PLAY)
			return decision.card
		HandTestSupport.play_hand(game, picker)
		assert_int(hand.tricks().size()).is_equal(13)


func _pass(hand: String) -> String:
	var none: Array[TrickPlay] = []
	var no_options: Array[RuleResult] = []
	var observation: SeatObservation = SeatObservation.new(
		EMILY, HandTestSupport.cards(hand), none, no_options
	)
	var decision: PassDecision = PassStrategy.choose(observation, 3)
	assert_int(decision.reason).is_equal(Hearts.StrategyReason.PASS_DANGER)
	assert_int(decision.seat).is_equal(EMILY)
	return HandTestSupport.ids(decision.cards)


func test_pass_sends_the_queen_then_high_spades_then_high_hearts() -> void:
	assert_str(_pass("2C 9C AC AD QS KS AS 2H KH AH 3D 4D 5D")).is_equal("QS AS KS")
	assert_str(_pass("2C 9C AC AD JS QS 2H KH AH 3D 4D 5D 6D")).is_equal("QS AH KH")
	assert_str(_pass("2C 9C AC AD JS 2S 2H 3H 4H 3D 4D 5D 6D")).is_equal("4H 3H 2H")
	assert_str(_pass("2C 9C AC AD JS 2S KC 3C 4C 3D 4D 5D 6D")).is_equal("AC AD KC")
	assert_str(_pass("2C 9C AC AD JS 2S KC 3C 4C 3D 4D 5D 6D")).is_equal(
		_pass("AD 6D 5D 4D 3D 4C 3C KC 2S JS AC 9C 2C")
	)
