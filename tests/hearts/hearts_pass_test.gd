# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## K02: pass directions, the frozen exchange and refused passes.

const WILLIAM: Hearts.Seat = Hearts.Seat.WILLIAM
const EMILY: Hearts.Seat = Hearts.Seat.EMILY
const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER
const JAMES: Hearts.Seat = Hearts.Seat.JAMES


func _round(hand_number: int, ruleset: HeartsRuleset = null) -> HeartsRound:
	var deal: HeartsDeal = HeartsDeal.from_random(&"t", hand_number, DealRandom.from_seed(5).state)
	return HeartsRound.from_deal(HandTestSupport.rules(ruleset), deal)


func _first_three(hand_round: HeartsRound, seat: Hearts.Seat) -> Array[PlayingCard]:
	return hand_round.hand(seat).slice(0, 3)


func test_k02_cycle_is_left_right_across_hold_and_repeats() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var keys: Array[String] = []
	for hand_number: int in range(1, 10):
		keys.append(String(Hearts.pass_direction_key(rules.pass_direction(hand_number))))
	assert_array(keys).contains_exactly(
		["left", "right", "across", "hold", "left", "right", "across", "hold", "left"]
	)


func test_k02_the_other_cycles_pass_as_they_say() -> void:
	var left: HeartsRules = HandTestSupport.rules(
		HandTestSupport.ruleset_with(&"pass_cycle", HeartsPolicies.PassCycle.ALWAYS_LEFT)
	)
	var three: HeartsRules = HandTestSupport.rules(
		HandTestSupport.ruleset_with(&"pass_cycle", HeartsPolicies.PassCycle.LEFT_RIGHT_ACROSS)
	)
	var keys: Array[String] = []
	for hand_number: int in range(1, 6):
		keys.append(String(Hearts.pass_direction_key(three.pass_direction(hand_number))))
	assert_array(keys).contains_exactly(["left", "right", "across", "left", "right"])
	var never: HeartsRuleset = HandTestSupport.ruleset_with(
		&"pass_cycle", HeartsPolicies.PassCycle.NONE
	)
	for hand_number: int in range(1, 6):
		assert_int(left.pass_direction(hand_number)).is_equal(Hearts.PassDirection.LEFT)
		assert_int(HandTestSupport.rules(never).pass_direction(hand_number)).is_equal(
			Hearts.PassDirection.HOLD
		)
	assert_int(_round(1, never).phase).is_equal(HeartsRound.Phase.PLAYING)
	assert_int(_round(4, HandTestSupport.ruleset_with(&"pass_cycle", 2)).phase).is_equal(
		HeartsRound.Phase.PASSING
	)


func test_k02_targets_follow_the_table_clockwise() -> void:
	assert_int(Hearts.pass_target(WILLIAM, Hearts.PassDirection.LEFT)).is_equal(EMILY)
	assert_int(Hearts.pass_target(JAMES, Hearts.PassDirection.LEFT)).is_equal(WILLIAM)
	assert_int(Hearts.pass_target(WILLIAM, Hearts.PassDirection.RIGHT)).is_equal(JAMES)
	assert_int(Hearts.pass_target(LEARNER, Hearts.PassDirection.RIGHT)).is_equal(EMILY)
	assert_int(Hearts.pass_target(WILLIAM, Hearts.PassDirection.ACROSS)).is_equal(LEARNER)
	assert_int(Hearts.pass_target(JAMES, Hearts.PassDirection.ACROSS)).is_equal(EMILY)
	assert_int(Hearts.pass_target(EMILY, Hearts.PassDirection.HOLD)).is_equal(EMILY)


func test_k02_each_seats_three_cards_reach_the_right_seat() -> void:
	for hand_number: int in [1, 2, 3]:
		var hand_round: HeartsRound = _round(hand_number)
		var direction: Hearts.PassDirection = hand_round.pass_direction
		var given: Array[String] = []
		var kept: Array[String] = []
		for seat: Hearts.Seat in Hearts.seats():
			given.append(HandTestSupport.ids(_first_three(hand_round, seat)))
			kept.append(HandTestSupport.ids(hand_round.hand(seat).slice(3)))
			(
				assert_bool(hand_round.submit_pass(seat, _first_three(hand_round, seat)).allowed)
				. is_true()
			)
		var exchange: PassExchange = hand_round.exchange()
		assert_int(hand_round.phase).is_equal(HeartsRound.Phase.PLAYING)
		for seat: Hearts.Seat in Hearts.seats():
			var target: Hearts.Seat = Hearts.pass_target(seat, direction)
			assert_str(HandTestSupport.ids(exchange.received(target))).is_equal(given[seat])
			assert_int(exchange.source(target)).is_equal(seat)
			var held: Array[PlayingCard] = hand_round.hand(target)
			assert_int(held.size()).is_equal(13)
			for card: PlayingCard in HandTestSupport.cards(given[seat] + " " + kept[target]):
				assert_bool(held.has(card)).is_true()
		assert_int(hand_round.position().cards_in_hands()).is_equal(52)
		var leader: Hearts.Seat = hand_round.turn
		assert_bool(hand_round.hand(leader).has(PlayingCard.from_id(&"2C"))).is_true()


func test_k02_hold_hand_has_no_pass_and_refuses_one() -> void:
	var hand_round: HeartsRound = _round(4)
	assert_int(hand_round.phase).is_equal(HeartsRound.Phase.PLAYING)
	var untouched: String = hand_round.fingerprint()
	var verdict: PassResult = hand_round.submit_pass(WILLIAM, _first_three(hand_round, WILLIAM))
	assert_int(verdict.reason).is_equal(Hearts.RuleReason.PASS_NOT_OPEN)
	assert_object(hand_round.exchange()).is_null()
	assert_object(hand_round.pass_exchange).is_null()
	assert_str(hand_round.fingerprint()).is_equal(untouched)


