# SPDX-License-Identifier: MPL-2.0
class_name LessonHarness
extends RefCounted
## One session wired to fake ports, with helpers that answer the way a
## patient learner would. Assertions stay in the tests.

var table: FakeTableView = FakeTableView.new()
var lines: FakeLinePresenter = FakeLinePresenter.new()
var session: LessonSession
var results: Array[LessonResult] = []
var setup: SetupReport


func _init() -> void:
	session = LessonSession.new(table, lines)
	session.finished.connect(_on_finished)


static func started(fixture: HeartsFixture = null) -> LessonHarness:
	var harness: LessonHarness = LessonHarness.new()
	harness.start(fixture if fixture != null else LessonTestSupport.load_fixture())
	return harness


## A started lesson with the objective already read, at William's turn.
static func at_first_turn(fixture: HeartsFixture = null) -> LessonHarness:
	var harness: LessonHarness = started(fixture)
	if harness.phase() == LessonObservation.Phase.INTRO_LINE:
		harness.lines.advance()
	return harness


func start(fixture: HeartsFixture) -> SetupReport:
	setup = session.start(fixture)
	return setup


func phase() -> LessonObservation.Phase:
	return session.observe().phase


## Answers one pending line or animation. Returns false when the session
## waits for the learner or has finished.
func step() -> bool:
	match phase():
		LessonObservation.Phase.NPC_LINE, LessonObservation.Phase.RESULT_LINE:
			lines.advance()
			return true
		LessonObservation.Phase.INTRO_LINE:
			lines.advance()
			return true
		LessonObservation.Phase.ANIMATING:
			table.finish_animation()
			return true
		_:
			return false


## Advances lines and animations until the learner must act or play ends.
func run() -> void:
	var guard: int = 0
	while step() and guard < 100:
		guard += 1


## Runs until the given line key is on screen. Returns false if play
## stopped first.
func run_until_line(key: StringName) -> bool:
	var guard: int = 0
	while guard < 100:
		if lines.current != null and lines.current.key == key:
			return true
		if not step():
			return false
		guard += 1
	return false


func play(card_id: String) -> void:
	table.choose(card_id)


## Plays the whole lesson with the given learner card.
func play_through(card_id: String) -> LessonResult:
	run()
	play(card_id)
	run()
	return results.back() if not results.is_empty() else null


func played_ids() -> Array[String]:
	return LessonTestSupport.play_ids(table.animations)


func _on_finished(result: LessonResult) -> void:
	results.append(result)
