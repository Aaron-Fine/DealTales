# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## K03, K04 and K05 at the rules level: the opening lead, the first-trick
## policy and breaking hearts, each value of each policy. No session and no
## ports.

const WILLIAM: Hearts.Seat = Hearts.Seat.WILLIAM
const EMILY: Hearts.Seat = Hearts.Seat.EMILY
const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER
const JAMES: Hearts.Seat = Hearts.Seat.JAMES
const BREAK_DEAL: Array[String] = ["9C 5H 2D", "QS 4H 3D", "8C TC 6H", "AC 2C 7H"]


func test_k03_holder_of_two_of_clubs_may_lead_nothing_else() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["2C 9C AD 5S 7H", "3C 4C 5C 6C 7C", "8C TC JC QC KC", "AC 2D 3D 4D 5D"],
		WILLIAM,
		false,
		true
	)
	var untouched: String = state.fingerprint()
	var results: Array[RuleResult] = rules.evaluate(state, WILLIAM)
	assert_str(HandTestSupport.allowed(results)).is_equal("2C")
	assert_str(HandTestSupport.reason_key(results, "2C")).is_equal("leads_two_of_clubs")
	for refused: String in ["9C", "AD", "5S", "7H"]:
		var result: RuleResult = HandTestSupport.result_for(results, refused)
		assert_int(result.reason).is_equal(Hearts.RuleReason.MUST_LEAD_TWO_OF_CLUBS)
		assert_int(result.rule).is_equal(Hearts.RuleId.OPENING_LEAD)
		assert_str(String(Hearts.rule_key(result.rule))).is_equal("hearts.opening_lead")
		assert_str(HandTestSupport.ids(result.relevant_cards)).is_equal("2C")
	assert_str(state.fingerprint()).is_equal(untouched)
	var refusal: RuleResult = rules.commit_play(state, WILLIAM, PlayingCard.from_id(&"9C"))
	assert_bool(refusal.allowed).is_false()
	assert_str(state.fingerprint()).is_equal(untouched)


func test_k03_later_tricks_have_no_opening_obligation() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["2C 9C AD", "3C 4C 5C", "8C TC JC", "AC 2D 3D"], WILLIAM, false, false
	)
	assert_str(HandTestSupport.allowed(rules.evaluate(state, WILLIAM))).is_equal("2C 9C AD")


func test_k04_void_seat_with_a_plain_card_may_not_play_a_penalty_card() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["2C 9C AD", "QS 7H 4D", "8C TC JC", "AC 2D 3D"], WILLIAM, false, true
	)
	HandTestSupport.commit(rules, state, "2C")
	var untouched: String = state.fingerprint()
	var results: Array[RuleResult] = rules.evaluate(state, EMILY)
	assert_str(HandTestSupport.allowed(results)).is_equal("4D")
	assert_str(HandTestSupport.reason_key(results, "4D")).is_equal("void_in_led_suit")
	for refused: String in ["QS", "7H"]:
		var result: RuleResult = HandTestSupport.result_for(results, refused)
		assert_int(result.reason).is_equal(Hearts.RuleReason.NO_PENALTY_ON_FIRST_TRICK)
		assert_str(String(Hearts.rule_key(result.rule))).is_equal("hearts.first_trick")
		assert_str(HandTestSupport.ids(result.relevant_cards)).is_equal("4D")
		assert_bool(rules.commit_play(state, EMILY, result.card).allowed).is_false()
	assert_str(state.fingerprint()).is_equal(untouched)


func test_k04_void_seat_with_only_penalty_cards_may_play_any_of_them() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["2C 9C AD", "QS 7H AH", "8C TC JC", "AC 2D 3D"], WILLIAM, false, true
	)
	HandTestSupport.commit(rules, state, "2C")
	var results: Array[RuleResult] = rules.evaluate(state, EMILY)
	assert_str(HandTestSupport.allowed(results)).is_equal("QS 7H AH")
	for result: RuleResult in results:
		assert_int(result.reason).is_equal(Hearts.RuleReason.ONLY_PENALTY_CARDS)
		assert_int(result.rule).is_equal(Hearts.RuleId.FIRST_TRICK)
	assert_bool(rules.commit_play(state, EMILY, PlayingCard.from_id(&"QS")).allowed).is_true()


