# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The teaching planner as a pure question: given a level, a visibility,
## what the learner already knows and one event, which lines may be said.
## N02, H02, T03 and the repetition rule.

const WILLIAM: Hearts.Seat = Hearts.Seat.WILLIAM
const EMILY: Hearts.Seat = Hearts.Seat.EMILY
const JAMES: Hearts.Seat = Hearts.Seat.JAMES
const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const CONCEALED: Hearts.Visibility = Hearts.Visibility.CONCEALED
const RULES: Commentary.Level = Commentary.Level.RULES
const FULL: Commentary.Level = Commentary.Level.FULL
const OPENING: String = "W:2C E:TC L:AC J:QC"

var _memory: TeachingMemory


func before_test() -> void:
	_memory = TeachingMemory.new()


func _context(
	level: Commentary.Level, visibility: Hearts.Visibility, ruleset: HeartsRuleset = null
) -> TeachingContext:
	var source: HeartsRuleset = ruleset if ruleset != null else HandTestSupport.standard_ruleset()
	return TeachingContext.new(level, visibility, HeartsSetup.snapshot_of(source), _memory)


func _void_lead() -> SeatObservation:
	return ProfileFixture.observation(
		EMILY, "4C 9C 7D 3S 6S 5H 9H", [OPENING, "L:QS J:KS W:AS E:JS", "W:2H E:AH L:3H J:4H"]
	)


func _reason(
	level: Commentary.Level,
	visibility: Hearts.Visibility,
	kind: StrategyProfile.Kind,
	seen: SeatObservation
) -> Array[TeachingRequest]:
	return TeachingPlanner.before_bot_play(
		_context(level, visibility), StrategyProfile.strategy(kind).choose(seen), seen
	)


func _view(visibility: Hearts.Visibility) -> TableSnapshot:
	var state: HeartsState = HandTestSupport.state(
		["2C QS KH", "3C 4C 5H", "5C 6C 8H", "7C 8C 2H"], WILLIAM, false, true
	)
	var totals: Array[int] = [0, 0, 0, 0]
	return TableSnapshot.audience_view(state, visibility, 1, totals, true)


func _played(
	context: TeachingContext, hands: Array[String], plays: String, opening: bool = false
) -> Array[TeachingRequest]:
	var rules: HeartsRules = HeartsRules.new(context.rules)
	var state: HeartsState = HandTestSupport.state(hands, WILLIAM, false, opening)
	var cards: Array[PlayingCard] = HandTestSupport.cards(plays)
	var verdict: RuleResult = null
	var seat: Hearts.Seat = WILLIAM
	var was_broken: bool = false
	for card: PlayingCard in cards:
		seat = state.turn
		was_broken = state.hearts_broken
		verdict = rules.commit_play(state, seat, card)
	return TeachingPlanner.after_play(
		context,
		TrickPlay.new(seat, cards[cards.size() - 1]),
		verdict,
		state.hearts_broken and not was_broken
	)


func _keys(requests: Array[TeachingRequest]) -> Array[String]:
	var keys: Array[String] = []
	for request: TeachingRequest in requests:
		keys.append(String(request.line.key))
	return keys


func test_a_hand_starts_with_the_objective_and_the_pass_once_each() -> void:
	var context: TeachingContext = _context(RULES, CONCEALED)
	var requests: Array[TeachingRequest] = TeachingPlanner.hand_start(
		context, _view(CONCEALED), Hearts.PassDirection.LEFT
	)
	assert_array(_keys(requests)).is_equal(["intro_objective", "explain_passing"])
	var objective: LessonLine = requests[0].line
	assert_int(objective.speaker).is_equal(Hearts.Speaker.TABLE)
	assert_bool(objective.awaits_advance).is_true()
	assert_int(objective.queen_points).is_equal(13)
	assert_str(objective.rule_text).is_equal(
		"Lowest score wins. Each heart costs 1 point. The queen of spades costs 13 points."
	)
	# Concealed: only the learner's own penalty card is raised.
	assert_str(HandTestSupport.ids(objective.cards)).is_equal("8H")
	assert_array(requests[0].concepts).is_equal([TeachingConcept.OBJECTIVE])
	assert_str(requests[1].line.rule_text).contains("passes 3 cards to the left")
	# Planning records nothing. Only delivery does.
	assert_array(_memory.introduced()).is_empty()
	_memory.note(requests[0])
	_memory.note(requests[1])
	(
		assert_array(
			TeachingPlanner.hand_start(context, _view(CONCEALED), Hearts.PassDirection.RIGHT)
		)
		. is_empty()
	)
	# A hand with no pass explains no passing. It says that it has none.
	_memory = TeachingMemory.new()
	(
		assert_array(
			_keys(
				TeachingPlanner.hand_start(
					_context(RULES, OPEN), _view(OPEN), Hearts.PassDirection.HOLD
				)
			)
		)
		. is_equal(["intro_objective", "note_no_pass"])
	)


