# SPDX-License-Identifier: MPL-2.0
class_name LessonSession
extends RefCounted
## Runs one teaching trick. The single owner of turn order, cards and score.
##
## A host creates a session with its two ports, calls [method start] with a
## fixture and waits for [signal finished]. The session validates the
## fixture once and keeps its own copy, so later edits to the resource do
## not reach a running lesson. It holds no global state. Two sessions share
## nothing.
##
## Every request that expects an answer carries a step ID. Step IDs only
## grow, also across [method restart], and each port remembers the highest
## one it has seen, so a later session on the same ports starts above every
## ID an earlier session used. An answer is accepted once, and only when it
## carries the current step ID in the phase that asked for it. Everything
## else is ignored, which makes skipped lines, double clicks, callbacks left
## over from before a restart and callbacks meant for an earlier session
## harmless.
##
## A port may call back, restart or close the session from inside any
## request. The session takes a new step ID before it calls out and checks
## after each call that the step is still current. If it is not, the
## interrupted work stops and the newer run stands.
##
## Before the first turn the table states the objective, for a fixture
## that lists [constant LessonLine.CONCEPT_OBJECTIVE]. It is a step like any
## other. A concept the learner has advanced past is not explained again in
## this session, so a restart goes straight to the first turn. A new session
## explains it again.
##
## One NPC turn: select once, lock input, raise the evidence, present the
## line, wait for advance, clear, commit once, animate. The learner's turn:
## present the prompt, enable input, refuse illegal picks without changing
## anything, commit the first legal pick. After four plays: settle, emit at
## most one cue, present one result line, then clear the trick and finish.

## Play ended. Emitted once per run, after the learner advances past the
## result line.
signal finished(result: LessonResult)

var _table: TableView
var _lines: LinePresenter
var _rules: HeartsRules
var _initial: HeartsState
var _state: HeartsState
var _phase: LessonObservation.Phase = LessonObservation.Phase.IDLE
var _step_id: int = 0
var _decision: PlayDecision
var _pending_lines: Array[LessonLine] = []
var _current_line: LessonLine
var _highlights: Array[PlayingCard] = []
var _options: Array[RuleResult] = []
var _input_enabled: bool = false
var _table_trick: Array[TrickPlay] = []
var _cues: Array[NarrativeCue] = []
var _refusal_count: int = 0
var _pending_result: LessonResult
var _result: LessonResult
var _view: TableSnapshot
var _concepts: Array[StringName] = []
## Concepts the learner has advanced past in this session.
var _introduced: Array[StringName] = []


func _init(table: TableView, lines: LinePresenter) -> void:
	_table = table
	_lines = lines
	_step_id = maxi(_table.highest_step_id(), _lines.highest_step_id())
	_table.card_chosen.connect(_on_card_chosen)
	_table.play_animated.connect(_on_play_animated)
	_lines.advanced.connect(_on_advanced)


## Validates the fixture and its ruleset, then begins play. When the report
## is not ok, nothing was shown and no port was called.
func start(fixture: HeartsFixture) -> SetupReport:
	var report: SetupReport = HeartsSetup.validate(fixture)
	if _phase == LessonObservation.Phase.CLOSED or not report.is_ok():
		return report
	var had_run: bool = _initial != null
	_rules = HeartsRules.new(report.rules)
	_initial = report.initial_state.duplicate_state()
	_concepts = report.concept_ids
	_begin_run(had_run)
	return report


## Starts again from the fixture as it was validated. Outstanding callbacks
## become stale. Scores and the cue ledger start empty.
func restart() -> void:
	if _initial == null or _phase == LessonObservation.Phase.CLOSED:
		return
	_begin_run(true)


## Ends the session and lets go of the ports. Nothing is emitted. A closed
## session ignores every later call and callback.
func close() -> void:
	if _phase == LessonObservation.Phase.CLOSED:
		return
	var was_started: bool = _initial != null
	var step_id: int = _take_step(LessonObservation.Phase.CLOSED)
	if not _is_current(step_id):
		return
	_table.card_chosen.disconnect(_on_card_chosen)
	_table.play_animated.disconnect(_on_play_animated)
	_lines.advanced.disconnect(_on_advanced)
	_current_line = null
	_highlights.clear()
	_input_enabled = false
	if was_started:
		_release_presentation(step_id)


## The result of the finished run, or null while a run is in progress.
func result() -> LessonResult:
	return _result


