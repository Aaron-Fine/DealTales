# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The planner's praise as a pure question: given a level, what was said
## before and one trick's cues, is a praise line due, from whom and in
## which variation. N01: nothing but the judge's verdict earns one.

const EMILY: Hearts.Seat = Hearts.Seat.EMILY
const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const CONCEALED: Hearts.Visibility = Hearts.Visibility.CONCEALED
const OFF: Commentary.Level = Commentary.Level.OFF
const RULES: Commentary.Level = Commentary.Level.RULES
const FULL: Commentary.Level = Commentary.Level.FULL

var _memory: TeachingMemory


func before_test() -> void:
	_memory = TeachingMemory.new()


func _context(level: Commentary.Level, visibility: Hearts.Visibility) -> TeachingContext:
	return TeachingContext.new(
		level, visibility, HeartsSetup.snapshot_of(HandTestSupport.standard_ruleset()), _memory
	)


func _keys(requests: Array[TeachingRequest]) -> Array[String]:
	var keys: Array[String] = []
	for request: TeachingRequest in requests:
		keys.append(String(request.line.key))
	return keys


## A beat that holds a fresh standout of the learner's: the queen ducked
## under Emily's jack by the seat that plays last.
func _standout_beat(fresh: bool = true, seat: Hearts.Seat = Hearts.Seat.LEARNER) -> CueBeat:
	var seen: SeatObservation = ProfileFixture.observation(
		seat,
		"5C KC 4S 8H",
		["W:2C E:TC L:AC J:6C", "L:3D J:KD W:2H E:4D", "J:5D W:3H E:AD L:6D"],
		"J:9C W:QS E:JC" if seat == Hearts.Seat.LEARNER else "L:9C J:QS W:JC"
	)
	var rules: HeartsRulesSnapshot = HeartsSetup.snapshot_of(HandTestSupport.standard_ruleset())
	var verdict: StandoutVerdict = StandoutJudge.judge(seen, PlayingCard.from_id(&"5C"), rules, 3)
	var cue: NarrativeCue = NarrativeCue.standout_play(&"hearts.match/hand1/trick4", verdict, true)
	var cues: Array[NarrativeCue] = [cue]
	var none: Array[NarrativeCue] = []
	return CueBeat.new(cues, cues if fresh else none)


## Plans praise for one standout, delivers it and returns "speaker key".
func _praised(context: TeachingContext) -> String:
	var requests: Array[TeachingRequest] = TeachingPlanner.after_trick(context, _standout_beat())
	if requests.is_empty():
		return "nobody"
	assert_int(requests.size()).is_equal(1)
	assert_int(requests[0].kind).is_equal(TeachingRequest.Kind.PRAISE)
	_memory.note(requests[0])
	var line: LessonLine = requests[0].line
	return "%s %d" % [Hearts.speaker_key(line.speaker), line.variant]


func test_praise_is_planned_only_at_full_and_only_for_a_fresh_standout() -> void:
	for level: Commentary.Level in [OFF, RULES]:
		for visibility: Hearts.Visibility in [OPEN, CONCEALED]:
			var silent: TeachingContext = _context(level, visibility)
			assert_array(TeachingPlanner.after_trick(silent, _standout_beat())).is_empty()
	var context: TeachingContext = _context(FULL, OPEN)
	assert_array(TeachingPlanner.after_trick(context, null)).is_empty()
	# Told again after a restart or a resume: no praise.
	assert_array(TeachingPlanner.after_trick(context, _standout_beat(false))).is_empty()
	# The learner hurries: nothing is planned.
	context.quiet = true
	assert_array(TeachingPlanner.after_trick(context, _standout_beat())).is_empty()
	context.quiet = false
	# A beat with no judgment in it earns nothing, whatever happened.
	var queen: Array[NarrativeCue] = [
		NarrativeCue.new(NarrativeCue.QUEEN_TAKEN, &"hearts.match/hand1/trick4", EMILY, 13)
	]
	assert_array(TeachingPlanner.after_trick(context, CueBeat.new(queen, queen))).is_empty()
	# A bot is never praised, even if a cue about one were handed in.
	assert_array(TeachingPlanner.after_trick(context, _standout_beat(true, EMILY))).is_empty()
	assert_array(_keys(TeachingPlanner.after_trick(context, _standout_beat()))).is_equal(
		["praise_standout_1"]
	)
	# Planning changes nothing: asked again, the answer is the same.
	assert_array(_keys(TeachingPlanner.after_trick(context, _standout_beat()))).is_equal(
		["praise_standout_1"]
	)
	assert_int(_memory.praise_count()).is_equal(0)


func test_the_praise_line_carries_the_verdict_and_no_concept() -> void:
	var request: TeachingRequest = (
		TeachingPlanner.after_trick(_context(FULL, OPEN), _standout_beat())[0]
	)
	var line: LessonLine = request.line
	assert_array(request.concepts).is_empty()
	assert_str(request.said_key).is_empty()
	assert_int(line.speaker).is_equal(Hearts.Speaker.WILLIAM)
	assert_bool(line.awaits_advance).is_true()
	assert_bool(line.is_praise()).is_true()
	assert_str(String(line.standout.case_key())).is_equal("duck_under")
	assert_str(String(line.card.id)).is_equal("5C")
	assert_str(HandTestSupport.ids(line.cards)).is_equal("KC")
	assert_str(line.rule_text).is_equal(
		(
			"You played the five of clubs under the jack of clubs. The king of clubs"
			+ " would have taken the trick and the 13 points already in it."
		)
	)
	# Concealed: the same praise, nothing raised and no held card named.
	var hidden: LessonLine = (
		TeachingPlanner.after_trick(_context(FULL, CONCEALED), _standout_beat())[0].line
	)
	assert_str(String(hidden.key)).is_equal(String(line.key))
	assert_array(hidden.cards).is_empty()
	assert_str(hidden.rule_text).is_equal(
		(
			"You played the five of clubs under the jack of clubs. A higher club in your"
			+ " hand would have taken the trick and the 13 points already in it."
		)
	)