func test_k04_seat_holding_clubs_is_bound_by_follow_suit_alone() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["2C 9C AD", "QS 7H 4C", "8C TC JC", "AC 2D 3D"], WILLIAM, false, true
	)
	HandTestSupport.commit(rules, state, "2C")
	var results: Array[RuleResult] = rules.evaluate(state, EMILY)
	assert_str(HandTestSupport.allowed(results)).is_equal("4C")
	assert_str(HandTestSupport.reason_key(results, "QS")).is_equal("must_follow")
	assert_str(HandTestSupport.reason_key(results, "7H")).is_equal("must_follow")


func test_k04_any_card_policy_lets_a_void_seat_play_points_at_once() -> void:
	var rules: HeartsRules = HandTestSupport.rules(
		HandTestSupport.ruleset_with(&"first_trick", HeartsPolicies.FirstTrick.ANY_CARD)
	)
	var state: HeartsState = HandTestSupport.state(
		["2C 9C AD", "QS 7H 4D", "8C TC JC", "AC 2D 3D"], WILLIAM, false, true
	)
	HandTestSupport.commit(rules, state, "2C")
	var results: Array[RuleResult] = rules.evaluate(state, EMILY)
	assert_str(HandTestSupport.allowed(results)).is_equal("QS 7H 4D")
	assert_str(HandTestSupport.reason_key(results, "QS")).is_equal("void_in_led_suit")


func test_k04_restriction_ends_with_the_first_trick() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["2C 9C AD", "QS 7H 4D", "8C TC 5D", "AC JC 3D"], WILLIAM, false, true
	)
	HandTestSupport.commit(rules, state, "2C 4D 8C AC")
	assert_bool(state.opening_trick).is_true()
	var first: TrickResult = rules.capture_trick(state)
	assert_int(first.winner).is_equal(JAMES)
	assert_bool(state.opening_trick).is_false()
	HandTestSupport.commit(rules, state, "JC 9C")
	assert_str(HandTestSupport.allowed(rules.evaluate(state, EMILY))).is_equal("QS 7H")


func test_k05_heart_lead_is_refused_while_another_suit_is_held() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["9C 5H KH QS", "3C 4C 5C 6C", "8C TC JC QC", "AC 2D 3D 4D"], WILLIAM, false, false
	)
	var untouched: String = state.fingerprint()
	var results: Array[RuleResult] = rules.evaluate(state, WILLIAM)
	assert_str(HandTestSupport.allowed(results)).is_equal("9C QS")
	assert_str(HandTestSupport.reason_key(results, "9C")).is_equal("open_lead_not_hearts")
	assert_str(HeartsRuleText.reason_text(HandTestSupport.result_for(results, "9C"))).is_equal(
		"May lead. Hearts may not lead yet."
	)
	assert_str(HeartsRuleText.reason_text(HandTestSupport.result_for(results, "5H"))).is_equal(
		"No heart has been played yet."
	)
	for refused: String in ["5H", "KH"]:
		var result: RuleResult = HandTestSupport.result_for(results, refused)
		assert_int(result.reason).is_equal(Hearts.RuleReason.HEARTS_NOT_BROKEN)
		assert_str(String(Hearts.rule_key(result.rule))).is_equal("hearts.breaking_hearts")
		assert_str(HandTestSupport.ids(result.relevant_cards)).is_equal("9C QS")
		assert_bool(rules.commit_play(state, WILLIAM, result.card).allowed).is_false()
	assert_str(state.fingerprint()).is_equal(untouched)


func test_k05_leader_with_only_hearts_may_lead_one_and_breaks_hearts() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["5H KH", "3C 4H", "8C TC", "AC 2D"], WILLIAM, false, false
	)
	var results: Array[RuleResult] = rules.evaluate(state, WILLIAM)
	assert_str(HandTestSupport.allowed(results)).is_equal("5H KH")
	for result: RuleResult in results:
		assert_int(result.reason).is_equal(Hearts.RuleReason.ONLY_HEARTS_TO_LEAD)
	HandTestSupport.commit(rules, state, "5H")
	assert_bool(state.hearts_broken).is_true()


func test_k05_leader_with_hearts_and_the_queen_must_lead_the_queen() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["5H KH QS", "3C 4H 2S", "8C TC 3S", "AC 2D 4S"], WILLIAM, false, false
	)
	var results: Array[RuleResult] = rules.evaluate(state, WILLIAM)
	assert_str(HandTestSupport.allowed(results)).is_equal("QS")
	assert_str(HandTestSupport.reason_key(results, "5H")).is_equal("hearts_not_broken")


