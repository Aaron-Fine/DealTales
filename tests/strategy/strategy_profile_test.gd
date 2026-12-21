# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## T01: the three profiles choose differently on the same position, each
## for a reason it can state, and every one of them reports a forced play
## as forced. The positions are written out in [ProfileFixture].

const CASUAL: StrategyProfile.Kind = StrategyProfile.Kind.CASUAL
const POSITIONAL: StrategyProfile.Kind = StrategyProfile.Kind.POSITIONAL
const TRACKING: StrategyProfile.Kind = StrategyProfile.Kind.CARD_TRACKING
const WILLIAM: Hearts.Seat = Hearts.Seat.WILLIAM
const EMILY: Hearts.Seat = Hearts.Seat.EMILY
const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER
const JAMES: Hearts.Seat = Hearts.Seat.JAMES

const OPENING: String = "W:2C E:TC L:AC J:QC"


## Position 1. Emily leads after the queen has gone and the two, three and
## four of hearts have been played.
func _lead_after_the_queen() -> SeatObservation:
	return ProfileFixture.observation(
		EMILY, "4C 9C 7D 3S 6S 5H 9H", [OPENING, "L:QS J:KS W:AS E:JS", "W:2H E:AH L:3H J:4H"]
	)


## Position 2. The learner's seat leads on the second trick with the queen
## still out.
func _lead_with_the_queen_out() -> SeatObservation:
	return ProfileFixture.observation(
		LEARNER, "3C 8C JC KC 6D 9D QD 4S 7S", ["W:2C E:5C L:AC J:9C"]
	)


## Position 3. Clubs are led and Emily has none, with the queen still out.
func _discard_with_the_queen_out() -> SeatObservation:
	return ProfileFixture.observation(EMILY, "AS 5S KD 9H 4H", [OPENING], "W:7C")


func test_t01_three_profiles_lead_three_cards_once_the_queen_is_gone() -> void:
	assert_array(ProfileFixture.choices(_lead_after_the_queen())).is_equal(
		["3S lowest_legal", "7D create_void", "5H safe_low_lead"]
	)


func test_t01_three_profiles_lead_three_cards_while_the_queen_is_out() -> void:
	assert_array(ProfileFixture.choices(_lead_with_the_queen_out())).is_equal(
		["3C lowest_legal", "6D shorten_suit", "4S flush_queen"]
	)


func test_t01_three_profiles_discard_three_cards_when_void() -> void:
	assert_array(ProfileFixture.choices(_discard_with_the_queen_out())).is_equal(
		["9H discard_heart", "KD create_void", "AS shed_high_spade"]
	)


func test_t01_last_to_play_the_casual_seat_ducks_and_the_others_take_a_free_trick() -> void:
	var seen: SeatObservation = ProfileFixture.observation(
		JAMES, "3C 8C KC 2D", [OPENING], "W:5C E:9C L:JC"
	)
	assert_array(ProfileFixture.choices(seen)).is_equal(
		["8C duck_under", "KC take_safe_trick", "KC take_safe_trick"]
	)
	# With a heart on the table the trick is not free and nobody takes it.
	var costly: SeatObservation = ProfileFixture.observation(
		JAMES, "3C 8C KC 2D", [OPENING], "W:5C E:9H L:JC"
	)
	assert_str(ProfileFixture.choice(POSITIONAL, costly)).is_equal("8C preserve_low")


func test_each_decision_names_the_cards_and_the_subject_that_support_it() -> void:
	var void_lead: PlayDecision = StrategyProfile.strategy(POSITIONAL).choose(
		_lead_after_the_queen()
	)
	assert_str(HandTestSupport.ids(void_lead.supporting_cards)).is_equal("7D")
	assert_bool(void_lead.has_subject_suit).is_true()
	assert_int(void_lead.subject_suit).is_equal(PlayingCard.Suit.DIAMONDS)
	var short: PlayDecision = StrategyProfile.strategy(POSITIONAL).choose(
		_lead_with_the_queen_out()
	)
	assert_str(HandTestSupport.ids(short.supporting_cards)).is_equal("6D 9D QD")
	assert_int(short.subject_suit).is_equal(PlayingCard.Suit.DIAMONDS)
	var safe: PlayDecision = StrategyProfile.strategy(TRACKING).choose(_lead_after_the_queen())
	assert_int(safe.subject_suit).is_equal(PlayingCard.Suit.HEARTS)
	assert_bool(safe.has_subject_seat).is_false()


