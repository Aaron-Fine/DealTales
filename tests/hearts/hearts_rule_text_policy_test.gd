# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## M7: what a card is told is worded from the card and the policy in
## force, in the positions a full hand can reach.

const WILLIAM: Hearts.Seat = Hearts.Seat.WILLIAM
const UNBROKEN: Array[String] = ["9C 5H KH QS", "3C 4C 5C 6C", "8C TC JC QC", "AC 2D 3D 4D"]


func _lead_results(breaking: HeartsPolicies.HeartsBreaking) -> Array[RuleResult]:
	var rules: HeartsRules = HandTestSupport.rules(
		HandTestSupport.ruleset_with(&"hearts_breaking", breaking)
	)
	return rules.evaluate(HandTestSupport.state(UNBROKEN, WILLIAM, false, false), WILLIAM)


func _text(results: Array[RuleResult], card_id: String) -> String:
	return HeartsRuleText.reason_text(HandTestSupport.result_for(results, card_id))


func _refusal(results: Array[RuleResult], card_id: String) -> String:
	return HeartsRuleText.restriction_text(HandTestSupport.result_for(results, card_id))


func test_a_lead_while_hearts_are_shut_never_says_any_card_may_lead() -> void:
	var results: Array[RuleResult] = _lead_results(HeartsPolicies.HeartsBreaking.HEART_PLAYED)
	for card_id: String in ["9C", "QS"]:
		assert_str(HandTestSupport.reason_key(results, card_id)).is_equal("open_lead_not_hearts")
		assert_str(_text(results, card_id)).is_equal("May lead. Hearts may not lead yet.")
		(
			assert_str(String(Hearts.rule_key(HandTestSupport.result_for(results, card_id).rule)))
			. is_equal("hearts.breaking_hearts")
		)
	assert_str(HeartsRuleText.card_description(HandTestSupport.result_for(results, "9C"))).is_equal(
		"Nine of clubs. Can play. May lead. Hearts may not lead yet."
	)


func test_heart_played_policy_names_only_a_heart() -> void:
	var results: Array[RuleResult] = _lead_results(HeartsPolicies.HeartsBreaking.HEART_PLAYED)
	assert_str(HandTestSupport.reason_key(results, "5H")).is_equal("hearts_not_broken")
	assert_str(_text(results, "5H")).is_equal("No heart has been played yet.")
	assert_str(_refusal(results, "KH")).is_equal(
		"A heart may not lead until a heart has been played. Lead another suit."
	)


func test_heart_or_queen_policy_names_the_queen_too() -> void:
	var results: Array[RuleResult] = _lead_results(
		HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED
	)
	assert_str(HandTestSupport.allowed(results)).is_equal("9C QS")
	assert_str(HandTestSupport.reason_key(results, "5H")).is_equal("hearts_or_queen_not_played")
	assert_str(_text(results, "5H")).is_equal("No heart or queen of spades has been played yet.")
	assert_str(_refusal(results, "KH")).is_equal(
		(
			"A heart may not lead until a heart or the queen of spades has been played."
			+ " Lead another suit."
		)
	)
	var refused: RuleResult = HandTestSupport.result_for(results, "5H")
	assert_str(String(Hearts.rule_key(refused.rule))).is_equal("hearts.breaking_hearts")
	assert_str(String(LessonLine.refusal_key(refused.reason))).is_equal("refusal_hearts_not_broken")
	assert_str(_text(results, "9C")).is_equal("May lead. Hearts may not lead yet.")


func test_any_time_policy_and_broken_hearts_say_any_card_may_lead() -> void:
	var any_time: Array[RuleResult] = _lead_results(HeartsPolicies.HeartsBreaking.ANY_TIME)
	assert_str(HandTestSupport.allowed(any_time)).is_equal("9C 5H KH QS")
	for card_id: String in ["9C", "QS", "5H", "KH"]:
		assert_str(_text(any_time, card_id)).is_equal("Any card may lead.")
	var broken: Array[RuleResult] = HandTestSupport.rules().evaluate(
		HandTestSupport.state(UNBROKEN, WILLIAM, true, false), WILLIAM
	)
	for card_id: String in ["9C", "5H"]:
		assert_str(_text(broken, card_id)).is_equal("Any card may lead.")


