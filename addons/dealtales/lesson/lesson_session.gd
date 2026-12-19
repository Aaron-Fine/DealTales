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
## grow, also across [method restart]. An answer is accepted once, and only
## when it carries the current step ID in the phase that asked for it.
## Everything else is ignored, which makes skipped lines, double clicks and
## callbacks left over from before a restart harmless.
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


func _init(table: TableView, lines: LinePresenter) -> void:
	_table = table
	_lines = lines
	_table.card_chosen.connect(_on_card_chosen)
	_table.play_animated.connect(_on_play_animated)
	_lines.advanced.connect(_on_advanced)


## Validates the fixture and its ruleset, then begins play. When the report
## is not ok, nothing was shown and no port was called.
func start(fixture: HeartsFixture) -> SetupReport:
	var report: SetupReport = HeartsSetup.validate(fixture)
	if _phase == LessonObservation.Phase.CLOSED or not report.is_ok():
		return report
	_rules = HeartsRules.new(report.rules)
	var had_run: bool = _initial != null
	_initial = report.initial_state.duplicate_state()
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
	_phase = LessonObservation.Phase.CLOSED
	_step_id += 1
	_table.card_chosen.disconnect(_on_card_chosen)
	_table.play_animated.disconnect(_on_play_animated)
	_lines.advanced.disconnect(_on_advanced)
	if was_started:
		_release_presentation()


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


func _begin_run(release_first: bool) -> void:
	_step_id += 1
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
	if release_first:
		_release_presentation()
	_table.show_table(TableSnapshot.open_view(_state))
	_begin_turn()


func _release_presentation() -> void:
	_current_line = null
	_highlights.clear()
	_input_enabled = false
	_lines.dismiss()
	_table.lock_input()
	_table.clear_highlights()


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
	_decision = HeartsStrategy.for_seat(seat).choose(observation)
	_pending_lines.clear()
	_pending_lines.append(_reason_line(_decision))
	# Face-up commentary comes after the decision and cannot change it.
	var remark: LessonLine = ExposedHandRemarks.void_queen_remark(_state, _decision)
	if remark != null:
		_pending_lines.append(remark)
	_input_enabled = false
	_table.lock_input()
	_present_next_npc_line()


func _present_next_npc_line() -> void:
	var line: LessonLine = _pending_lines.pop_front()
	_step_id += 1
	_phase = LessonObservation.Phase.NPC_LINE
	_show_line(line)


func _begin_learner_turn() -> void:
	var legal: Array[PlayingCard] = []
	var rejected: int = 0
	for option: RuleResult in _options:
		if option.allowed:
			legal.append(option.card)
		else:
			rejected += 1
	var key: StringName = LessonLine.PROMPT_FOLLOW_SUIT
	if not _state.has_lead():
		key = LessonLine.PROMPT_LEAD
	elif rejected == 0:
		key = LessonLine.PROMPT_VOID
	var prompt: LessonLine = LessonLine.new(key, Hearts.Speaker.TABLE, false, legal)
	prompt.about_seat(_state.turn)
	_step_id += 1
	_phase = LessonObservation.Phase.LEARNER_INPUT
	_show_line(prompt)
	_input_enabled = true
	_table.enable_input(_step_id, _options)


## Raises the line's evidence, then presents it. The presenter call comes
## last so that a presenter which answers at once finds the session ready.
func _show_line(line: LessonLine) -> void:
	_current_line = line
	_highlights = line.cards
	var step_id: int = _step_id
	_table.raise_highlights(_highlights)
	_lines.present_line(step_id, line)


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


func _refuse(verdict: RuleResult) -> void:
	_refusal_count += 1
	var refusal: LessonLine = LessonLine.new(
		LessonLine.REFUSAL_MUST_FOLLOW, Hearts.Speaker.TABLE, false, verdict.relevant_cards
	)
	refusal.card = verdict.card
	refusal.rule_result = verdict
	refusal.rule_text = HeartsRuleText.restriction_text(verdict)
	refusal.about_seat(verdict.seat)
	_show_line(refusal)


## The one place a card is played. The rules check it again before the
## state changes.
func _commit(card: PlayingCard) -> void:
	var seat: Hearts.Seat = _state.turn
	var verdict: RuleResult = _rules.commit_play(_state, seat, card)
	if not verdict.allowed:
		return
	var play: TrickPlay = TrickPlay.new(seat, card)
	_table_trick.append(play)
	_decision = null
	_options.clear()
	_current_line = null
	_highlights.clear()
	var was_taking_input: bool = _input_enabled
	_input_enabled = false
	_step_id += 1
	_phase = LessonObservation.Phase.ANIMATING
	var step_id: int = _step_id
	if was_taking_input:
		_table.lock_input()
	_lines.dismiss()
	_table.clear_highlights()
	_table.animate_play(step_id, play)


func _on_play_animated(step_id: int) -> void:
	if step_id != _step_id or _phase != LessonObservation.Phase.ANIMATING:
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
	_pending_result = LessonResult.new(_state.fixture_id, trick, _score_deltas(), _cues)
	_step_id += 1
	_phase = LessonObservation.Phase.RESULT_LINE
	_show_line(line)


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
	_step_id += 1
	_phase = LessonObservation.Phase.FINISHED
	_table_trick.clear()
	_current_line = null
	_highlights.clear()
	_result = _pending_result
	_pending_result = null
	_lines.dismiss()
	_table.clear_highlights()
	_table.clear_trick()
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