func test_positional_seat_drops_the_queen_under_a_higher_spade() -> void:
	var under_king: SeatObservation = ProfileFixture.observation(
		EMILY, "QS 9S 3S 2D", [OPENING], "W:KS"
	)
	var decision: PlayDecision = StrategyProfile.strategy(POSITIONAL).choose(under_king)
	assert_str(ProfileFixture.choice(POSITIONAL, under_king)).is_equal("QS unload_queen")
	assert_str(HandTestSupport.ids(decision.supporting_cards)).is_equal("KS QS")
	assert_str(ProfileFixture.choice(TRACKING, under_king)).is_equal("QS unload_queen")
	# Under the jack the queen would win, so she stays.
	var under_jack: SeatObservation = ProfileFixture.observation(
		EMILY, "QS 9S 3S 2D", [OPENING], "W:JS"
	)
	assert_str(ProfileFixture.choice(POSITIONAL, under_jack)).is_equal("9S preserve_low")


func test_card_tracker_stays_out_of_a_suit_another_seat_failed_to_follow() -> void:
	var seen: SeatObservation = ProfileFixture.observation(
		JAMES, "4D TD 6C KS 9H", ["W:2C E:5C L:AC J:9C", "L:3D J:KD W:7H E:8D"]
	)
	var decision: PlayDecision = StrategyProfile.strategy(TRACKING).choose(seen)
	assert_str(ProfileFixture.choice(TRACKING, seen)).is_equal("6C avoid_shown_void")
	assert_int(decision.subject_seat).is_equal(WILLIAM)
	assert_int(decision.subject_suit).is_equal(PlayingCard.Suit.DIAMONDS)
	# The evidence is the card everyone saw William discard, then the lead.
	assert_str(HandTestSupport.ids(decision.supporting_cards)).is_equal("7H 6C")
	assert_str(ProfileFixture.choice(CASUAL, seen)).is_equal("4D lowest_legal")


func test_m10_a_history_no_hand_can_reach_is_refused() -> void:
	# The fixture this file once used: the learner discards a diamond on a
	# spade lead and still holds two spades.
	var impossible: Array[String] = [
		OPENING, "W:2S E:3S L:5S J:6S", "W:7S E:8S L:9S J:TS", "W:JS E:2D L:3D J:4D"
	]
	(
		assert_array(ProfileFixture.problems(LEARNER, "QS 4S 9C", impossible))
		. is_equal(
			[
				"seat 2 holds QS after showing it has none of the suit",
				"seat 2 holds 4S after showing it has none of the suit",
			]
		)
	)
	var later: Array[String] = [OPENING, "W:2S E:3D L:5S J:6S", "W:7S E:8S L:9S J:TS"]
	assert_array(ProfileFixture.problems(LEARNER, "QS 4S 9C", later)).is_equal(
		["trick 3: seat 1 plays 8S after showing it has none of the suit"]
	)
	assert_array(ProfileFixture.problems(LEARNER, "QC QS", [OPENING])).is_equal(
		["QC is held and was played"]
	)
	assert_array(ProfileFixture.problems(LEARNER, "QS", [OPENING], "W:3D E:2C")).is_equal(
		["2C is played twice"]
	)


func test_card_tracker_leads_the_queen_under_the_only_spades_left() -> void:
	var seen: SeatObservation = ProfileFixture.observation(
		LEARNER,
		"QS 4S 9C",
		[OPENING, "L:5S J:6S W:2S E:3S", "J:TS W:7S E:8S L:9S", "J:3D W:JS E:2D L:4D"]
	)
	# The learner followed every spade lead and won the last trick with a
	# diamond, on which William threw the jack. Only the ace and king are
	# out. Whoever holds one must play it on her.
	assert_str(ProfileFixture.choice(TRACKING, seen)).is_equal("QS safe_low_lead")
	assert_str(ProfileFixture.choice(CASUAL, seen)).is_equal("4S keep_queen")


