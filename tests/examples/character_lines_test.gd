# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The 32 authored character lines of a full hand: each is a key the
## planner can ask for, each uses only slots the typed line supplies, and
## each resolves, with every slot filled, wherever it comes up in a set of
## seeded matches. No brace reaches the screen.

const SAMPLE_MATCHES: int = 48
const HANDS: int = 4
const ZERO_POINT_MATCHES: int = 12
## Words by which a line speaks of the score, and the phrases that say
## nothing is at stake, which stay true when no card costs anything.
const POINT_WORDS: Array[String] = ["point", "cost", "score", "penalt"]
const NOTHING_AT_STAKE: Array[String] = ["costs nothing", "costs me nothing", "zero points"]
const BOT_KEYS: Array[String] = ["william", "emily", "james"]
## The set the owner chose, as counted in docs/content-bill.md.
const AUTHORED: Dictionary[String, Array] = {
	"william":
	[
		"reason_create_void",
		"reason_shorten_suit",
		"reason_pass_short_suit",
		"reason_discard_queen",
		"reason_preserve_low",
		"reason_pass_danger",
		"reason_take_safe_trick",
		"reason_discard_high",
		"cue_lead_change",
	],
	"emily":
	[
		"reason_safe_low_lead",
		"reason_flush_queen",
		"reason_avoid_shown_void",
		"reason_create_void",
		"reason_discard_queen",
		"reason_shed_high_spade",
		"reason_take_safe_trick",
		"reason_preserve_low",
		"cue_lead_change",
	],
	"james":
	[
		"reason_duck_under",
		"reason_discard_queen",
		"reason_take_safe_trick",
		"reason_keep_queen",
		"cue_lead_change",
	],
}
const SLOTS: Array[String] = [
	"card",
	"Card",
	"suit",
	"a_suit",
	"led",
	"winning",
	"Winning",
	"count",
	"seat",
	"Seat",
	"seat_has",
	"shown",
	"margin"
]
## Words that judge a play. Only a praise line may hold one.
const JUDGMENTS: Array[String] = [
	"good", "best", "clever", "well done", "nicely", "nice", "smart", "sharp", "great", "right"
]
const BAD_GRAMMAR: Array[String] = [
	" a ace", " a eight", "You has", "you has", " 1 points", " a hearts", " a clubs", "  "
]

var _lines: CharacterLines = CharacterLines.new()


func test_the_file_holds_exactly_the_chosen_32_lines() -> void:
	var expected: Array[String] = []
	for bot: String in AUTHORED:
		for key: String in AUTHORED[bot]:
			expected.append("%s_%s" % [key, bot])
		for variation: int in range(1, 4):
			expected.append("%s_%s" % [LessonLine.praise_key(variation), bot])
	assert_int(expected.size()).is_equal(32)
	assert_array(Array(_lines.cues())).contains_exactly_in_any_order(expected)


func test_every_authored_key_is_one_the_planner_can_ask_for() -> void:
	var planned: Array[String] = _planner_keys()
	for cue: String in _lines.cues():
		var bot: String = cue.get_slice("_", cue.get_slice_count("_") - 1)
		assert_array(BOT_KEYS).override_failure_message("%s names no bot" % cue).contains([bot])
		var key: String = cue.trim_suffix("_%s" % bot)
		assert_array(planned).override_failure_message("%s is no planner key" % cue).contains([key])


func test_every_slot_is_a_known_slot() -> void:
	for cue: String in _lines.cues():
		for slot: String in _lines.slots_used(cue):
			(
				assert_array(SLOTS)
				. override_failure_message("%s uses the unknown slot %s" % [cue, slot])
				. contains([slot])
			)


func test_slots_are_read_from_the_file() -> void:
	assert_array(Array(_lines.slots_used("reason_create_void_william"))).contains_exactly(
		["a_suit", "suit"]
	)
	assert_array(Array(_lines.slots_used("reason_avoid_shown_void_emily"))).contains_exactly(
		["Seat", "shown", "a_suit", "seat_has", "suit"]
	)
	assert_array(Array(_lines.slots_used("praise_standout_1_james"))).is_empty()