func test_r03_the_objective_reads_the_values_in_play() -> void:
	var seven: HeartsRuleset = HandTestSupport.ruleset_with(&"queen_of_spades_points", 7)
	var requests: Array[TeachingRequest] = TeachingPlanner.hand_start(
		_context(RULES, OPEN, seven), _view(OPEN), Hearts.PassDirection.HOLD
	)
	assert_int(requests[0].line.queen_points).is_equal(7)
	assert_str(requests[0].line.rule_text).contains("The queen of spades costs 7 points.")
	assert_str(HandTestSupport.ids(requests[0].line.cards)).is_equal("QS KH 5H 8H 2H")


func test_a_bots_reason_is_planned_only_at_full_with_every_hand_open() -> void:
	var seen: SeatObservation = _void_lead()
	var positional: StrategyProfile.Kind = StrategyProfile.Kind.POSITIONAL
	assert_array(_reason(RULES, OPEN, positional, seen)).is_empty()
	assert_array(_reason(FULL, CONCEALED, positional, seen)).is_empty()
	var requests: Array[TeachingRequest] = _reason(FULL, OPEN, positional, seen)
	assert_int(requests.size()).is_equal(1)
	var line: LessonLine = requests[0].line
	assert_str(String(line.key)).is_equal("reason_create_void")
	assert_int(line.speaker).is_equal(Hearts.Speaker.EMILY)
	assert_bool(line.awaits_advance).is_true()
	assert_str(String(line.card.id)).is_equal("7D")
	assert_str(HandTestSupport.ids(line.cards)).is_equal("7D")
	assert_object(line.decision).is_not_null()
	assert_bool(line.rule_result.allowed).is_true()
	assert_str(line.rule_text).starts_with("Emily plays the seven of diamonds")
	assert_int(requests[0].kind).is_equal(TeachingRequest.Kind.REASON)
	assert_array(requests[0].concepts).is_equal([TeachingConcept.VOID_PLAN])
	assert_array(requests[0].bases).contains([ReasonEntry.Ground.PREFERENCE])


func test_n02_concealed_play_plans_no_reason_and_no_private_card() -> void:
	var positions: Array[SeatObservation] = [
		_void_lead(),
		ProfileFixture.observation(EMILY, "AS 5S KD 9H 4H", [OPENING], "W:7C"),
		ProfileFixture.observation(JAMES, "3C 8C KC 2D", [OPENING], "W:5C E:9C L:JC"),
	]
	for seen: SeatObservation in positions:
		for kind: StrategyProfile.Kind in StrategyProfile.kinds():
			assert_array(_reason(FULL, CONCEALED, kind, seen)).is_empty()
	var passes: Array[PassDecision] = [
		StrategyProfile.choose_pass(
			StrategyProfile.Kind.POSITIONAL,
			ProfileFixture.observation(EMILY, "2C 5C 3D 9D JD KD 4S QS 2H 5H 8H JH AH", []),
			3
		)
	]
	(
		assert_array(
			TeachingPlanner.after_pass(_context(FULL, CONCEALED), passes, Hearts.PassDirection.LEFT)
		)
		. is_empty()
	)
	var open: Array[TeachingRequest] = TeachingPlanner.after_pass(
		_context(FULL, OPEN), passes, Hearts.PassDirection.LEFT
	)
	assert_array(_keys(open)).is_equal(["reason_pass_short_suit"])
	assert_str(HandTestSupport.ids(open[0].line.cards)).is_equal("QS 5C 2C")
	assert_object(open[0].line.pass_decision).is_same(passes[0])
	assert_str(open[0].line.rule_text).contains("to you.")


func test_n02_a_void_is_explained_only_once_an_off_suit_card_shows_it() -> void:
	var context: TeachingContext = _context(RULES, CONCEALED)
	var hands: Array[String] = ["5C 2D", "QS 2H", "3C 4D", "4C 5D"]
	# William leads a club. Emily is void and nobody has seen it yet.
	assert_array(_played(context, hands, "5C")).is_empty()
	var requests: Array[TeachingRequest] = _played(context, hands, "5C QS")
	assert_array(_keys(requests)).is_equal(["explain_void_discard"])
	var line: LessonLine = requests[0].line
	# The one card raised is the card on the table.
	assert_str(HandTestSupport.ids(line.cards)).is_equal("QS")
	assert_int(line.seat).is_equal(EMILY)
	assert_int(line.led_suit).is_equal(PlayingCard.Suit.CLUBS)
	assert_str(line.rule_text).starts_with("Emily has no clubs, so Emily may play another suit.")
	_memory.note(requests[0])
	assert_array(_played(context, hands, "5C QS")).is_empty()