func test_k02_nothing_moves_until_every_pass_is_fixed() -> void:
	var hand_round: HeartsRound = _round(1)
	var dealt: String = HandTestSupport.ids(hand_round.hand(EMILY))
	hand_round.submit_pass(WILLIAM, _first_three(hand_round, WILLIAM))
	hand_round.submit_pass(EMILY, _first_three(hand_round, EMILY))
	hand_round.submit_pass(JAMES, _first_three(hand_round, JAMES))
	assert_bool(hand_round.passes_complete()).is_false()
	assert_object(hand_round.exchange()).is_null()
	assert_str(HandTestSupport.ids(hand_round.hand(EMILY))).is_equal(dealt)
	var seen: SeatObservation = hand_round.observation(EMILY)
	assert_str(HandTestSupport.ids(seen.hand)).is_equal(dealt)
	assert_array(seen.knowledge.received).is_empty()
	assert_array(seen.knowledge.passed).is_empty()
	assert_bool(seen.knowledge.is_passing).is_true()
	assert_array(seen.options).is_empty()
	var early: RuleResult = hand_round.play(hand_round.turn, PlayingCard.from_id(&"2C"))
	assert_int(early.reason).is_equal(Hearts.RuleReason.NOT_YOUR_TURN)


func test_k02_one_seats_choice_cannot_move_another_seats_choice() -> void:
	var first: HeartsRound = _round(1)
	var second: HeartsRound = _round(1)
	for hand_round: HeartsRound in [first, second]:
		for seat: Hearts.Seat in [WILLIAM, EMILY, JAMES]:
			hand_round.submit_pass(seat, _first_three(hand_round, seat))
	first.submit_pass(LEARNER, first.hand(LEARNER).slice(0, 3))
	second.submit_pass(LEARNER, second.hand(LEARNER).slice(10, 13))
	var one: PassExchange = first.exchange()
	var two: PassExchange = second.exchange()
	for seat: Hearts.Seat in [WILLIAM, EMILY, JAMES]:
		assert_array(one.given(seat)).is_equal(two.given(seat))
	assert_array(one.given(LEARNER)).is_not_equal(two.given(LEARNER))
	assert_array(first.hand(WILLIAM)).is_equal(second.hand(WILLIAM))
	assert_array(first.hand(EMILY)).is_equal(second.hand(EMILY))
	assert_array(first.hand(JAMES)).is_not_equal(second.hand(JAMES))


func test_k02_bad_passes_are_refused_and_change_nothing() -> void:
	var hand_round: HeartsRound = _round(1)
	var held: Array[PlayingCard] = hand_round.hand(LEARNER)
	var foreign: PlayingCard = hand_round.hand(WILLIAM)[0]
	var untouched: String = hand_round.fingerprint()
	var none: Array[PlayingCard] = []
	var repeated: Array[PlayingCard] = [held[0], held[1], held[0]]
	var not_held: Array[PlayingCard] = [held[0], held[1], foreign]
	var unknown: Array[PlayingCard] = [held[0], held[1], null]
	var offers: Dictionary[String, Array] = {
		"pass_wrong_count none": none,
		"pass_wrong_count two": held.slice(0, 2),
		"pass_wrong_count four": held.slice(0, 4),
		"pass_repeats_card": repeated,
		"not_in_hand foreign": not_held,
		"not_in_hand unknown": unknown,
	}
	for label: String in offers:
		var offered: Array[PlayingCard] = []
		offered.assign(offers[label])
		var verdict: PassResult = hand_round.submit_pass(LEARNER, offered)
		assert_bool(verdict.allowed).is_false()
		assert_str(label).starts_with(String(Hearts.rule_reason_key(verdict.reason)))
		assert_int(verdict.rule).is_equal(Hearts.RuleId.PASSING)
		assert_int(verdict.required_count).is_equal(3)
		assert_str(HandText.pass_refusal(verdict)).is_not_empty()
		assert_str(hand_round.fingerprint()).is_equal(untouched)
	assert_bool(hand_round.has_passed(LEARNER)).is_false()
	assert_bool(hand_round.submit_pass(LEARNER, held.slice(0, 3)).allowed).is_true()
	var twice: PassResult = hand_round.submit_pass(LEARNER, held.slice(3, 6))
	assert_int(twice.reason).is_equal(Hearts.RuleReason.PASS_NOT_OPEN)
	assert_str(HandTestSupport.ids(hand_round.hand(LEARNER))).is_equal(HandTestSupport.ids(held))


func test_k02_after_the_exchange_a_seat_knows_only_its_own_side() -> void:
	var hand_round: HeartsRound = _round(1)
	for seat: Hearts.Seat in Hearts.seats():
		hand_round.submit_pass(seat, _first_three(hand_round, seat))
	var exchange: PassExchange = hand_round.exchange()
	var seen: SeatObservation = hand_round.observation(EMILY)
	assert_array(seen.knowledge.passed).is_equal(exchange.given(EMILY))
	assert_array(seen.knowledge.received).is_equal(exchange.given(WILLIAM))
	assert_bool(seen.knowledge.is_passing).is_false()
	assert_int(seen.knowledge.pass_direction).is_equal(Hearts.PassDirection.LEFT)
	assert_array(seen.knowledge.hand_sizes).contains_exactly([13, 13, 13, 13])
	assert_int(hand_round.actions().size()).is_equal(4)
	assert_str(str(hand_round.actions()[0])).starts_with("pass william ")
