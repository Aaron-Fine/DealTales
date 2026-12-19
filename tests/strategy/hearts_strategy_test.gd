# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## P02: each NPC decides from its own observation. The first matching rule
## supplies the card and the reason together.

var _rules: HeartsRules
var _state: HeartsState


func before_test() -> void:
	_start(LessonTestSupport.load_fixture())


func test_william_leads_his_non_penalty_singleton_to_create_a_void() -> void:
	var decision: PlayDecision = _decide(Hearts.Seat.WILLIAM)
	assert_str(String(decision.card.id)).is_equal("JC")
	assert_int(decision.reason).is_equal(Hearts.StrategyReason.CREATE_VOID)
	assert_str(String(Hearts.strategy_reason_key(decision.reason))).is_equal("create_void")
	assert_array(LessonTestSupport.ids(decision.supporting_cards)).contains_exactly(["JC"])
	assert_int(decision.seat).is_equal(Hearts.Seat.WILLIAM)


func test_emily_plays_the_highest_club_below_the_jack_and_keeps_the_three() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC"])
	var decision: PlayDecision = _decide(Hearts.Seat.EMILY)
	assert_str(String(decision.card.id)).is_equal("9C")
	assert_int(decision.reason).is_equal(Hearts.StrategyReason.PRESERVE_LOW)
	assert_str(String(Hearts.strategy_reason_key(decision.reason))).is_equal("preserve_low")
	assert_array(LessonTestSupport.ids(decision.supporting_cards)).contains_exactly(
		["JC", "3C", "9C"]
	)


func test_james_discards_the_queen_when_void_after_either_learner_club() -> void:
	for learner_card: String in ["5C", "KC"]:
		_start(LessonTestSupport.load_fixture())
		LessonTestSupport.commit_all(_rules, _state, ["JC", "9C", learner_card])
		var decision: PlayDecision = _decide(Hearts.Seat.JAMES)
		assert_str(String(decision.card.id)).is_equal("QS")
		assert_int(decision.reason).is_equal(Hearts.StrategyReason.DISCARD_QUEEN)
		assert_str(String(Hearts.strategy_reason_key(decision.reason))).is_equal("discard_queen")
		assert_array(LessonTestSupport.ids(decision.supporting_cards)).contains_exactly(["QS"])


func test_forced_play_comes_before_the_seat_tactic() -> void:
	_start(LessonTestSupport.fixture_with_james_club())
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C", "KC"])
	var decision: PlayDecision = _decide(Hearts.Seat.JAMES)
	assert_str(String(decision.card.id)).is_equal("2C")
	assert_int(decision.reason).is_equal(Hearts.StrategyReason.FORCED_PLAY)
	assert_str(String(Hearts.strategy_reason_key(decision.reason))).is_equal("forced_play")
	assert_array(LessonTestSupport.ids(decision.supporting_cards)).contains_exactly(["2C"])


func test_decisions_ignore_cards_the_seat_cannot_see() -> void:
	var original: PlayDecision = _decide(Hearts.Seat.WILLIAM)
	_start(
		LessonTestSupport.fixture_with_hands(
			["JC", "4D", "7D", "KH"],
			["QS", "AD", "6D", "2H"],
			["3C", "9C", "8D", "5H"],
			["5C", "KC", "4S", "8H"]
		)
	)
	var swapped: PlayDecision = _decide(Hearts.Seat.WILLIAM)
	assert_object(swapped.card).is_same(original.card)
	assert_int(swapped.reason).is_equal(original.reason)
	assert_array(LessonTestSupport.ids(swapped.supporting_cards)).contains_exactly(
		LessonTestSupport.ids(original.supporting_cards)
	)


func test_emily_decides_the_same_whatever_the_later_seats_hold() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC"])
	var original: PlayDecision = _decide(Hearts.Seat.EMILY)
	_start(
		LessonTestSupport.fixture_with_hands(
			["JC", "4D", "7D", "KH"],
			["3C", "9C", "8D", "5H"],
			["QS", "AD", "6D", "2H"],
			["5C", "KC", "4S", "8H"]
		)
	)
	LessonTestSupport.commit_all(_rules, _state, ["JC"])
	var swapped: PlayDecision = _decide(Hearts.Seat.EMILY)
	assert_object(swapped.card).is_same(original.card)
	assert_int(swapped.reason).is_equal(original.reason)


func test_observation_holds_only_the_seat_hand_and_the_public_trick() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC"])
	var observation: SeatObservation = SeatObservation.from_state(_state, Hearts.Seat.EMILY, _rules)
	assert_int(observation.seat).is_equal(Hearts.Seat.EMILY)
	assert_array(LessonTestSupport.ids(observation.hand)).contains_exactly(["3C", "9C", "8D", "5H"])
	assert_array(LessonTestSupport.play_ids(observation.trick)).contains_exactly(["JC"])
	assert_array(LessonTestSupport.allowed_ids(observation.options)).contains_exactly(["3C", "9C"])
	assert_str(String(observation.current_winner().card.id)).is_equal("JC")