func test_card_memory_holds_only_what_was_played_in_the_open() -> void:
	var seen: SeatObservation = ProfileFixture.observation(
		JAMES, "4D TD 6C KS 9H", ["W:2C E:5C L:AC J:9C", "L:3D J:KD W:7H E:8D"], "W:2S"
	)
	var memory: CardMemory = CardMemory.from_observation(seen)
	assert_bool(memory.can_count).is_true()
	assert_bool(memory.has_shown_void(WILLIAM, PlayingCard.Suit.DIAMONDS)).is_true()
	assert_str(String(memory.void_evidence(WILLIAM, PlayingCard.Suit.DIAMONDS).id)).is_equal("7H")
	assert_bool(memory.has_shown_void(EMILY, PlayingCard.Suit.DIAMONDS)).is_false()
	assert_object(memory.void_evidence(EMILY, PlayingCard.Suit.DIAMONDS)).is_null()
	# The open trick counts: the two of spades is played.
	assert_bool(memory.is_played(PlayingCard.from_id(&"2S"))).is_true()
	assert_bool(memory.queen_is_out()).is_true()
	# Thirteen diamonds: three played, two held, eight elsewhere.
	assert_int(memory.outstanding(PlayingCard.Suit.DIAMONDS).size()).is_equal(8)
	assert_bool(memory.cannot_win_if_led(PlayingCard.from_id(&"4D"))).is_false()


func test_card_tracker_counts_nothing_when_the_hand_began_mid_way() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["3C 8C JC KC 6D 9D QD 4S 7S", "2D 3D", "4D 5D", "7D 8D"], WILLIAM, true, false
	)
	var seen: SeatObservation = HeartsRound.from_position(rules, state, 2).observation(WILLIAM)
	var memory: CardMemory = CardMemory.from_observation(seen)
	assert_bool(memory.can_count).is_false()
	assert_bool(memory.queen_is_out()).is_false()
	assert_array(memory.outstanding(PlayingCard.Suit.SPADES)).is_empty()
	# No claim about the queen, so no spade lead to draw her out.
	assert_str(ProfileFixture.choice(TRACKING, seen)).is_equal("3C lowest_legal")


func test_t03_every_profile_reports_a_forced_play_as_forced() -> void:
	var seen: SeatObservation = ProfileFixture.observation(EMILY, "9C QS AH 4D", [OPENING], "W:5C")
	for kind: StrategyProfile.Kind in StrategyProfile.kinds():
		var decision: PlayDecision = StrategyProfile.strategy(kind).choose(seen)
		assert_str(ProfileFixture.choice(kind, seen)).is_equal("9C forced_play")
		assert_str(HandTestSupport.ids(decision.supporting_cards)).is_equal("9C")


func test_profiles_are_deterministic_and_only_choose_allowed_cards() -> void:
	var positions: Array[SeatObservation] = [
		_lead_after_the_queen(), _lead_with_the_queen_out(), _discard_with_the_queen_out()
	]
	for seen: SeatObservation in positions:
		for kind: StrategyProfile.Kind in StrategyProfile.kinds():
			var first: PlayDecision = StrategyProfile.strategy(kind).choose(seen)
			var second: PlayDecision = StrategyProfile.strategy(kind).choose(seen)
			assert_object(second.card).is_same(first.card)
			assert_int(second.reason).is_equal(first.reason)
			assert_array(seen.allowed_cards()).contains([first.card])


func _passed(kind: StrategyProfile.Kind, hand: String) -> PassDecision:
	var seen: SeatObservation = ProfileFixture.observation(EMILY, hand, [])
	return StrategyProfile.choose_pass(kind, seen, 3)


func test_t01_profiles_pass_differently_from_the_same_thirteen_cards() -> void:
	var hand: String = "2C 5C 3D 9D JD KD 4S QS 2H 5H 8H JH AH"
	var casual: PassDecision = _passed(CASUAL, hand)
	assert_str(HandTestSupport.ids(casual.cards)).is_equal("QS AH JH")
	assert_int(casual.reason).is_equal(Hearts.StrategyReason.PASS_DANGER)
	assert_str(HandTestSupport.ids(casual.supporting_cards)).is_equal("QS AH JH")
	# Two spades cannot protect the queen. The two clubs go with her.
	for kind: StrategyProfile.Kind in [POSITIONAL, TRACKING]:
		var planned: PassDecision = _passed(kind, hand)
		assert_str(HandTestSupport.ids(planned.cards)).is_equal("QS 5C 2C")
		assert_int(planned.reason).is_equal(Hearts.StrategyReason.PASS_SHORT_SUIT)
		assert_str(HandTestSupport.ids(planned.supporting_cards)).is_equal("5C 2C")
		assert_int(planned.subject_suit).is_equal(PlayingCard.Suit.CLUBS)


