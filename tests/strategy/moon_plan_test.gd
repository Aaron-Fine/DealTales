# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite

const WILLIAM: Hearts.Seat = Hearts.Seat.WILLIAM
const EMILY: Hearts.Seat = Hearts.Seat.EMILY


func test_t01_tempting_long_spades_still_need_heart_control() -> void:
	var seen: SeatObservation = ProfileFixture.observation(
		EMILY, "AS KS QS JS TS 9S 8S 7S AH QH JH AC AD", []
	)
	var plan: MoonPlan = MoonPlan.evaluate(seen)
	assert_int(plan.losers[PlayingCard.Suit.HEARTS]).is_equal(2)
	assert_str(plan.refusal).is_equal("hearts")


func test_t01_the_same_moon_can_end_a_target_match_or_buy_time() -> void:
	var cards: String = HandTestSupport.MOON_HANDS[WILLIAM]
	var scores: Array[int] = [85, 40, 75, 60]
	var seen: SeatObservation = ProfileFixture.observation(WILLIAM, cards, []).with_match(
		scores, 100, 0
	)
	assert_str(MoonPlan.evaluate(seen).refusal).is_equal("score")
	var subtract: HeartsRuleset = HandTestSupport.ruleset_with(
		&"moon", HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	)
	seen = ProfileFixture.observation(WILLIAM, cards, [], "", subtract).with_match(scores, 100, 0)
	assert_bool(MoonPlan.evaluate(seen).trying).is_true()
	seen.with_match(scores, 0, 1)
	assert_bool(MoonPlan.evaluate(seen).trying).is_false()
	# Two side losers are worth risking only when far behind.
	seen = ProfileFixture.observation(WILLIAM, "2C 3D AS KS QS AH KH QH JH TH 9H 8H 7H", [])
	assert_str(MoonPlan.evaluate(seen).refusal).is_equal("side")
	seen.with_match([20, 0, 0, 0], 100, 0)
	assert_bool(MoonPlan.evaluate(seen).trying).is_true()


func test_t01_pass_can_repair_one_extra_loser_but_cannot_assume_it_did() -> void:
	var seen: SeatObservation = ProfileFixture.observation(
		EMILY, "AS KS 8S JS TS 9S AH KH QH JH 3C AD KD", []
	)
	assert_str(MoonPlan.evaluate(seen).refusal).is_equal("side")
	var give: PassDecision = StrategyProfile.choose_pass(StrategyProfile.Kind.STRATEGIST, seen, 3)
	assert_str(HandTestSupport.ids(give.cards)).is_equal("3C 8S 9S")
	var received: SeatObservation = ProfileFixture.observation(
		EMILY, "AS KS JS TS AH KH QH JH AD KD 2D 3D 4D", []
	)
	assert_bool(MoonPlan.evaluate(received).trying).is_false()
