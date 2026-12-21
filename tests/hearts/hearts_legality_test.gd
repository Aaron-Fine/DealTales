# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## R01 at the rules level, with no session and no ports.

var _rules: HeartsRules
var _state: HeartsState


func before_test() -> void:
	var report: SetupReport = HeartsSetup.validate(LessonTestSupport.load_fixture())
	_rules = HeartsRules.new(report.rules)
	_state = report.initial_state.duplicate_state()


func test_open_lead_allows_every_card_william_holds() -> void:
	var results: Array[RuleResult] = _rules.evaluate(_state, Hearts.Seat.WILLIAM)
	assert_array(LessonTestSupport.allowed_ids(results)).contains_exactly(["JC", "4D", "7D", "KH"])
	for result: RuleResult in results:
		assert_int(result.reason).is_equal(Hearts.RuleReason.OPEN_LEAD)
		assert_bool(result.has_led_suit).is_false()
		assert_array(result.relevant_cards).is_empty()


func test_r01_learner_preview_allows_two_clubs_and_rejects_two_cards() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C"])
	var snapshot: String = _state.fingerprint()
	var results: Array[RuleResult] = _rules.evaluate(_state, Hearts.Seat.LEARNER)
	assert_int(results.size()).is_equal(4)
	assert_array(LessonTestSupport.allowed_ids(results)).contains_exactly(["5C", "KC"])
	assert_array(LessonTestSupport.rejected_ids(results)).contains_exactly(["4S", "8H"])
	for result: RuleResult in results:
		assert_int(result.rule).is_equal(Hearts.RuleId.FOLLOW_SUIT)
		assert_str(String(Hearts.rule_key(result.rule))).is_equal("hearts.follow_suit")
		assert_int(result.led_suit).is_equal(PlayingCard.Suit.CLUBS)
		if result.allowed:
			assert_int(result.reason).is_equal(Hearts.RuleReason.FOLLOWS_SUIT)
			assert_array(result.relevant_cards).is_empty()
		else:
			assert_int(result.reason).is_equal(Hearts.RuleReason.MUST_FOLLOW)
			assert_array(LessonTestSupport.ids(result.relevant_cards)).contains_exactly(
				["5C", "KC"]
			)
	assert_str(_state.fingerprint()).is_equal(snapshot)


func test_r01_void_permits_every_card_james_holds() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C", "KC"])
	var snapshot: String = _state.fingerprint()
	var results: Array[RuleResult] = _rules.evaluate(_state, Hearts.Seat.JAMES)
	assert_array(LessonTestSupport.allowed_ids(results)).contains_exactly(["QS", "AD", "6D", "2H"])
	for result: RuleResult in results:
		assert_int(result.reason).is_equal(Hearts.RuleReason.VOID_IN_LED_SUIT)
	assert_str(_state.fingerprint()).is_equal(snapshot)


func test_r01_preview_commit_check_and_legal_set_agree() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C"])
	var previewed: Array[String] = LessonTestSupport.allowed_ids(
		_rules.evaluate(_state, Hearts.Seat.LEARNER)
	)
	var legal: Array[String] = LessonTestSupport.ids(
		_rules.legal_cards(_state, Hearts.Seat.LEARNER)
	)
	var committable: Array[String] = []
	for card: PlayingCard in _state.hand(Hearts.Seat.LEARNER):
		var trial: HeartsState = _state.duplicate_state()
		if _rules.commit_play(trial, Hearts.Seat.LEARNER, card).allowed:
			committable.append(String(card.id))
	assert_array(legal).contains_exactly(previewed)
	assert_array(committable).contains_exactly(previewed)


func test_rejecting_four_of_spades_changes_nothing() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C"])
	var snapshot: String = _state.fingerprint()
	var result: RuleResult = _rules.commit_play(
		_state, Hearts.Seat.LEARNER, LessonTestSupport.card("4S")
	)
	assert_bool(result.allowed).is_false()
	assert_int(result.reason).is_equal(Hearts.RuleReason.MUST_FOLLOW)
	assert_str(_state.fingerprint()).is_equal(snapshot)
	assert_int(_state.turn).is_equal(Hearts.Seat.LEARNER)


func test_rejecting_eight_of_hearts_changes_nothing() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C"])
	var snapshot: String = _state.fingerprint()
	var result: RuleResult = _rules.commit_play(
		_state, Hearts.Seat.LEARNER, LessonTestSupport.card("8H")
	)
	assert_bool(result.allowed).is_false()
	assert_int(result.reason).is_equal(Hearts.RuleReason.MUST_FOLLOW)
	assert_str(_state.fingerprint()).is_equal(snapshot)


