# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## What the learner is told about the pass: this hand's direction, that it
## changes, and a hand that has none. M11 of the headless review.

const RULES: Commentary.Level = Commentary.Level.RULES
const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN

var _memory: TeachingMemory


func before_test() -> void:
	_memory = TeachingMemory.knowing([TeachingConcept.OBJECTIVE])


func _context(ruleset: HeartsRuleset = null) -> TeachingContext:
	var source: HeartsRuleset = ruleset if ruleset != null else HandTestSupport.standard_ruleset()
	return TeachingContext.new(RULES, OPEN, HeartsSetup.snapshot_of(source), _memory)


func _view(hand_number: int) -> TableSnapshot:
	var state: HeartsState = HandTestSupport.state(
		["2C QS KH", "3C 4C 5H", "5C 6C 8H", "7C 8C 2H"], Hearts.Seat.WILLIAM, false, true
	)
	var totals: Array[int] = [0, 0, 0, 0]
	return TableSnapshot.audience_view(state, OPEN, hand_number, totals, true)


func _start(hand_number: int, ruleset: HeartsRuleset = null) -> Array[TeachingRequest]:
	var context: TeachingContext = _context(ruleset)
	var direction: Hearts.PassDirection = HeartsRules.new(context.rules).pass_direction(hand_number)
	return TeachingPlanner.hand_start(context, _view(hand_number), direction)


func test_m11_the_explanation_names_this_hand_and_the_hands_that_follow() -> void:
	var first: Array[TeachingRequest] = _start(1)
	assert_int(first.size()).is_equal(1)
	(
		assert_str(first[0].line.rule_text)
		. is_equal(
			(
				"First, give three cards to James. High cards take tricks, so most people give those away."
				+ " You choose before you see what you get."
				+ " The direction changes from hand to hand: the next hand passes to the right,"
				+ " the one after it passes across the table and the one after that has no pass."
			)
		)
	)
	# A match that starts at its third hand, or was resumed there.
	var third: Array[TeachingRequest] = _start(3)
	assert_str(third[0].line.rule_text).contains("give three cards to William.")
	assert_str(third[0].line.rule_text).contains(
		(
			"the next hand has no pass, the one after it passes to the left"
			+ " and the one after that passes to the right."
		)
	)


func test_m11_a_pass_that_never_changes_is_not_said_to_change() -> void:
	var always: HeartsRuleset = HandTestSupport.ruleset_with(
		&"pass_cycle", HeartsPolicies.PassCycle.ALWAYS_LEFT
	)
	var requests: Array[TeachingRequest] = _start(2, always)
	(
		assert_str(requests[0].line.rule_text)
		. is_equal(
			(
				"First, give three cards to James. High cards take tricks, so most people give those away."
				+ " You choose before you see what you get."
			)
		)
	)


func test_m11_a_hand_with_no_pass_says_so_once() -> void:
	# Passing has been explained. The fourth hand has none.
	_memory.introduce(TeachingConcept.PASSING)
	var requests: Array[TeachingRequest] = _start(4)
	assert_int(requests.size()).is_equal(1)
	var line: LessonLine = requests[0].line
	assert_str(String(line.key)).is_equal("note_no_pass")
	assert_int(line.speaker).is_equal(Hearts.Speaker.TABLE)
	assert_str(line.rule_text).is_equal(
		"Nobody passes cards this hand. The next hand passes to the left."
	)
	assert_array(requests[0].concepts).is_empty()
	# Delivered, it is not said again when the same hand is dealt again.
	_memory.note(requests[0])
	_memory.begin_hand()
	assert_array(_start(4)).is_empty()
	# The next hold, four hands on, says it again.
	assert_int(_start(8).size()).is_equal(1)
	# A passing hand needs no such line: its prompt names the direction.
	assert_array(_start(5)).is_empty()
	assert_array(_start(6)).is_empty()


func test_m11_a_first_hand_with_no_pass_is_told_and_the_pass_explained_later() -> void:
	var held: Array[TeachingRequest] = _start(4)
	assert_str(String(held[0].line.key)).is_equal("note_no_pass")
	assert_bool(_memory.knows(TeachingConcept.PASSING)).is_false()
	var next: Array[TeachingRequest] = _start(5)
	assert_str(String(next[0].line.key)).is_equal("explain_passing")
	# A match in which nobody ever passes has nothing to say.
	var none: HeartsRuleset = HandTestSupport.ruleset_with(
		&"pass_cycle", HeartsPolicies.PassCycle.NONE
	)
	assert_array(_start(1, none)).is_empty()
	# Nothing at all with commentary off or while the learner hurries.
	var off: TeachingContext = TeachingContext.new(
		Commentary.Level.OFF,
		OPEN,
		HeartsSetup.snapshot_of(HandTestSupport.standard_ruleset()),
		_memory
	)
	assert_array(TeachingPlanner.hand_start(off, _view(4), Hearts.PassDirection.HOLD)).is_empty()


func test_m11_a_match_tells_the_hold_hand_once_and_not_again_on_restart() -> void:
	var setup: HandSetup = TeachingTestSupport.setup(3, OPEN, RULES, MatchLength.fixed_hands(2))
	setup.first_hand_number = 4
	var harness: HandHarness = HandHarness.started(setup)
	assert_str(String(harness.lines.current.key)).is_equal("intro_objective")
	harness.lines.advance()
	assert_str(String(harness.lines.current.key)).is_equal("note_no_pass")
	harness.lines.advance()
	harness.run()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.LEARNER_INPUT)
	harness.session.restart()
	harness.run()
	assert_int(harness.lines.count(&"note_no_pass")).is_equal(1)
	assert_object(harness.play_out()).is_not_null()
	assert_int(harness.lines.count(LessonLine.EXPLAIN_PASSING)).is_equal(1)