func test_positional_pass_keeps_a_queen_guarded_by_four_spades() -> void:
	var hand: String = "2C 5C 9C KC 3D 9D JD 4S 6S 9S QS 5H AH"
	assert_str(HandTestSupport.ids(_passed(POSITIONAL, hand).cards)).is_equal("JD 9D 3D")
	assert_str(HandTestSupport.ids(_passed(CASUAL, hand).cards)).is_equal("QS AH 5H")


func test_positional_pass_without_a_short_suit_passes_danger() -> void:
	var planned: PassDecision = _passed(POSITIONAL, "2C 5C 9C KC 3D 9D JD QD 4S 2H 5H 8H AH")
	assert_str(HandTestSupport.ids(planned.cards)).is_equal("AH 8H 5H")
	assert_int(planned.reason).is_equal(Hearts.StrategyReason.PASS_DANGER)
	assert_bool(planned.has_subject_suit).is_false()


func test_teaching_assignment_gives_each_bot_a_different_profile() -> void:
	var teaching: ProfileAssignment = ProfileAssignment.teaching()
	assert_int(teaching.for_seat(WILLIAM)).is_equal(POSITIONAL)
	assert_int(teaching.for_seat(EMILY)).is_equal(TRACKING)
	assert_int(teaching.for_seat(JAMES)).is_equal(CASUAL)
	assert_int(teaching.for_seat(LEARNER)).is_equal(CASUAL)
	assert_bool(teaching.is_valid()).is_true()
	var changed: ProfileAssignment = teaching.with_seat(JAMES, TRACKING)
	assert_int(changed.for_seat(JAMES)).is_equal(TRACKING)
	assert_int(teaching.for_seat(JAMES)).is_equal(CASUAL)


func test_a_setup_that_names_no_profiles_plays_the_v0_2_bots() -> void:
	var setup: HandSetup = HandTestSupport.seeded(11)
	assert_array(setup.profiles.values()).is_equal([1, 1, 1, 1])
	assert_array(ProfileAssignment.all_casual().values()).is_equal([1, 1, 1, 1])
	assert_array(ProfileAssignment.uniform(CASUAL).values()).is_equal([1, 1, 1, 1])
	# The casual profile is the v0.2 strategy, rule for rule.
	var result: MatchResult = HeartsRunner.new().run(setup)
	var hand: HeartsRound = HeartsRound.from_deal(HandTestSupport.rules(), result.hands[0].deal)
	for action: HandAction in result.hands[0].actions:
		if action.kind == HandAction.Kind.PASS:
			var passed: PassDecision = PassStrategy.choose(hand.observation(action.seat), 3)
			assert_array(action.cards).is_equal(passed.cards)
			hand.submit_pass(action.seat, action.cards)
			hand.exchange()
			continue
		var played: PlayDecision = HeartsStrategy.for_full_hand().choose(
			hand.observation(action.seat)
		)
		assert_object(action.cards[0]).is_same(played.card)
		hand.play(action.seat, action.cards[0])
		hand.capture()


func test_setup_refuses_a_profile_that_does_not_exist() -> void:
	var setup: HandSetup = HandTestSupport.seeded(3)
	setup.profiles = ProfileAssignment.from_values([1, 2, 9, 3])
	assert_array(setup.validate().errors).contains_exactly([Hearts.SetupError.INVALID_PROFILE])
	setup.profiles = ProfileAssignment.from_values([1, 2, 3])
	assert_bool(setup.validate().has_error(Hearts.SetupError.INVALID_PROFILE)).is_true()
	setup.profiles = null
	assert_bool(setup.validate().has_error(Hearts.SetupError.INVALID_PROFILE)).is_true()


func test_a_game_plays_each_seat_with_its_assigned_profile() -> void:
	var casual: MatchResult = HeartsRunner.new().run(HandTestSupport.seeded(11))
	var setup: HandSetup = HandTestSupport.seeded(11)
	setup.profiles = ProfileAssignment.teaching()
	var mixed: MatchResult = HeartsRunner.new().run(setup)
	var again: MatchResult = HeartsRunner.new().run(setup)
	assert_str(again.fingerprint()).is_equal(mixed.fingerprint())
	assert_str(mixed.hands[0].deal.fingerprint()).is_equal(casual.hands[0].deal.fingerprint())
	assert_str(mixed.fingerprint()).is_not_equal(casual.fingerprint())
