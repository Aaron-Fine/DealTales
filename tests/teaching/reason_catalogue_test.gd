# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The reason catalogue: every rule reason and every strategy reason has
## one entry, a known concept and factual wording, so a table teaches with
## no authored line. T03, ADR 004.

const EMILY: Hearts.Seat = Hearts.Seat.EMILY
const JAMES: Hearts.Seat = Hearts.Seat.JAMES
const OPENING: String = "W:2C E:TC L:AC J:QC"


func _text(kind: StrategyProfile.Kind, seen: SeatObservation) -> String:
	return HeartsReasonText.play_text(StrategyProfile.strategy(kind).choose(seen), seen)


func test_every_reason_has_exactly_one_entry_with_a_known_concept() -> void:
	var keys: Dictionary[StringName, bool] = {}
	var rules: int = 0
	var strategies: int = 0
	for entry: ReasonEntry in ReasonCatalogue.entries():
		assert_bool(keys.has(entry.key)).is_false()
		keys[entry.key] = true
		assert_bool(TeachingConcept.is_known(entry.concept)).is_true()
		assert_array(entry.bases).is_not_empty()
		if entry.is_strategy():
			strategies += 1
			assert_object(ReasonCatalogue.strategy(entry.strategy_reason)).is_same(entry)
			assert_str(String(entry.key)).is_equal(
				"reason_%s" % Hearts.strategy_reason_key(entry.strategy_reason)
			)
		else:
			rules += 1
			assert_object(ReasonCatalogue.rule(entry.rule_reason)).is_same(entry)
			assert_array(entry.bases).is_equal([ReasonEntry.Ground.RULE])
	assert_int(rules).is_equal(Hearts.RuleReason.size())
	assert_int(strategies).is_equal(Hearts.StrategyReason.size())
	for reason: Hearts.RuleReason in Hearts.RuleReason.values():
		assert_object(ReasonCatalogue.rule(reason)).is_not_null()
	for reason: Hearts.StrategyReason in Hearts.StrategyReason.values():
		assert_object(ReasonCatalogue.strategy(reason)).is_not_null()


func test_concepts_cover_what_the_milestone_teaches() -> void:
	var taught: Dictionary[StringName, bool] = {}
	for entry: ReasonEntry in ReasonCatalogue.entries():
		taught[entry.concept] = true
	for concept: StringName in [
		TeachingConcept.PASSING,
		TeachingConcept.FOLLOW_SUIT,
		TeachingConcept.VOID_DISCARD,
		TeachingConcept.TRICK_WINNER,
		TeachingConcept.PENALTIES,
		TeachingConcept.BREAKING_HEARTS,
		TeachingConcept.FIRST_TRICK,
		TeachingConcept.VOID_PLAN,
		TeachingConcept.PRESERVE_LOW,
		TeachingConcept.QUEEN_PROTECTION,
	]:
		assert_bool(taught.has(concept)).is_true()
	# The objective and the moon are taught by a line and a cue, not a reason.
	assert_bool(TeachingConcept.is_known(TeachingConcept.OBJECTIVE)).is_true()
	assert_bool(TeachingConcept.is_known(TeachingConcept.MOON)).is_true()


func test_a_forced_play_and_the_plain_lowest_card_are_never_voiced() -> void:
	for reason: Hearts.StrategyReason in Hearts.StrategyReason.values():
		var silent: bool = (
			reason == Hearts.StrategyReason.FORCED_PLAY
			or reason == Hearts.StrategyReason.LOWEST_LEGAL
		)
		var entry: ReasonEntry = ReasonCatalogue.strategy(reason)
		assert_bool(entry.voice == ReasonEntry.Voice.SILENT).is_equal(silent)
	# A forced play claims a rule and nothing else. No preference is invented.
	assert_array(ReasonCatalogue.strategy(Hearts.StrategyReason.FORCED_PLAY).bases).is_equal(
		[ReasonEntry.Ground.RULE]
	)