func test_each_line_resolves_wherever_it_comes_up_in_seeded_matches() -> void:
	var heard: Dictionary[String, int] = {}
	var texts: Dictionary[String, String] = {}
	for seed_value: int in range(SAMPLE_MATCHES):
		for line: LessonLine in _lines_of_a_match(seed_value):
			var cue: String = CharacterLines.cue_name(line.key, line.speaker)
			if not _lines.cues().has(cue):
				continue
			var label: String = "%s in the match of seed %d" % [cue, seed_value]
			# Never a fallback for want of a slot.
			assert_str(_lines.cue_for(line)).override_failure_message(label).is_equal(cue)
			var given: Dictionary[String, String] = CharacterLines.slots(line)
			for slot: String in _lines.slots_used(cue):
				(
					assert_bool(given.has(slot) and not given[slot].is_empty())
					. override_failure_message("%s: slot %s is empty" % [label, slot])
					. is_true()
				)
			var text: String = await _lines.resolve(line)
			var said: String = "%s: %s" % [label, text]
			assert_bool(text.is_empty()).override_failure_message(said).is_false()
			(
				assert_bool(text.contains("{") or text.contains("}"))
				. override_failure_message(said)
				. is_false()
			)
			for wrong: String in BAD_GRAMMAR:
				assert_bool(text.contains(wrong)).override_failure_message(said).is_false()
			if not line.is_praise():
				for word: String in JUDGMENTS:
					(
						assert_bool(_has_word(text, word))
						. override_failure_message("%s judges a play: %s" % [label, text])
						. is_false()
					)
			heard[cue] = heard.get(cue, 0) + 1
			texts[cue] = text
	for cue: String in _lines.cues():
		(
			assert_int(heard.get(cue, 0))
			. override_failure_message("%s never came up in the sample" % cue)
			. is_greater(0)
		)
	# One of each on record, for whoever reads the test log.
	for cue: String in texts:
		print("%s (%d): %s" % [cue, heard[cue], texts[cue]])


## U6 of the v0.3 review: with every penalty card worth nothing, no
## authored line may speak as if points were at stake. A line may still
## say that a trick costs nothing, which is then true of every trick.
func test_no_line_warns_of_points_when_no_card_costs_any() -> void:
	var heard: Dictionary[String, String] = {}
	for seed_value: int in range(ZERO_POINT_MATCHES):
		for line: LessonLine in _lines_of_a_match(seed_value, true):
			var cue: String = _lines.cue_for(line)
			if cue.is_empty():
				continue
			var text: String = await _lines.resolve(line)
			heard[cue] = text
			var lower: String = text.to_lower()
			var speaks_of_points: bool = false
			for word: String in POINT_WORDS:
				speaks_of_points = speaks_of_points or lower.contains(word)
			if not speaks_of_points:
				continue
			var harmless: bool = false
			for phrase: String in NOTHING_AT_STAKE:
				harmless = harmless or lower.contains(phrase)
			(
				assert_bool(harmless)
				. override_failure_message(
					"%s speaks of points when none are at stake: %s" % [cue, text]
				)
				. is_true()
			)
	# The sample reaches the pass and the play reasons of all three.
	assert_bool(heard.has("reason_pass_danger_william")).is_true()
	assert_bool(heard.size() >= 15).override_failure_message(str(heard.keys())).is_true()
	# Nothing is praised or led by a margin when nothing can be scored.
	for cue: String in heard:
		assert_bool(cue.begins_with("praise_") or cue.begins_with("cue_")).is_false()


func test_grammar_holds_for_every_suit_card_and_seat() -> void:
	# The slots are built by hand here for the values a sample may miss.
	for suit: PlayingCard.Suit in PlayingCard.all_suits():
		for rank: PlayingCard.Rank in [PlayingCard.Rank.EIGHT, PlayingCard.Rank.ACE]:
			var card: PlayingCard = PlayingCard.of(suit, rank)
			var none: Array[PlayingCard] = []
			var line: LessonLine = LessonLine.new(
				LessonLine.REASON_CREATE_VOID, Hearts.Speaker.EMILY, true, none
			)
			line.card = card
			line.decision = (
				PlayDecision
				. new(Hearts.Seat.EMILY, card, Hearts.StrategyReason.CREATE_VOID, none)
				. about_suit(suit)
			)
			var text: String = await _lines.resolve(line)
			assert_str(text).contains("My only %s." % HeartsRuleText.SUIT_SINGULAR[suit])
			assert_str(text).contains("when %s are led." % HeartsRuleText.suit_name(suit))
	for seat: Hearts.Seat in [Hearts.Seat.WILLIAM, Hearts.Seat.LEARNER, Hearts.Seat.JAMES]:
		var shown: PlayingCard = PlayingCard.from_id(&"8H")
		var led: PlayingCard = PlayingCard.from_id(&"6C")
		var support: Array[PlayingCard] = [shown]
		var none: Array[PlayingCard] = []
		var line: LessonLine = LessonLine.new(
			LessonLine.reason_key(Hearts.StrategyReason.AVOID_SHOWN_VOID),
			Hearts.Speaker.EMILY,
			true,
			none
		)
		line.card = led
		line.decision = (
			PlayDecision
			. new(Hearts.Seat.EMILY, led, Hearts.StrategyReason.AVOID_SHOWN_VOID, support)
			. about_seat(seat)
			. about_suit(PlayingCard.Suit.DIAMONDS)
		)
		var text: String = await _lines.resolve(line)
		var who: String = HandText.seat_name(seat)
		var has: String = "you have" if Hearts.is_learner(seat) else "%s has" % who
		assert_str(text).is_equal(
			(
				(
					"%s played the eight of hearts on a diamond lead, so %s no diamonds."
					+ " I lead another suit."
				)
				% [who, has]
			)
		)


