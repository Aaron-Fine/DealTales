# SPDX-License-Identifier: MPL-2.0
class_name StandoutScript
extends RefCounted
## Matches in which the learner's seat earns a standout verdict, and a way
## to play them through a session. The learner's cards are the ones the
## casual stand-in plays in a headless run of the same setup, so the bots
## answer the same way in both. Expected results never live here.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER
## One hand. The learner discards the queen of spades in trick 9.
const QUEEN_DISCARD: int = 19
## One hand. Two standouts: three hearts ducked in trick 5 and the queen
## ducked in trick 7.
const TWO_IN_A_HAND: int = 220
## Three hands. The queen is discarded in hand 1 and again in hand 2.
const TWO_HANDS: int = 234
const GUARD: int = 5000


static func setup(
	seed_value: int,
	visibility: Hearts.Visibility,
	level: Commentary.Level = Commentary.Level.FULL,
	hands: int = 1
) -> HandSetup:
	var length: MatchLength = MatchLength.one_hand()
	if hands > 1:
		length = MatchLength.fixed_hands(hands)
	return TeachingTestSupport.setup(seed_value, visibility, level, length)


## The learner's passes and plays of a headless run, oldest first.
static func learner_actions(result: MatchResult) -> Array[HandAction]:
	var actions: Array[HandAction] = []
	for record: HandRecord in result.hands:
		for action: HandAction in record.actions:
			if action.seat == LEARNER:
				actions.append(action)
	return actions


static func headless(match_setup: HandSetup) -> MatchResult:
	return HeartsRunner.new().run(match_setup)


## Answers one animation or line, or takes the learner's next scripted
## action off [param todo]. Returns false when nothing more can be done.
static func step(harness: HandHarness, todo: Array[HandAction]) -> bool:
	if harness.step():
		return true
	if todo.is_empty():
		return false
	match harness.phase():
		HandObservation.Phase.PASS_INPUT:
			var passed: HandAction = todo.pop_front()
			harness.table.choose_pass(HandTestSupport.ids(passed.cards))
		HandObservation.Phase.LEARNER_INPUT:
			var card: HandAction = todo.pop_front()
			harness.table.choose(String(card.cards[0].id))
		_:
			return false
	return true


## Plays on until the match ends or the script runs out.
static func follow(harness: HandHarness, todo: Array[HandAction]) -> MatchResult:
	var guard: int = 0
	while guard < GUARD and step(harness, todo):
		guard += 1
	return harness.results.back() if not harness.results.is_empty() else null


## Plays on until a praise line is up. Returns false when none came.
static func follow_to_praise(harness: HandHarness, todo: Array[HandAction]) -> bool:
	var guard: int = 0
	while guard < GUARD:
		guard += 1
		if harness.lines.current != null and harness.lines.current.is_praise():
			return true
		if not step(harness, todo):
			return false
	return false


## A session started on the setup and played to its end by the script of
## the same setup's headless run.
static func played(
	seed_value: int,
	visibility: Hearts.Visibility,
	level: Commentary.Level = Commentary.Level.FULL,
	hands: int = 1
) -> HandHarness:
	var script: Array[HandAction] = learner_actions(
		headless(setup(seed_value, visibility, level, hands))
	)
	var harness: HandHarness = HandHarness.started(setup(seed_value, visibility, level, hands))
	follow(harness, script)
	return harness


static func praise_lines(harness: HandHarness) -> Array[LessonLine]:
	var found: Array[LessonLine] = []
	for line: LessonLine in harness.lines.lines:
		if line.is_praise():
			found.append(line)
	return found


static func standouts(result: MatchResult) -> Array[NarrativeCue]:
	return result.cues_of(NarrativeCue.STANDOUT_PLAY)