func test_choosing_is_repeatable_and_changes_nothing() -> void:
	var snapshot: String = _state.fingerprint()
	var first: PlayDecision = _decide(Hearts.Seat.WILLIAM)
	var second: PlayDecision = _decide(Hearts.Seat.WILLIAM)
	assert_object(second.card).is_same(first.card)
	assert_int(second.reason).is_equal(first.reason)
	assert_str(_state.fingerprint()).is_equal(snapshot)


func test_fallback_is_the_lowest_legal_card_with_clubs_before_diamonds() -> void:
	_start(
		LessonTestSupport.fixture_with_hands(
			["4D", "4C", "7D", "7C"],
			["3C", "9C", "8D", "5H"],
			["5C", "KC", "4S", "8H"],
			["QS", "AD", "6D", "2H"]
		)
	)
	var decision: PlayDecision = _decide(Hearts.Seat.WILLIAM)
	assert_str(String(decision.card.id)).is_equal("4C")
	assert_int(decision.reason).is_equal(Hearts.StrategyReason.LOWEST_LEGAL)
	assert_str(String(Hearts.strategy_reason_key(decision.reason))).is_equal("lowest_legal")


func test_a_penalty_singleton_does_not_create_a_void() -> void:
	_start(
		LessonTestSupport.fixture_with_hands(
			["KH", "4D", "7D", "9D"],
			["3C", "9C", "8D", "5H"],
			["5C", "KC", "4S", "8H"],
			["QS", "AD", "6D", "2H"]
		)
	)
	var decision: PlayDecision = _decide(Hearts.Seat.WILLIAM)
	assert_str(String(decision.card.id)).is_equal("4D")
	assert_int(decision.reason).is_equal(Hearts.StrategyReason.LOWEST_LEGAL)


func test_two_singletons_pick_the_lower_card() -> void:
	_start(
		LessonTestSupport.fixture_with_hands(
			["JC", "4S", "7D", "9D"],
			["3C", "9C", "8D", "5H"],
			["5C", "KC", "6S", "8H"],
			["QS", "AD", "6D", "2H"]
		)
	)
	var decision: PlayDecision = _decide(Hearts.Seat.WILLIAM)
	assert_str(String(decision.card.id)).is_equal("4S")
	assert_int(decision.reason).is_equal(Hearts.StrategyReason.CREATE_VOID)


func test_emily_with_nothing_to_preserve_falls_back() -> void:
	_start(
		LessonTestSupport.fixture_with_hands(
			["JC", "4D", "7D", "KH"],
			["3C", "QC", "8D", "5H"],
			["5C", "KC", "4S", "8H"],
			["QS", "AD", "6D", "2H"]
		)
	)
	LessonTestSupport.commit_all(_rules, _state, ["JC"])
	var decision: PlayDecision = _decide(Hearts.Seat.EMILY)
	assert_str(String(decision.card.id)).is_equal("3C")
	assert_int(decision.reason).is_equal(Hearts.StrategyReason.LOWEST_LEGAL)


func test_james_without_the_queen_discards_his_lowest_card() -> void:
	_start(
		LessonTestSupport.fixture_with_hands(
			["JC", "4D", "7D", "KH"],
			["3C", "9C", "8D", "5H"],
			["5C", "KC", "4S", "8H"],
			["3S", "AD", "6D", "2H"]
		)
	)
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C", "KC"])
	var decision: PlayDecision = _decide(Hearts.Seat.JAMES)
	assert_str(String(decision.card.id)).is_equal("2H")
	assert_int(decision.reason).is_equal(Hearts.StrategyReason.LOWEST_LEGAL)


func test_every_decision_is_a_card_the_rules_allow() -> void:
	var order: Array[Hearts.Seat] = [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY]
	for seat: Hearts.Seat in order:
		var decision: PlayDecision = _decide(seat)
		assert_bool(_rules.legal_cards(_state, seat).has(decision.card)).is_true()
		assert_bool(_rules.commit_play(_state, seat, decision.card).allowed).is_true()


func _start(fixture: HeartsFixture) -> void:
	var report: SetupReport = HeartsSetup.validate(fixture)
	_rules = HeartsRules.new(report.rules)
	_state = report.initial_state.duplicate_state()


func _decide(seat: Hearts.Seat) -> PlayDecision:
	var observation: SeatObservation = SeatObservation.from_state(_state, seat, _rules)
	return HeartsStrategy.for_seat(seat).choose(observation)