## The other household's reading: the queen need not be led.
func test_k05_a_leader_with_hearts_and_the_queen_may_be_spared_her() -> void:
	var rules: HeartsRules = HandTestSupport.rules(
		HandTestSupport.ruleset_with(&"hearts_breaking", HeartsPolicies.HeartsBreaking.QUEEN_SPARED)
	)
	var state: HeartsState = HandTestSupport.state(
		["5H KH QS", "3C 4H 6C", "8C TC 9C", "AC 2D 3D"], WILLIAM, false, false
	)
	var results: Array[RuleResult] = rules.evaluate(state, WILLIAM)
	assert_str(HandTestSupport.allowed(results)).is_equal("5H KH QS")
	assert_str(HandTestSupport.reason_key(results, "5H")).is_equal("only_hearts_or_queen_to_lead")
	assert_str(HandTestSupport.reason_key(results, "QS")).is_equal("queen_may_lead")
	# One card of another suit, a spade included, and the hearts wait.
	var other: HeartsState = HandTestSupport.state(
		["5H KH QS 2S", "3C 4H 6C 7C", "8C TC 9C JC", "AC 2D 3D 4D"], WILLIAM, false, false
	)
	assert_str(HandTestSupport.allowed(rules.evaluate(other, WILLIAM))).is_equal("QS 2S")


func test_k05_discarding_the_queen_does_not_break_hearts() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(BREAK_DEAL, WILLIAM, false, false)
	HandTestSupport.commit(rules, state, "9C QS 8C AC")
	assert_bool(state.hearts_broken).is_false()
	rules.capture_trick(state)
	assert_str(HandTestSupport.allowed(rules.evaluate(state, JAMES))).is_equal("2C")


func test_k05_queen_breaks_hearts_under_the_other_policy() -> void:
	var rules: HeartsRules = HandTestSupport.rules(
		HandTestSupport.ruleset_with(
			&"hearts_breaking", HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED
		)
	)
	var state: HeartsState = HandTestSupport.state(BREAK_DEAL, WILLIAM, false, false)
	assert_str(HandTestSupport.allowed(rules.evaluate(state, WILLIAM))).is_equal("9C 2D")
	HandTestSupport.commit(rules, state, "9C QS 8C AC")
	assert_bool(state.hearts_broken).is_true()
	rules.capture_trick(state)
	assert_str(HandTestSupport.allowed(rules.evaluate(state, JAMES))).is_equal("2C 7H")


func test_k05_hearts_may_be_led_at_any_time_under_that_policy() -> void:
	var rules: HeartsRules = HandTestSupport.rules(
		HandTestSupport.ruleset_with(&"hearts_breaking", HeartsPolicies.HeartsBreaking.ANY_TIME)
	)
	var state: HeartsState = HandTestSupport.state(BREAK_DEAL, WILLIAM, false, false)
	var results: Array[RuleResult] = rules.evaluate(state, WILLIAM)
	assert_str(HandTestSupport.allowed(results)).is_equal("9C 5H 2D")
	assert_str(HandTestSupport.reason_key(results, "5H")).is_equal("open_lead")


func test_k05_discarding_a_heart_breaks_hearts_for_later_leads() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(BREAK_DEAL, WILLIAM, false, false)
	HandTestSupport.commit(rules, state, "9C 4H 8C AC")
	assert_bool(state.hearts_broken).is_true()
	rules.capture_trick(state)
	assert_str(HandTestSupport.allowed(rules.evaluate(state, JAMES))).is_equal("2C 7H")


func test_following_a_heart_lead_is_never_blocked_by_unbroken_hearts() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["5H KH", "3C 4H", "8C TC", "AC 2D"], WILLIAM, false, false
	)
	HandTestSupport.commit(rules, state, "5H")
	assert_str(HandTestSupport.allowed(rules.evaluate(state, EMILY))).is_equal("4H")
	HandTestSupport.commit(rules, state, "4H")
	assert_str(HandTestSupport.allowed(rules.evaluate(state, LEARNER))).is_equal("8C TC")


func test_preview_commit_check_and_legal_set_agree_under_every_restriction() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var positions: Array[HeartsState] = [
		HandTestSupport.state(["2C 9C 7H", "3C 4C", "8C TC", "AC 2D"], WILLIAM, false, true),
		HandTestSupport.state(["9C 5H QS", "3C 4C", "8C TC", "AC 2D"], WILLIAM, false, false),
		HandTestSupport.state(["5H KH", "3C 4C", "8C TC", "AC 2D"], WILLIAM, false, false),
	]
	for state: HeartsState in positions:
		var previewed: String = HandTestSupport.allowed(rules.evaluate(state, WILLIAM))
		var committable: Array[PlayingCard] = []
		for card: PlayingCard in state.hand(WILLIAM):
			var trial: HeartsState = state.duplicate_state()
			if rules.commit_play(trial, WILLIAM, card).allowed:
				committable.append(card)
		assert_str(HandTestSupport.ids(committable)).is_equal(previewed)
		assert_str(HandTestSupport.ids(rules.legal_cards(state, WILLIAM))).is_equal(previewed)
		assert_str(previewed).is_not_empty()