func test_out_of_turn_unowned_and_unknown_cards_are_rejected() -> void:
	var snapshot: String = _state.fingerprint()
	var out_of_turn: RuleResult = _rules.commit_play(
		_state, Hearts.Seat.EMILY, LessonTestSupport.card("9C")
	)
	assert_int(out_of_turn.reason).is_equal(Hearts.RuleReason.NOT_YOUR_TURN)
	assert_str(String(Hearts.rule_key(out_of_turn.rule))).is_equal("hearts.turn_order")
	var unowned: RuleResult = _rules.commit_play(
		_state, Hearts.Seat.WILLIAM, LessonTestSupport.card("9C")
	)
	assert_int(unowned.reason).is_equal(Hearts.RuleReason.NOT_IN_HAND)
	var unknown: RuleResult = _rules.commit_play(_state, Hearts.Seat.WILLIAM, null)
	assert_int(unknown.reason).is_equal(Hearts.RuleReason.NOT_IN_HAND)
	assert_bool(out_of_turn.allowed or unowned.allowed or unknown.allowed).is_false()
	assert_str(_state.fingerprint()).is_equal(snapshot)


func test_a_fifth_play_is_rejected_until_the_trick_is_captured() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C", "KC", "QS"])
	var snapshot: String = _state.fingerprint()
	var extra: RuleResult = _rules.commit_play(
		_state, Hearts.Seat.WILLIAM, LessonTestSupport.card("4D")
	)
	assert_bool(extra.allowed).is_false()
	assert_int(extra.reason).is_equal(Hearts.RuleReason.NOT_YOUR_TURN)
	assert_str(_state.fingerprint()).is_equal(snapshot)


func test_card_descriptions_name_the_card_playability_and_restriction() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C"])
	var texts: Array[String] = []
	for result: RuleResult in _rules.evaluate(_state, Hearts.Seat.LEARNER):
		texts.append(HeartsRuleText.card_description(result))
	(
		assert_array(texts)
		. contains_exactly(
			[
				"Five of clubs. Can play. Follows clubs.",
				"King of clubs. Can play. Follows clubs.",
				"Four of spades. Cannot play. Follow clubs.",
				"Eight of hearts. Cannot play. Follow clubs.",
			]
		)
	)
	var refused: RuleResult = _rules.validate_play(
		_state, Hearts.Seat.LEARNER, LessonTestSupport.card("4S")
	)
	assert_str(HeartsRuleText.restriction_text(refused)).is_equal(
		"Clubs were led. Play one of your clubs."
	)
	var accepted: RuleResult = _rules.validate_play(
		_state, Hearts.Seat.LEARNER, LessonTestSupport.card("5C")
	)
	assert_str(HeartsRuleText.restriction_text(accepted)).is_equal("")


func test_void_and_lead_descriptions() -> void:
	var lead: RuleResult = _rules.evaluate(_state, Hearts.Seat.WILLIAM)[0]
	assert_str(HeartsRuleText.card_description(lead)).is_equal(
		"Jack of clubs. Can play. Any card may lead."
	)
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C", "KC"])
	var void_result: RuleResult = _rules.evaluate(_state, Hearts.Seat.JAMES)[0]
	assert_str(HeartsRuleText.card_description(void_result)).is_equal(
		"Queen of spades. Can play. No clubs in hand."
	)


## Every legal set of every turn of 72 played hands, six combinations of
## the two policies that restrict a card, as one digest.
func _legal_sets_digest() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for combination: int in range(6):
		var ruleset: HeartsRuleset = HandTestSupport.standard_ruleset()
		ruleset.first_trick = (1 + combination % 2) as HeartsPolicies.FirstTrick
		@warning_ignore("integer_division")
		ruleset.hearts_breaking = (1 + combination / 2) as HeartsPolicies.HeartsBreaking
		var rules: HeartsRules = HandTestSupport.rules(ruleset)
		for seed_value: int in range(12):
			var dealt: HeartsDeal = HeartsDeal.from_random(
				&"test.legal", 4, seed_value * 104729 + 3
			)
			var hand: HeartsRound = HeartsRound.from_deal(rules, dealt)
			var turns: int = 0
			while hand.phase == HeartsRound.Phase.PLAYING:
				var seat: Hearts.Seat = hand.turn
				var legal: Array[PlayingCard] = rules.legal_cards(hand.position(), seat)
				lines.append("%d %s" % [seat, HandTestSupport.ids(legal)])
				turns += 1
				hand.play(seat, legal[(turns * 7 + seed_value) % legal.size()])
				if hand.is_trick_complete():
					hand.capture()
	return "%d %s" % [lines.size(), "\n".join(lines).sha256_text()]


## H1 of the v0.3 review changed which reason an allowed card carries and
## must not change which cards are allowed. The digest was recorded from
## the rules as they stood at 39503c2, before the change.
func test_h1_the_reason_fix_left_every_legal_set_as_it_was() -> void:
	assert_str(_legal_sets_digest()).is_equal(
		"3744 16b6ad7090456d0ba1236ba43a1034e945b03e593b94557262ddc9ea5fb16d87"
	)