func test_breaking_hearts_is_explained_for_the_policy_in_play() -> void:
	var hands: Array[String] = ["5C 2D", "QS 2H", "3C 4D", "4C 5D"]
	_memory.introduce(TeachingConcept.VOID_DISCARD)
	var heart: Array[TeachingRequest] = _played(_context(RULES, OPEN), hands, "5C 2H")
	assert_array(_keys(heart)).is_equal(["explain_hearts_broken"])
	assert_str(heart[0].line.rule_text).starts_with("A heart has been played")
	# The queen opens hearts only under the policy that says so.
	assert_array(_played(_context(RULES, OPEN), hands, "5C QS")).is_empty()
	var queen_breaks: HeartsRuleset = HandTestSupport.ruleset_with(
		&"hearts_breaking", HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED
	)
	var queen: Array[TeachingRequest] = _played(_context(RULES, OPEN, queen_breaks), hands, "5C QS")
	assert_str(queen[0].line.rule_text).starts_with("The queen of spades has been played")
	# Where a heart may always lead there is nothing to explain.
	var any_time: HeartsRuleset = HandTestSupport.ruleset_with(
		&"hearts_breaking", HeartsPolicies.HeartsBreaking.ANY_TIME
	)
	assert_array(_played(_context(RULES, OPEN, any_time), hands, "5C 2H")).is_empty()


func test_a_bot_leading_the_two_of_clubs_is_explained_once() -> void:
	var context: TeachingContext = _context(RULES, CONCEALED)
	var hands: Array[String] = ["2C 2D", "3C 2H", "5C 4D", "4C 5D"]
	var requests: Array[TeachingRequest] = _played(context, hands, "2C", true)
	assert_array(_keys(requests)).is_equal(["explain_opening_lead"])
	assert_str(requests[0].line.rule_text).is_equal(
		"The two of clubs starts every hand. William held it and led."
	)
	_memory.note(requests[0])
	assert_array(_played(context, hands, "2C", true)).is_empty()


func test_repetition_a_notable_reason_is_voiced_once_a_hand_per_seat_and_subject() -> void:
	var positional: StrategyProfile.Kind = StrategyProfile.Kind.POSITIONAL
	var first: Array[TeachingRequest] = _reason(FULL, OPEN, positional, _void_lead())
	_memory.note(first[0])
	# The same seat, the same reason, the same suit: nothing new to say.
	assert_array(_reason(FULL, OPEN, positional, _void_lead())).is_empty()
	# Another suit is a new plan.
	var clubs: SeatObservation = ProfileFixture.observation(
		EMILY, "9C 4D 7D 3S 6S", [OPENING, "L:QS J:KS W:AS E:JS", "W:2H E:AH L:3H J:4H"]
	)
	assert_array(_keys(_reason(FULL, OPEN, positional, clubs))).is_equal(["reason_create_void"])
	# Another seat has not said it yet.
	var james: SeatObservation = ProfileFixture.observation(
		JAMES, "4C 9C 7D 3S 6S 5H 9H", [OPENING, "L:QS J:KS W:AS E:JS", "W:2H E:AH L:3H J:4H"]
	)
	assert_array(_keys(_reason(FULL, OPEN, positional, james))).is_equal(["reason_create_void"])
	# A new hand clears what was said. The concept stays known.
	_memory.begin_hand()
	assert_bool(_memory.knows(TeachingConcept.VOID_PLAN)).is_true()
	assert_array(_keys(_reason(FULL, OPEN, positional, _void_lead()))).is_equal(
		["reason_create_void"]
	)


func test_repetition_a_routine_reason_is_voiced_only_while_its_concept_is_new() -> void:
	var casual: StrategyProfile.Kind = StrategyProfile.Kind.CASUAL
	var duck: SeatObservation = ProfileFixture.observation(
		JAMES, "3C 8C KC 2D", [OPENING], "W:5C E:9C L:JC"
	)
	var first: Array[TeachingRequest] = _reason(FULL, OPEN, casual, duck)
	assert_array(_keys(first)).is_equal(["reason_duck_under"])
	assert_str(HandTestSupport.ids(first[0].line.cards)).is_equal("JC 8C")
	_memory.note(first[0])
	assert_array(_reason(FULL, OPEN, casual, duck)).is_empty()
	_memory.begin_hand()
	assert_array(_reason(FULL, OPEN, casual, duck)).is_empty()


func test_t03_a_forced_play_and_the_lowest_card_are_played_without_a_line() -> void:
	var forced: SeatObservation = ProfileFixture.observation(
		EMILY, "9C QS AH 4D", [OPENING], "W:5C"
	)
	var lowest: SeatObservation = _void_lead()
	for kind: StrategyProfile.Kind in StrategyProfile.kinds():
		assert_array(_reason(FULL, OPEN, kind, forced)).is_empty()
	assert_array(_reason(FULL, OPEN, StrategyProfile.Kind.CASUAL, lowest)).is_empty()