func test_a_lead_of_one_point_is_one_point() -> void:
	var none: Array[PlayingCard] = []
	var line: LessonLine = LessonLine.new(
		LessonLine.CUE_LEAD_CHANGE, Hearts.Speaker.EMILY, true, none
	)
	var cue: NarrativeCue = NarrativeCue.scored(
		NarrativeCue.LEAD_CHANGE, &"hearts.match/hand1", Hearts.Seat.EMILY
	)
	line.cues = [cue.with_margins(-3, 1)]
	assert_str(await _lines.resolve(line)).is_equal("I lead by 1 point.")


func test_a_line_nobody_wrote_is_left_to_the_table() -> void:
	var none: Array[PlayingCard] = []
	var card: PlayingCard = PlayingCard.from_id(&"9H")
	# William has no line for discarding a heart.
	var line: LessonLine = LessonLine.new(
		LessonLine.reason_key(Hearts.StrategyReason.DISCARD_HEART),
		Hearts.Speaker.WILLIAM,
		true,
		none
	)
	line.card = card
	line.decision = PlayDecision.new(
		Hearts.Seat.WILLIAM, card, Hearts.StrategyReason.DISCARD_HEART, none
	)
	assert_str(_lines.cue_for(line)).is_empty()
	assert_str(await _lines.resolve(line)).is_empty()
	# The table has no character line at all.
	var table: LessonLine = LessonLine.new(
		LessonLine.CUE_LEAD_CHANGE, Hearts.Speaker.TABLE, true, none
	)
	assert_str(_lines.cue_for(table)).is_empty()


func test_a_cue_whose_slot_the_line_lacks_is_not_used() -> void:
	var none: Array[PlayingCard] = []
	# A lead-change line with no cue attached has no margin to print.
	var line: LessonLine = LessonLine.new(
		LessonLine.CUE_LEAD_CHANGE, Hearts.Speaker.JAMES, true, none
	)
	assert_str(_lines.cue_for(line)).is_empty()
	assert_str(await _lines.resolve(line)).is_empty()


## Every line a talking four-hand match sends its presenter, with the
## learner's seat played by the casual stand-in of the same setup. The
## praise turn starts at a different bot and variation in each match, so
## the nine praise lines all come up.
func _lines_of_a_match(seed_value: int, free: bool = false) -> Array[LessonLine]:
	var harness: HandHarness = HandHarness.started(_setup(seed_value, free))
	var script: Array[HandAction] = StandoutScript.learner_actions(
		StandoutScript.headless(_setup(seed_value, free))
	)
	StandoutScript.follow(harness, script)
	assert_int(harness.results.size()).is_equal(1)
	return harness.lines.lines


## [param free] makes every heart and the queen of spades cost nothing.
func _setup(seed_value: int, free: bool = false) -> HandSetup:
	var setup: HandSetup = TeachingTestSupport.setup(
		seed_value, Hearts.Visibility.OPEN, Commentary.Level.FULL, MatchLength.fixed_hands(HANDS)
	)
	if free:
		setup.ruleset.heart_points = 0
		setup.ruleset.queen_of_spades_points = 0
	var turn: int = seed_value % 9
	@warning_ignore("integer_division")
	var said: int = turn / 3
	setup.praise_count = turn
	setup.praise_last = [said, said, said]
	return setup


## The keys a bot can be asked to say: a reason the catalogue voices, a
## reaction to the score, or a variation of praise.
func _planner_keys() -> Array[String]:
	var keys: Array[String] = []
	for entry: ReasonEntry in ReasonCatalogue.entries():
		if entry.is_strategy() and entry.voice != ReasonEntry.Voice.SILENT:
			keys.append(String(entry.key))
	for kind: StringName in [
		NarrativeCue.MOON_SHOT,
		NarrativeCue.LEAD_CHANGE,
		NarrativeCue.MAJOR_REVERSAL,
		NarrativeCue.COMEBACK_WIN
	]:
		keys.append(String(LessonLine.cue_key(kind)))
	for variation: int in range(1, PraiseVoices.MAX_VARIANTS + 1):
		keys.append(String(LessonLine.praise_key(variation)))
	return keys


func _has_word(text: String, word: String) -> bool:
	var pattern: RegEx = RegEx.create_from_string("(?i)\\b%s\\b" % word)
	return pattern.search(text) != null