## A fresh read-only picture of the lesson. Reading it changes nothing.
func observe() -> LessonObservation:
	var observation: LessonObservation = LessonObservation.new()
	observation.phase = _phase
	observation.step_id = _step_id
	if _state == null:
		return observation
	observation.fixture_id = _state.fixture_id
	observation.ruleset_id = _rules.snapshot.ruleset_id
	observation.rules_revision = _rules.snapshot.revision
	observation.heart_points = _rules.snapshot.heart_points
	observation.queen_of_spades_points = _rules.snapshot.queen_of_spades_points
	observation.has_active_seat = _is_deciding() or _phase == LessonObservation.Phase.ANIMATING
	if _is_deciding():
		observation.active_seat = _state.turn
		observation.options = _options.duplicate()
		for option: RuleResult in _options:
			if option.allowed:
				observation.legal_cards.append(option.card)
	elif _phase == LessonObservation.Phase.ANIMATING:
		observation.active_seat = _table_trick[_table_trick.size() - 1].seat
	observation.trick = _table_trick.duplicate()
	if _current_line != null:
		observation.has_line = true
		observation.speaker = _current_line.speaker
		observation.line_key = _current_line.key
	observation.highlights = _highlights.duplicate()
	observation.input_enabled = _input_enabled
	observation.scores = _state.scores()
	for cue: NarrativeCue in _cues:
		observation.cue_ids.append(cue.id)
	observation.cards_in_hands = _state.cards_in_hands()
	observation.cards_captured = _state.cards_captured()
	observation.refusal_count = _refusal_count
	observation.state_fingerprint = _state.fingerprint()
	var hands: Array[CardList] = []
	for seat: Hearts.Seat in Hearts.seats():
		hands.append(CardList.new(_state.hand(seat)))
	observation.set_hands(hands)
	return observation


## Takes a step ID no session has used on either port, makes it current
## and enters the given phase. Whatever was waiting on the old step is now
## stale.
##
## The step and the phase are set before the ports are told, and the ID
## returned is the one taken here. A port that closes or restarts the
## session from inside [method TableView.note_step_id] has then moved the
## session on, and the caller finds its own step stale: every caller checks
## [method _is_current] before it does anything else.
func _take_step(phase: LessonObservation.Phase) -> int:
	var taken: int = maxi(_step_id, maxi(_table.highest_step_id(), _lines.highest_step_id())) + 1
	_step_id = taken
	_phase = phase
	_table.note_step_id(taken)
	if _is_current(taken):
		_lines.note_step_id(taken)
	return taken


## False once a port call has restarted, closed or advanced the session.
func _is_current(step_id: int) -> bool:
	return _step_id == step_id