func test_fallback_text_states_the_evidence_of_each_tactic() -> void:
	var void_lead: SeatObservation = ProfileFixture.observation(
		EMILY, "4C 9C 7D 3S 6S 5H 9H", [OPENING, "L:QS J:KS W:AS E:JS", "W:2H E:AH L:3H J:4H"]
	)
	assert_str(_text(StrategyProfile.Kind.POSITIONAL, void_lead)).is_equal(
		(
			"Emily plays the seven of diamonds, the only diamond in that hand."
			+ " With none left, Emily may discard when diamonds are led."
		)
	)
	assert_str(_text(StrategyProfile.Kind.CARD_TRACKING, void_lead)).is_equal(
		(
			"Emily leads the five of hearts. No lower heart is in another hand"
			+ " and a higher one is, so it cannot win the trick."
		)
	)
	assert_str(_text(StrategyProfile.Kind.CASUAL, void_lead)).is_equal(
		"Emily plays the three of spades, the lowest card that may be played."
	)
	var last: SeatObservation = ProfileFixture.observation(
		JAMES, "3C 8C KC 2D", [OPENING], "W:5C E:9C L:JC"
	)
	assert_str(_text(StrategyProfile.Kind.CASUAL, last)).is_equal(
		(
			"James plays the eight of clubs under the jack of clubs."
			+ " A lower card of the suit led cannot win the trick."
		)
	)
	assert_str(_text(StrategyProfile.Kind.POSITIONAL, last)).is_equal(
		(
			"James plays last and no heart or queen of spades is in the trick,"
			+ " so James takes it with the king of clubs at no cost."
		)
	)
	var tracked: SeatObservation = ProfileFixture.observation(
		JAMES, "4D TD 6C KS 9H", ["W:2C E:5C L:AC J:9C", "L:3D J:KD W:7H E:8D"]
	)
	assert_str(_text(StrategyProfile.Kind.CARD_TRACKING, tracked)).is_equal(
		(
			"William played the seven of hearts when diamonds were led, so William has"
			+ " no diamonds. James leads the six of clubs instead of a diamond."
		)
	)
	var forced: SeatObservation = ProfileFixture.observation(
		EMILY, "9C QS AH 4D", [OPENING], "W:5C"
	)
	assert_str(_text(StrategyProfile.Kind.CASUAL, forced)).is_equal(
		"Emily has only one card that may be played: the nine of clubs."
	)


func test_fallback_text_for_a_pass_names_the_cards_and_the_plan() -> void:
	var seen: SeatObservation = ProfileFixture.observation(
		EMILY, "2C 5C 3D 9D JD KD 4S QS 2H 5H 8H JH AH", []
	)
	var planned: PassDecision = StrategyProfile.choose_pass(
		StrategyProfile.Kind.POSITIONAL, seen, 3
	)
	assert_str(HeartsReasonText.pass_text(planned, Hearts.Seat.LEARNER)).is_equal(
		(
			"Emily passes the queen of spades, the five of clubs and the two of clubs to you."
			+ " That is every club Emily held: the plan is a void in clubs."
		)
	)
	var casual: PassDecision = StrategyProfile.choose_pass(StrategyProfile.Kind.CASUAL, seen, 3)
	assert_str(HeartsReasonText.pass_text(casual, JAMES)).is_equal(
		(
			"Emily passes the queen of spades, the ace of hearts and the jack of hearts to James."
			+ " High cards and penalty cards are the ones a seat usually wants to give away."
		)
	)


func test_table_explanations_read_the_event_they_follow() -> void:
	var same: Array[Hearts.PassDirection] = []
	assert_str(HeartsReasonText.passing_text(Hearts.PassDirection.ACROSS, 3, same)).is_equal(
		(
			"First, give three cards to William."
			+ " High cards take tricks, so most people give those away."
			+ " You choose before you see what you get."
		)
	)
	assert_str(HeartsReasonText.opening_lead_text(Hearts.Seat.WILLIAM)).is_equal(
		"The two of clubs starts every hand. William held it and led."
	)
	assert_str(HeartsReasonText.void_discard_text(JAMES, PlayingCard.Suit.CLUBS)).is_equal(
		(
			"James has no clubs, so James may play another suit."
			+ " A card of another suit cannot win the trick."
		)
	)
	(
		assert_str(HeartsReasonText.void_discard_text(Hearts.Seat.LEARNER, PlayingCard.Suit.CLUBS))
		. starts_with("You have no clubs, so you may play another suit.")
	)
	assert_str(HeartsReasonText.hearts_broken_text(PlayingCard.from_id(&"5H"))).is_equal(
		"A heart has been played, so a heart may now be led."
	)
	assert_str(HeartsReasonText.hearts_broken_text(PlayingCard.from_id(&"QS"))).is_equal(
		"The queen of spades has been played, so a heart may now be led."
	)