## H1 of the v0.3 review. A restriction that barred nothing was reported
## as a forced exception.
func test_k04_void_seat_with_no_penalty_card_is_not_said_to_hold_only_penalty_cards() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["2C 9C AD", "KD 7D 4D", "8C TC JC", "AC 2D 3D"], WILLIAM, false, true
	)
	HandTestSupport.commit(rules, state, "2C")
	var results: Array[RuleResult] = rules.evaluate(state, EMILY)
	assert_str(HandTestSupport.allowed(results)).is_equal("KD 7D 4D")
	for result: RuleResult in results:
		assert_int(result.reason).is_equal(Hearts.RuleReason.VOID_IN_LED_SUIT)
		assert_str(HeartsRuleText.reason_text(result)).is_equal("No clubs in hand.")


func test_k05_leader_with_no_heart_is_not_said_to_hold_only_hearts() -> void:
	for breaking: HeartsPolicies.HeartsBreaking in [
		HeartsPolicies.HeartsBreaking.HEART_PLAYED,
		HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED
	]:
		var rules: HeartsRules = HandTestSupport.rules(
			HandTestSupport.ruleset_with(&"hearts_breaking", breaking)
		)
		var state: HeartsState = HandTestSupport.state(
			["9C KD QS", "3C 4C 5C", "8C TC 6H", "AC 2D 7H"], WILLIAM, false, false
		)
		var results: Array[RuleResult] = rules.evaluate(state, WILLIAM)
		assert_str(HandTestSupport.allowed(results)).is_equal("9C KD QS")
		for result: RuleResult in results:
			assert_int(result.reason).is_equal(Hearts.RuleReason.OPEN_LEAD_NOT_HEARTS)
			assert_str(HeartsRuleText.reason_text(result)).is_equal(
				"May lead. Hearts may not lead yet."
			)


## The reason of an allowed card is a function of that card and of what
## the whole table can see. Every allowed card of every seat, over played
## hands under each policy, agrees with [method HeartsRules.played_reason],
## which is given no hand.
func test_h1_an_allowed_reason_follows_from_the_card_and_public_facts_alone() -> void:
	var checked: int = 0
	var forced_hearts: int = 0
	for first: HeartsPolicies.FirstTrick in [
		HeartsPolicies.FirstTrick.NO_PENALTY_CARDS, HeartsPolicies.FirstTrick.ANY_CARD
	]:
		for breaking: HeartsPolicies.HeartsBreaking in [
			HeartsPolicies.HeartsBreaking.HEART_PLAYED,
			HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED,
			HeartsPolicies.HeartsBreaking.QUEEN_SPARED,
			HeartsPolicies.HeartsBreaking.ANY_TIME
		]:
			var ruleset: HeartsRuleset = HandTestSupport.standard_ruleset()
			ruleset.first_trick = first
			ruleset.hearts_breaking = breaking
			var rules: HeartsRules = HandTestSupport.rules(ruleset)
			for seed_value: int in range(12):
				var dealt: HeartsDeal = HeartsDeal.from_random(&"test.h1", 4, seed_value * 7919 + 1)
				var hand: HeartsRound = HeartsRound.from_deal(rules, dealt)
				while hand.phase == HeartsRound.Phase.PLAYING:
					var seat: Hearts.Seat = hand.turn
					var legal: Array[PlayingCard] = []
					for option: RuleResult in hand.evaluate(seat):
						if not option.allowed:
							continue
						legal.append(option.card)
						checked += 1
						assert_int(option.reason).is_equal(hand.played_reason(option.card))
						if option.reason == Hearts.RuleReason.ONLY_HEARTS_TO_LEAD:
							forced_hearts += 1
					# The highest card keeps hearts back, so forced leads occur.
					hand.play(seat, legal[(checked + seed_value) % legal.size()])
					if hand.is_trick_complete():
						hand.capture()
	assert_int(checked).is_greater(5000)
	assert_int(forced_hearts).is_greater(0)