func test_the_bots_take_turns_and_none_repeats_its_last_variation() -> void:
	var context: TeachingContext = _context(FULL, OPEN)
	var said: Array[String] = []
	for _hand: int in range(10):
		_memory.begin_hand()
		_memory.next_hand()
		said.append(_praised(context))
	(
		assert_array(said)
		. is_equal(
			[
				"william 1",
				"emily 1",
				"james 1",
				"william 2",
				"emily 2",
				"james 2",
				"william 3",
				"emily 3",
				"james 3",
				"william 1",
			]
		)
	)
	assert_int(_memory.praise_count()).is_equal(10)
	assert_array(_memory.praise_last()).is_equal([1, 3, 3])


func test_the_number_of_variations_is_data_per_speaker() -> void:
	var context: TeachingContext = _context(FULL, OPEN)
	context.voices = PraiseVoices.of([2, 0, 4])
	var said: Array[String] = []
	var last: Dictionary[String, String] = {}
	for _hand: int in range(12):
		_memory.begin_hand()
		_memory.next_hand()
		var line: String = _praised(context)
		var speaker: String = line.get_slice(" ", 0)
		# Never the variation the same bot said last time.
		assert_str(line).is_not_equal(last.get(speaker, ""))
		last[speaker] = line
		said.append(line)
	(
		assert_array(said.slice(0, 9))
		. is_equal(
			[
				"william 1",
				"james 1",
				"william 2",
				"james 2",
				"william 1",
				"james 3",
				"william 2",
				"james 4",
				"william 1",
			]
		)
	)
	assert_array(said).not_contains(["emily 1"])
	# No bot with a variation: nobody praises.
	context.voices = PraiseVoices.of([0, 0, 0])
	_memory.begin_hand()
	_memory.next_hand()
	assert_str(_praised(context)).is_equal("nobody")


func test_a_hand_gets_the_configured_number_of_praise_lines() -> void:
	var context: TeachingContext = _context(FULL, OPEN)
	_memory.begin_hand()
	_memory.next_hand()
	assert_str(_praised(context)).is_equal("william 1")
	assert_str(_praised(context)).is_equal("nobody")
	assert_int(_memory.praise_in_hand()).is_equal(1)
	_memory.begin_hand()
	_memory.next_hand()
	assert_str(_praised(context)).is_equal("emily 1")
	context.voices = PraiseVoices.of([3, 3, 3], 3)
	assert_str(_praised(context)).is_equal("james 1")
	assert_str(_praised(context)).is_equal("william 2")
	assert_str(_praised(context)).is_equal("nobody")
	context.voices = PraiseVoices.of([3, 3, 3], 0)
	_memory.begin_hand()
	_memory.next_hand()
	assert_str(_praised(context)).is_equal("nobody")


func test_praise_taken_up_from_a_snapshot_goes_on_where_it_stopped() -> void:
	_memory = TeachingMemory.new().with_praise(4, [2, 1, 1])
	var context: TeachingContext = _context(FULL, CONCEALED)
	assert_str(_praised(context)).is_equal("emily 2")
	_memory.begin_hand()
	_memory.next_hand()
	assert_str(_praised(context)).is_equal("james 2")
	assert_array(_memory.praise_last()).is_equal([2, 2, 2])


func test_the_fallback_states_each_case_without_an_adjective() -> void:
	var rules: HeartsRulesSnapshot = HeartsSetup.snapshot_of(HandTestSupport.standard_ruleset())
	var settled: Array[String] = [
		"W:2C E:TC L:AC J:6C", "L:3D J:KD W:2H E:4D", "J:5D W:3H E:AD L:6D"
	]
	var void_seat: SeatObservation = ProfileFixture.observation(
		Hearts.Seat.LEARNER, "QS 4S 7C", settled, "W:9D E:TD"
	)
	var queen: PlayingCard = PlayingCard.from_id(&"QS")
	var discard: StandoutVerdict = StandoutJudge.judge(void_seat, queen, rules, 3)
	assert_str(HeartsReasonText.standout_text(discard, true)).is_equal(
		(
			"You had no diamonds and discarded the queen of spades. A discard cannot"
			+ " win the trick, so its 13 points went to another seat."
		)
	)
	assert_str(HeartsReasonText.standout_text(discard, false)).is_equal(
		HeartsReasonText.standout_text(discard, true)
	)
	var follower: SeatObservation = ProfileFixture.observation(
		Hearts.Seat.LEARNER, "QS 5S 2D", settled, "E:KS"
	)
	var under: StandoutVerdict = StandoutJudge.judge(follower, queen, rules, 3)
	assert_str(HeartsReasonText.standout_text(under, false)).is_equal(
		(
			"You played the queen of spades under the king of spades. The higher spade"
			+ " was winning, so your card and its 13 points went to another seat."
		)
	)
	# A play that is no standout has no such text.
	var forced: StandoutVerdict = StandoutJudge.judge(
		follower, PlayingCard.from_id(&"2D"), rules, 3
	)
	assert_str(HeartsReasonText.standout_text(forced, true)).is_empty()