func test_a_line_raises_only_cards_the_audience_can_see_now() -> void:
	var seen: SeatObservation = ProfileFixture.observation(
		JAMES, "4D TD 6C KS 9H", ["W:2C E:5C L:AC J:9C", "L:3D J:KD W:7H E:8D"]
	)
	var requests: Array[TeachingRequest] = _reason(
		FULL, OPEN, StrategyProfile.Kind.CARD_TRACKING, seen
	)
	var line: LessonLine = requests[0].line
	assert_str(String(line.key)).is_equal("reason_avoid_shown_void")
	# The seven of hearts lies in a taken trick. It is named, not raised.
	assert_str(HandTestSupport.ids(line.decision.supporting_cards)).is_equal("7H 6C")
	assert_str(HandTestSupport.ids(line.cards)).is_equal("6C")
	assert_str(line.rule_text).contains("William played the seven of hearts")
	assert_array(requests[0].bases).contains([ReasonEntry.Ground.DEDUCTION])


func test_skipping_plans_nothing_and_teaches_nothing() -> void:
	var context: TeachingContext = _context(FULL, OPEN)
	context.quiet = true
	(
		assert_array(TeachingPlanner.hand_start(context, _view(OPEN), Hearts.PassDirection.LEFT))
		. is_empty()
	)
	(
		assert_array(
			TeachingPlanner.before_bot_play(
				context,
				StrategyProfile.strategy(StrategyProfile.Kind.POSITIONAL).choose(_void_lead()),
				_void_lead()
			)
		)
		. is_empty()
	)
	assert_array(_played(context, ["5C", "QS 2D", "3C", "4C"], "5C QS")).is_empty()
	assert_array(_memory.introduced()).is_empty()


func test_the_first_trick_and_the_first_points_wait_to_be_read() -> void:
	var context: TeachingContext = _context(RULES, CONCEALED)
	var rules: HeartsRules = HandTestSupport.rules()
	var plain: TrickResult = rules.settle_trick(ProfileFixture.plays(OPENING))
	var costly: TrickResult = rules.settle_trick(ProfileFixture.plays("W:5C E:QS L:3C J:4C"))
	assert_array(TeachingPlanner.trick_concepts(context, plain)).is_equal(
		[TeachingConcept.TRICK_WINNER]
	)
	assert_array(TeachingPlanner.trick_concepts(context, costly)).is_equal(
		[TeachingConcept.TRICK_WINNER, TeachingConcept.PENALTIES]
	)
	_memory.introduce(TeachingConcept.TRICK_WINNER)
	assert_array(TeachingPlanner.trick_concepts(context, plain)).is_empty()
	assert_array(TeachingPlanner.trick_concepts(context, costly)).is_equal(
		[TeachingConcept.PENALTIES]
	)
	_memory.introduce(TeachingConcept.PENALTIES)
	assert_array(TeachingPlanner.trick_concepts(context, costly)).is_empty()


func test_public_remarks_count_cards_even_when_all_are_free() -> void:
	const Planner = preload("res://addons/dealtales/teaching/public_remarks.gd")
	var rules: HeartsRules = HeartsRules.new(HeartsRulesSnapshot.new(&"free", 1, 0, 0))
	var tricks: Array[TrickResult] = []
	var said: Array[int] = []
	var occasions: Array[String] = ["void", "", "out", "alone", "landed"]
	for cards: String in [
		"W:2C E:AC L:3C J:2D",
		"E:AS L:2S J:3S W:4S",
		"E:KS L:5S J:2H W:6S",
		"E:AH L:3H J:4H W:5H",
		"E:AD L:3D J:4D W:QS",
	]:
		tricks.append(rules.settle_trick(ProfileFixture.plays(cards)))
		var line: LessonLine = Planner.plan(tricks, FULL, said)
		if tricks.size() == 2:
			assert_object(line).is_null()
			continue
		if tricks.size() == 5:
			assert_object(line).is_null()
			line = Planner.plan(tricks, FULL, [])
			assert_str(line.rule_text).is_equal("Emily took the queen of spades.")
		assert_str(String(line.key)).starts_with("remark_%s_" % occasions[tricks.size() - 1])
		assert_bool(line.awaits_advance).is_false()
		if line.has_seat:
			assert_int(line.speaker).is_not_equal(Hearts.speaker_for(line.seat))
		said.append(tricks.size())
		assert_object(Planner.plan(tricks, FULL, said)).is_null()
		assert_object(Planner.plan(tricks, RULES, [])).is_null()
		assert_object(Planner.plan(tricks, Commentary.Level.OFF, [])).is_null()
