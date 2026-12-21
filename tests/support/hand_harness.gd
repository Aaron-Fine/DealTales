# SPDX-License-Identifier: MPL-2.0
class_name HandHarness
extends RefCounted
## One [HandSession] wired to fake ports, with helpers that answer the way
## a patient learner would. Assertions stay in the tests.

const GUARD: int = 5000

var table: FakeHandTableView = FakeHandTableView.new()
var lines: FakeLinePresenter = FakeLinePresenter.new()
var session: HandSession
var results: Array[MatchResult] = []
## Everything the session sent to either port, in order.
var audience: AudienceLog = AudienceLog.new()
var setup: SetupReport
## Every beat the session released to the host, in order.
var beats: Array[CueBeat] = []
## Every snapshot the session handed the host, in order.
var boundaries: Array[HandBoundary] = []
## Runs once inside the next beat, the way a host might restart from it.
var on_beat: Callable


func _init() -> void:
	lines.play_clock = table
	table.audience_log = audience
	lines.audience_log = audience
	session = HandSession.new(table, lines)
	session.finished.connect(_on_finished)
	session.cues_released.connect(_on_beat)
	session.hand_completed.connect(_on_hand_completed)


static func started(hand_setup: HandSetup) -> HandHarness:
	var harness: HandHarness = HandHarness.new()
	harness.setup = harness.session.start(hand_setup)
	return harness


func phase() -> HandObservation.Phase:
	return session.observe().phase


func digest() -> String:
	return session.state_digest()


## Answers one pending animation or line. Returns false when the session
## waits for the learner or has finished.
func step() -> bool:
	match phase():
		HandObservation.Phase.PASS_ANIMATING:
			table.finish_pass()
		HandObservation.Phase.ANIMATING:
			table.finish_animation()
		HandObservation.Phase.COLLECTING:
			table.finish_collect()
		HandObservation.Phase.HAND_RESULT_LINE, HandObservation.Phase.TEACHING_LINE:
			lines.advance()
		_:
			return false
	return true


## Answers animations and lines until the learner must act or play ends.
func run() -> void:
	var guard: int = 0
	while step() and guard < GUARD:
		guard += 1


## Answers animations and lines until a line with the given key is up.
## Returns false when the learner must act or play ends first.
func run_to_line(key: StringName) -> bool:
	var guard: int = 0
	while guard < GUARD:
		guard += 1
		if lines.current != null and lines.current.key == key:
			return true
		if not step():
			return false
	return false


## Answers animations until the given phase. Stops at learner input too.
func run_until(wanted: HandObservation.Phase) -> bool:
	var guard: int = 0
	while phase() != wanted and guard < GUARD:
		if not step():
			return false
		guard += 1
	return phase() == wanted


## The learner's simplest action: pass the first three cards offered, or
## play the first legal card.
func act() -> bool:
	audience.note("observe", [session.observe()])
	match phase():
		HandObservation.Phase.PASS_INPUT:
			var offered: Array[PlayingCard] = table.pass_request.cards.slice(
				0, table.pass_request.count
			)
			table.choose_pass(HandTestSupport.ids(offered))
		HandObservation.Phase.LEARNER_INPUT:
			table.choose(table.legal_ids()[0])
		_:
			return false
	return true


## Runs until the learner must act.
func to_learner() -> void:
	run()


## Plays until the match ends. Returns the result, or null if it did not.
func play_out() -> MatchResult:
	var guard: int = 0
	while phase() != HandObservation.Phase.FINISHED and guard < GUARD:
		guard += 1
		run()
		if phase() == HandObservation.Phase.FINISHED or not act():
			break
	return results.back() if not results.is_empty() else null


## Plays until the current hand's score line is on screen.
func play_to_score() -> void:
	var guard: int = 0
	while phase() != HandObservation.Phase.HAND_RESULT_LINE and guard < GUARD:
		guard += 1
		if not run_until(HandObservation.Phase.HAND_RESULT_LINE) and not act():
			return


func played_ids() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for play: TrickPlay in table.animations:
		parts.append(str(play))
	return " ".join(parts)


func _on_finished(result: MatchResult) -> void:
	results.append(result)


func _on_beat(beat: CueBeat) -> void:
	beats.append(beat)
	if on_beat.is_valid():
		var hook: Callable = on_beat
		on_beat = Callable()
		hook.call()


func _on_hand_completed(boundary: HandBoundary) -> void:
	boundaries.append(boundary)