func _begin_run(release_first: bool) -> void:
	var step_id: int = _take_step(LessonObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	_state = _initial.duplicate_state()
	_decision = null
	_pending_lines.clear()
	_options.clear()
	_table_trick.clear()
	_cues.clear()
	_refusal_count = 0
	_result = null
	_pending_result = null
	_current_line = null
	_highlights.clear()
	_input_enabled = false
	if release_first and not _release_presentation(step_id):
		return
	_view = TableSnapshot.open_view(_state)
	_table.show_table(_view)
	if not _is_current(step_id):
		return
	if _owes(LessonLine.CONCEPT_OBJECTIVE):
		_present_objective()
	else:
		_begin_turn()


func _owes(concept: StringName) -> bool:
	return _concepts.has(concept) and not _introduced.has(concept)


## States what the game is about, with the values of the rules in play, and
## raises every penalty card in the permitted view.
func _present_objective() -> void:
	var snapshot: HeartsRulesSnapshot = _rules.snapshot
	var line: LessonLine = LessonLine.new(
		LessonLine.INTRO_OBJECTIVE, Hearts.Speaker.TABLE, true, _view.penalty_cards(snapshot)
	)
	line.with_points(snapshot.heart_points, snapshot.queen_of_spades_points)
	line.rule_text = HeartsRuleText.objective_text(
		snapshot.heart_points, snapshot.queen_of_spades_points
	)
	if _is_current(_take_step(LessonObservation.Phase.BUSY)):
		_show_line(line, LessonObservation.Phase.INTRO_LINE)


## The learner advanced past the objective. It is not owed again.
##
## That is recorded before the next step is registered. A port that
## restarts the lesson from inside [method TableView.note_step_id] then
## starts a run that already knows the objective was read.
func _leave_objective() -> void:
	if not _introduced.has(LessonLine.CONCEPT_OBJECTIVE):
		_introduced.append(LessonLine.CONCEPT_OBJECTIVE)
	var step_id: int = _take_step(LessonObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	_current_line = null
	_highlights.clear()
	_table.clear_highlights()
	if _is_current(step_id):
		_begin_turn()


## Clears the line, the input and the highlights. Returns false when a port
## interrupted the step, and stops calling out at that point.
func _release_presentation(step_id: int) -> bool:
	_lines.dismiss()
	if not _is_current(step_id):
		return false
	_table.lock_input()
	if not _is_current(step_id):
		return false
	_table.clear_highlights()
	return _is_current(step_id)


## Called with the phase BUSY and a step no port has been given.
func _begin_turn() -> void:
	var seat: Hearts.Seat = _state.turn
	_options = _rules.evaluate(_state, seat)
	if Hearts.is_learner(seat):
		_begin_learner_turn()
	else:
		_begin_npc_turn(seat)


func _begin_npc_turn(seat: Hearts.Seat) -> void:
	var observation: SeatObservation = SeatObservation.new(
		seat, _state.hand(seat), _state.trick(), _options
	)
	_decision = HeartsStrategy.for_lesson().choose(observation)
	_pending_lines.clear()
	_pending_lines.append(_reason_line(_decision))
	# Face-up commentary comes after the decision and cannot change it.
	var remark: LessonLine = ExposedHandRemarks.void_queen_remark(_state, _decision)
	if remark != null:
		_pending_lines.append(remark)
	_input_enabled = false
	var step_id: int = _step_id
	_table.lock_input()
	if _is_current(step_id):
		_present_next_npc_line()


func _present_next_npc_line() -> void:
	var line: LessonLine = _pending_lines.pop_front()
	if _is_current(_take_step(LessonObservation.Phase.BUSY)):
		_show_line(line, LessonObservation.Phase.NPC_LINE)


func _begin_learner_turn() -> void:
	var legal: Array[PlayingCard] = []
	for option: RuleResult in _options:
		if option.allowed:
			legal.append(option.card)
	var prompt: LessonLine = LessonLine.new(
		_prompt_key(_options), Hearts.Speaker.TABLE, false, legal
	)
	prompt.about_seat(_state.turn)
	if _state.has_lead():
		prompt.with_led_suit(_state.led_suit())
	var step_id: int = _take_step(LessonObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	if not _show_line(prompt, LessonObservation.Phase.BUSY):
		return
	_phase = LessonObservation.Phase.LEARNER_INPUT
	_input_enabled = true
	# The table gets its own array. The results in it cannot be changed.
	_table.enable_input(step_id, _options.duplicate())


## The prompt follows the reason the evaluation gave, never a count.
func _prompt_key(options: Array[RuleResult]) -> StringName:
	for option: RuleResult in options:
		if option.reason == Hearts.RuleReason.OPEN_LEAD:
			return LessonLine.PROMPT_LEAD
		if option.reason == Hearts.RuleReason.VOID_IN_LED_SUIT:
			return LessonLine.PROMPT_VOID
	return LessonLine.PROMPT_FOLLOW_SUIT


## Raises the line's evidence, then presents the line under the current
## step ID. Callbacks are accepted only from the moment the line is handed
## to the presenter, when [param phase_when_presented] takes effect. Returns
## false when a port interrupted the step. A line that was interrupted
## while its evidence was being raised is never presented.
func _show_line(line: LessonLine, phase_when_presented: LessonObservation.Phase) -> bool:
	var step_id: int = _step_id
	_current_line = line
	_highlights = line.cards
	_table.raise_highlights(line.cards)
	if not _is_current(step_id):
		return false
	_phase = phase_when_presented
	_lines.present_line(step_id, line)
	return _is_current(step_id)


func _on_advanced(step_id: int) -> void:
	if step_id != _step_id:
		return
	if _phase == LessonObservation.Phase.NPC_LINE:
		if _pending_lines.is_empty():
			_commit(_decision.card)
		else:
			_present_next_npc_line()
	elif _phase == LessonObservation.Phase.RESULT_LINE:
		_finish()
	elif _phase == LessonObservation.Phase.INTRO_LINE:
		_leave_objective()


func _on_card_chosen(step_id: int, card_id: StringName) -> void:
	if step_id != _step_id or _phase != LessonObservation.Phase.LEARNER_INPUT:
		return
	var seat: Hearts.Seat = _state.turn
	var card: PlayingCard = PlayingCard.from_id(card_id)
	var verdict: RuleResult = _rules.validate_play(_state, seat, card)
	if verdict.allowed:
		_commit(card)
	elif verdict.reason == Hearts.RuleReason.MUST_FOLLOW:
		_refuse(verdict)
	# Anything else is an adapter naming a card the learner does not hold.
	# It is dropped. Play does not advance and nothing is said.


## The step stays the same, so the table's input is still valid afterward.
func _refuse(verdict: RuleResult) -> void:
	_refusal_count += 1
	var refusal: LessonLine = LessonLine.new(
		LessonLine.REFUSAL_MUST_FOLLOW, Hearts.Speaker.TABLE, false, verdict.relevant_cards
	)
	refusal.card = verdict.card
	refusal.rule_result = verdict
	refusal.rule_text = HeartsRuleText.restriction_text(verdict)
	refusal.about_seat(verdict.seat)
	if verdict.has_led_suit:
		refusal.with_led_suit(verdict.led_suit)
	_show_line(refusal, LessonObservation.Phase.LEARNER_INPUT)


## The one place a card is played. The rules check it again before the
## state changes. The callback that led here is spent before any port is
## called.
func _commit(card: PlayingCard) -> void:
	var seat: Hearts.Seat = _state.turn
	var verdict: RuleResult = _rules.commit_play(_state, seat, card)
	if not verdict.allowed:
		return
	var step_id: int = _take_step(LessonObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	var play: TrickPlay = TrickPlay.new(seat, card)
	_table_trick.append(play)
	_decision = null
	_options.clear()
	_current_line = null
	_highlights.clear()
	var was_taking_input: bool = _input_enabled
	_input_enabled = false
	if was_taking_input:
		_table.lock_input()
		if not _is_current(step_id):
			return
	_lines.dismiss()
	if not _is_current(step_id):
		return
	_table.clear_highlights()
	if not _is_current(step_id):
		return
	_phase = LessonObservation.Phase.ANIMATING
	_table.animate_play(step_id, play)


func _on_play_animated(step_id: int) -> void:
	if step_id != _step_id or _phase != LessonObservation.Phase.ANIMATING:
		return
	if not _is_current(_take_step(LessonObservation.Phase.BUSY)):
		return
	if _state.is_trick_complete():
		_settle()
	else:
		_begin_turn()


func _settle() -> void:
	var trick_id: StringName = StringName(
		"%s/trick%d" % [_state.fixture_id, _state.tricks_settled + 1]
	)
	var leader: Hearts.Seat = _state.leader
	var trick: TrickResult = _rules.capture_trick(_state)
	var evidence: Array[PlayingCard] = [trick.winning_card]
	evidence.append_array(trick.penalty_cards)
	var line: LessonLine
	if trick.queen_of_spades_taken():
		_add_cue(NarrativeCue.new(NarrativeCue.QUEEN_TAKEN, trick_id, trick.winner, trick.points))
		line = LessonLine.new(
			LessonLine.RESULT_QUEEN_TAKEN, Hearts.speaker_for(leader), true, evidence
		)
		line.card = PlayingCard.of(PlayingCard.Suit.SPADES, PlayingCard.Rank.QUEEN)
	else:
		line = LessonLine.new(LessonLine.RESULT_TRICK_TAKEN, Hearts.Speaker.TABLE, true, evidence)
	line.trick_result = trick
	line.rule_text = HeartsRuleText.trick_summary(trick)
	line.about_seat(trick.winner)
	line.with_led_suit(trick.led_suit)
	_pending_result = LessonResult.new(_state.fixture_id, trick, _score_deltas(), _cues)
	if _is_current(_take_step(LessonObservation.Phase.BUSY)):
		_show_line(line, LessonObservation.Phase.RESULT_LINE)


## The ledger admits each cue ID once.
func _add_cue(cue: NarrativeCue) -> void:
	for existing: NarrativeCue in _cues:
		if existing.id == cue.id:
			return
	_cues.append(cue)


func _score_deltas() -> Array[int]:
	var deltas: Array[int] = []
	for seat: Hearts.Seat in Hearts.seats():
		deltas.append(_state.score(seat) - _initial.score(seat))
	return deltas


func _finish() -> void:
	var step_id: int = _take_step(LessonObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	var finished_result: LessonResult = _pending_result
	_pending_result = null
	_table_trick.clear()
	_current_line = null
	_highlights.clear()
	_lines.dismiss()
	if not _is_current(step_id):
		return
	_table.clear_highlights()
	if not _is_current(step_id):
		return
	_table.clear_trick()
	if not _is_current(step_id):
		return
	_phase = LessonObservation.Phase.FINISHED
	_result = finished_result
	finished.emit(_result)


func _reason_line(decision: PlayDecision) -> LessonLine:
	var line: LessonLine = LessonLine.new(
		LessonLine.reason_key(decision.reason),
		Hearts.speaker_for(decision.seat),
		true,
		decision.supporting_cards
	)
	line.card = decision.card
	line.decision = decision
	if _state.has_lead():
		line.with_led_suit(_state.led_suit())
	for option: RuleResult in _options:
		if option.card == decision.card:
			line.rule_result = option
			line.rule_text = HeartsRuleText.card_description(option)
	return line.about_seat(decision.seat)


func _is_deciding() -> bool:
	return (
		_phase == LessonObservation.Phase.NPC_LINE
		or _phase == LessonObservation.Phase.LEARNER_INPUT
	)