func test_a_leader_with_only_hearts_is_told_so_under_both_closed_policies() -> void:
	var hands: Array[String] = ["5H KH 2H", "3C 4C 5C", "8C TC JC", "AC 2D 3D"]
	for breaking: int in [1, 2]:
		var rules: HeartsRules = HandTestSupport.rules(
			HandTestSupport.ruleset_with(&"hearts_breaking", breaking)
		)
		var results: Array[RuleResult] = rules.evaluate(
			HandTestSupport.state(hands, WILLIAM, false, false), WILLIAM
		)
		assert_str(HandTestSupport.allowed(results)).is_equal("5H KH 2H")
		assert_str(_text(results, "5H")).is_equal("Only hearts in hand.")


func test_first_trick_refusals_name_the_card_and_never_points() -> void:
	var hands: Array[String] = ["2C 3C", "QS 5H 9D", "8C TC JC", "AC 2D 3D"]
	for heart_points: int in [1, 0]:
		var ruleset: HeartsRuleset = HandTestSupport.ruleset_with(&"heart_points", heart_points)
		ruleset.queen_of_spades_points = 13 * heart_points
		var rules: HeartsRules = HandTestSupport.rules(ruleset)
		var state: HeartsState = HandTestSupport.state(hands, WILLIAM, false, true)
		HandTestSupport.commit(rules, state, "2C")
		var results: Array[RuleResult] = rules.evaluate(state, Hearts.Seat.EMILY)
		assert_str(HandTestSupport.allowed(results)).is_equal("9D")
		assert_str(_text(results, "QS")).is_equal(
			"The queen of spades stays out of the first trick."
		)
		assert_str(_text(results, "5H")).is_equal("Hearts stay out of the first trick.")
		assert_str(_refusal(results, "5H")).is_equal(
			"Hearts and the queen of spades stay out of the first trick. Play another card."
		)
		for card_id: String in ["QS", "5H"]:
			assert_str(_text(results, card_id)).not_contains("point")
			assert_str(_refusal(results, card_id)).not_contains("point")
		assert_str(_text(results, "9D")).is_equal("No clubs in hand.")


func test_a_seat_forced_to_play_a_penalty_card_first_is_told_what_it_holds() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	for held: String in ["QS 5H 9H", "4H 5H 9H"]:
		var state: HeartsState = HandTestSupport.state(
			["2C 3C 4C", held, "8C TC JC", "AC 2D 3D"], WILLIAM, false, true
		)
		HandTestSupport.commit(rules, state, "2C")
		var results: Array[RuleResult] = rules.evaluate(state, Hearts.Seat.EMILY)
		assert_str(HandTestSupport.allowed(results)).is_equal(held)
		assert_str(_text(results, "5H")).is_equal(
			"Nothing but hearts or the queen of spades in hand."
		)


func test_every_reason_the_evaluation_can_give_has_its_own_text() -> void:
	var texts: Dictionary[String, int] = {}
	for reason: Hearts.RuleReason in [
		Hearts.RuleReason.OPEN_LEAD,
		Hearts.RuleReason.OPEN_LEAD_NOT_HEARTS,
		Hearts.RuleReason.MUST_LEAD_TWO_OF_CLUBS,
		Hearts.RuleReason.LEADS_TWO_OF_CLUBS,
		Hearts.RuleReason.ONLY_PENALTY_CARDS,
		Hearts.RuleReason.HEARTS_NOT_BROKEN,
		Hearts.RuleReason.HEARTS_OR_QUEEN_NOT_PLAYED,
		Hearts.RuleReason.ONLY_HEARTS_TO_LEAD,
	]:
		assert_bool(HeartsRuleText.REASON_TEXTS.has(reason)).is_true()
		texts[HeartsRuleText.REASON_TEXTS[reason]] = 1
		assert_str(String(Hearts.rule_key(Hearts.rule_for_reason(reason)))).starts_with("hearts.")
	assert_int(texts.size()).is_equal(8)
	for reason: Hearts.RuleReason in Hearts.RuleReason.values():
		assert_str(String(Hearts.rule_reason_key(reason))).is_not_empty()


func test_ten_uses_two_digits_in_a_card_label() -> void:
	assert_str(HeartsRuleText.card_label(LessonTestSupport.card("TD"))).is_equal("10♦")
