# SPDX-License-Identifier: MPL-2.0
class_name HandSession
extends RefCounted
## Runs a match of complete hands for one learner and three bots. The
## single owner of the game: it holds a [HeartsGame] and shows it through
## the two ports.
##
## A host creates a session with a [HandTableView] and a [LinePresenter],
## calls [method start] with a [HandSetup] and waits for [signal finished],
## which fires once with one [MatchResult] whatever the length. The session
## holds no global state. Two sessions share nothing.
##
## The callback contract is the lesson's. Every request that expects an
## answer carries a step ID. Step IDs only grow, also across
## [method restart] and across sessions on the same ports. An answer is
## accepted once, and only when it carries the current step ID in the phase
## that asked for it. A port may answer, restart or close from inside any
## request. Answers are queued and handled one at a time, so a port that
## answers at once cannot nest a whole match on the call stack.
##
## One hand: show the table, fix the bots' passes, ask the learner for a
## pass, exchange all four at once, then play. A bot's turn is select and
## commit. The learner's turn is prompt, input, refuse or commit. After
## four plays the trick is settled, at most one cue is recorded and the
## table collects it. After the last trick the score is shown and one line
## waits for the learner. Then the next hand is dealt or the match ends.
##
## [method restart] plays the current hand again from its recorded deal.
## Earlier hands, their totals and their cues stay.
##
## Commentary is planned by [TeachingPlanner] and delivered here with the
## lesson's discipline: raise the evidence, present the line, wait for the
## learner to advance, then go on. A bot's reason comes after its card is
## chosen and before it is played, so it cannot change the choice. At
## [constant Commentary.Level.FULL] a bot praises a play of the learner's
## that the game's judge found particularly good, once the trick is
## collected and its cues are released. At
## [constant Commentary.Level.OFF], the default, no such line exists and a
## hand makes exactly the port calls it made in v0.2.
##
## What reaches the ports is filtered by the visibility chosen at setup. A
## concealed seat is sent as a count. The bots decide from their own
## observations in both modes, so the mode cannot change a decision.

## The match ended. Emitted once per run of its last hand.
signal finished(result: MatchResult)
## Cues may be reacted to now: after a play, after a trick or after the
## score is shown. One beat per moment, whatever the commentary level. A
## host that restarts or closes from here is obeyed.
signal cues_released(beat: CueBeat)
## A hand is complete and added to the match. The snapshot is what the
## host stores to go on later, also after the last hand. It names the seed
## and the next deal's random state: keep it on the host's side.
signal hand_completed(boundary: HandBoundary)

## What happens once the queued teaching lines have been advanced past.
enum Next {
	PASS = 1,
	TURN = 2,
	COMMIT = 3,
	PLAYED = 4,
	COLLECT = 5,
	HAND_DONE = 6,
	TRICK_DONE = 7,
}

const BOTS: Array[Hearts.Seat] = [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]

## What a prompt has told the learner once they have acted on it.
const PROMPT_CONCEPTS: Dictionary[StringName, StringName] = {
	LessonLine.PROMPT_OPENING_LEAD: TeachingConcept.OPENING_LEAD,
	LessonLine.PROMPT_FOLLOW_SUIT: TeachingConcept.FOLLOW_SUIT,
	LessonLine.PROMPT_VOID: TeachingConcept.VOID_DISCARD,
}

## The one phase in which each kind of report is an answer.
const AWAITED_IN: Dictionary[PortEvent.Kind, HandObservation.Phase] = {
	PortEvent.Kind.CARD_CHOSEN: HandObservation.Phase.LEARNER_INPUT,
	PortEvent.Kind.PASS_CHOSEN: HandObservation.Phase.PASS_INPUT,
	PortEvent.Kind.PLAY_ANIMATED: HandObservation.Phase.ANIMATING,
	PortEvent.Kind.PASS_ANIMATED: HandObservation.Phase.PASS_ANIMATING,
	PortEvent.Kind.TRICK_COLLECTED: HandObservation.Phase.COLLECTING,
	PortEvent.Kind.ADVANCED: HandObservation.Phase.HAND_RESULT_LINE,
}

var journal: TableJournal = TableJournal.new(&"hearts")
var _table: HandTableView
var _lines: LinePresenter
var _game: HeartsGame
var _phase: HandObservation.Phase = HandObservation.Phase.IDLE
var _step_id: int = 0
var _events: Array[PortEvent] = []
var _draining: bool = false
var _options: Array[RuleResult] = []
var _current_line: LessonLine
var _highlights: Array[PlayingCard] = []
var _input_enabled: bool = false
var _table_trick: Array[TrickPlay] = []
var _refusal_count: int = 0
var _result: MatchResult
var _memory: TeachingMemory = TeachingMemory.new()
var _commentary: Commentary.Level = Commentary.Level.OFF
var _quiet: bool = false
var _queue: Array[TeachingRequest] = []
var _spoken: TeachingRequest
var _next: Next = Next.TURN
var _pending_play: TrickPlay
var _pending_decision: PlayDecision
var _pending_trick: TrickResult
var _last_verdict: RuleResult
var _prompt_concept: StringName = &""
var _score_beat: CueBeat
var _score_board: ScoreBoard
var _trick_beat: CueBeat
var _voices: PraiseVoices = PraiseVoices.new()
var _settled: Array[TrickView] = []


func _init(table: HandTableView, lines: LinePresenter) -> void:
	_table = table
	_lines = lines
	_step_id = maxi(_table.highest_step_id(), _lines.highest_step_id())
	_table.card_chosen.connect(_on_card_chosen)
	_table.play_animated.connect(_on_play_animated)
	_table.pass_chosen.connect(_on_pass_chosen)
	_table.pass_animated.connect(_on_pass_animated)
	_table.trick_collected.connect(_on_trick_collected)
	_lines.advanced.connect(_on_advanced)


## Validates the setup, then deals and begins. When the report is not ok,
## nothing was dealt or shown and no port was called.
func start(setup: HandSetup) -> SetupReport:
	var game: HeartsGame = HeartsGame.new()
	var report: SetupReport = game.prepare(setup)
	if _phase == HandObservation.Phase.CLOSED or not report.is_ok():
		return report
	var had_run: bool = _game != null
	_game = game
	_commentary = setup.commentary
	_voices = setup.praise_voices.duplicate_voices()
	_memory = TeachingMemory.knowing(setup.introduced_concepts).with_praise(
		setup.praise_count, setup.praise_last, setup.praise_in_hand
	)
	_game.begin_hand()
	_run_hand(had_run)
	return report


## Plays the current hand again from its recorded deal. Outstanding
## callbacks become stale. After the match has finished this replays its
## last hand, and [signal finished] fires again at the end.
func restart() -> void:
	if _game == null or _phase == HandObservation.Phase.CLOSED:
		return
	_game.restart_hand()
	_run_hand(true)


## Ends the session and lets go of the ports. Nothing is emitted. A closed
## session ignores every later call and callback.
func close() -> void:
	if _phase == HandObservation.Phase.CLOSED:
		return
	var was_started: bool = _game != null
	var step_id: int = _take_step(HandObservation.Phase.CLOSED)
	if not _is_current(step_id):
		return
	_events.clear()
	_table.card_chosen.disconnect(_on_card_chosen)
	_table.play_animated.disconnect(_on_play_animated)
	_table.pass_chosen.disconnect(_on_pass_chosen)
	_table.pass_animated.disconnect(_on_pass_animated)
	_table.trick_collected.disconnect(_on_trick_collected)
	_lines.advanced.disconnect(_on_advanced)
	_current_line = null
	_highlights.clear()
	_input_enabled = false
	if was_started:
		_release_presentation(step_id)


## Changes how much the table says, from the next line on: a line already
## on screen still waits for its advance, and the lines planned behind it
## are said only if the new level allows them. It changes nothing else:
## not what is legal, not what a bot plays, not a score.
func set_commentary(level: Commentary.Level) -> void:
	if Commentary.is_level(level):
		_commentary = level


func commentary() -> Commentary.Level:
	return _commentary


## The learner hurries to their turn. Until they must act again no
## teaching line is planned, so nothing waits. Nothing skipped counts as
## taught: an explanation left out comes at its next occasion. A line
## already on screen still waits for its advance, and the score and what
## follows it are never skipped.
##
## Returns true when the request was taken. It then lasts until the
## learner is next asked for a pass or a card, whenever it was made: on
## their own turn too. A table that hurries its animations for a skip
## hurries for exactly as long. False means nothing is skipped: there is
## no hand in play, or it is already scored.
func skip_to_learner() -> bool:
	if _game == null or _phase == HandObservation.Phase.CLOSED:
		return false
	# Once the hand is scored there is no turn left in it to hurry to.
	# The score, the line about the hand and the next hand's opening are
	# not talk between turns, so the request is not kept for them.
	if _game.scored != null:
		return false
	_quiet = true
	return true


## The concepts the learner has been through this session, in order.
func introduced_concepts() -> Array[StringName]:
	return _memory.introduced()


## The result of the finished match, or null while play is in progress.
func result() -> MatchResult:
	return _result


## Where the current hand starts, as a snapshot a host can store at any
## moment. A match resumed from it deals this hand again from the same
## deal. Null before start. Host side only.
func boundary() -> HandBoundary:
	return _stamp(_game.boundary()) if _game != null else null


## The last settled trick of the hand in play, or null before the first.
## Reading it changes nothing and asks nothing of a port. With hands
## concealed it holds the four cards everyone saw and no bot's reason.
func previous_trick() -> TrickView:
	return _game.previous_trick() if _game != null else null


## What may be looked back at now, oldest first. While the hand is played
## that is the last trick alone, as at a real table. Once it is scored it is
## every trick of the hand.
func tricks_to_review() -> Array[TrickView]:
	if _game == null or _settled.is_empty():
		return []
	if _game.scored != null:
		return _settled.duplicate()
	return [_settled[-1]]


## What the card tracker would pass or play with the learner's cards, or
## null when it is not the learner's turn to act. It rests on what the
## learner may know in an ordinary game, also when every hand is face up.
## The learner stays free to do something else. A play that follows it is
## not praised.
func advise() -> HandAdvice:
	if _game == null:
		return null
	var seen: SeatObservation = _game.current_round.observation(Hearts.Seat.LEARNER)
	if _phase == HandObservation.Phase.LEARNER_INPUT:
		var advice: HandAdvice = HandAdvice.for_play(seen)
		_game.advised = advice.cards[0]
		return advice
	if _phase == HandObservation.Phase.PASS_INPUT:
		var count: int = _game.rules.snapshot.policies.pass_count
		return HandAdvice.for_pass(seen, _game.current_round.pass_direction, count)
	return null


## The effective rules of this match with a worked example each, for a
## rules page. Empty before start.
func rules_reference() -> Array[RuleReferenceEntry]:
	var none: Array[RuleReferenceEntry] = []
	if _game == null:
		return none
	return HeartsRulesReference.entries(_game.rules.snapshot, not _game.is_scenario)


## A fresh read-only picture, filtered as the table is. Reading it changes
## nothing.
func observe() -> HandObservation:
	var observation: HandObservation = HandObservation.new()
	observation.phase = _phase
	observation.step_id = _step_id
	if _game == null:
		return observation
	var hand: HeartsRound = _game.current_round
	observation.hand_id = _game.hand_id
	observation.hand_number = hand.hand_number
	observation.visibility = _game.visibility
	observation.table = _audience_view()
	observation.has_active_seat = (
		_phase == HandObservation.Phase.LEARNER_INPUT or _phase == HandObservation.Phase.ANIMATING
	)
	if _phase == HandObservation.Phase.TEACHING_LINE and _next == Next.COMMIT:
		observation.has_active_seat = true
		observation.active_seat = _pending_play.seat
	observation.commentary = _commentary
	observation.introduced_concepts = _memory.introduced()
	if _phase == HandObservation.Phase.LEARNER_INPUT:
		observation.active_seat = hand.turn
		observation.options = _options.duplicate()
		for option: RuleResult in _options:
			if option.allowed:
				observation.legal_cards.append(option.card)
	elif _phase == HandObservation.Phase.ANIMATING:
		observation.active_seat = _table_trick[_table_trick.size() - 1].seat
	observation.trick = _table_trick.duplicate()
	if _current_line != null:
		observation.has_line = true
		observation.speaker = _current_line.speaker
		observation.line_key = _current_line.key
	observation.highlights = _highlights.duplicate()
	observation.input_enabled = _input_enabled
	observation.tricks_settled = hand.tricks().size()
	observation.points_taken = observation.table.scores
	observation.totals = _game.totals()
	for cue: NarrativeCue in _game.hand_cues():
		observation.cue_ids.append(cue.id)
	observation.refusal_count = _refusal_count
	return observation


## A hash of the complete private state, hidden cards and the deal sequence
## included. For a host or a test to tell whether anything changed. It is
## not part of [method observe], because nothing derived from hidden cards
## belongs in what an audience may be shown. Empty before start.
func state_digest() -> String:
	return _game.fingerprint().sha256_text() if _game != null else ""


## Takes a step ID no session has used on either port, makes it current
## and enters the given phase. Whatever was waiting on the old step is now
## stale.
##
## The step and the phase are set before the ports are told, and the ID
## returned is the one taken here. A port that closes or restarts the
## session from inside [method TableView.note_step_id] has then moved the
## session on, and the caller finds its own step stale: every caller checks
## [method _is_current] before it does anything else.
func _take_step(phase: HandObservation.Phase) -> int:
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


## Begins the current hand and then handles whatever the ports answered
## meanwhile. Reports queued before this point belong to an older step.
func _run_hand(release_first: bool) -> void:
	var nested: bool = _draining
	_draining = true
	_events.clear()
	_begin_hand(release_first)
	if not nested:
		_drain()
		_draining = false


## Queues a report that answers the request now open. Handles it at once
## unless the session is already handling one, in which case the handler in
## progress picks it up when it is done.
##
## A report is judged twice: here, when it arrives, and again when its turn
## comes. A report that arrives before its request is open is dropped, even
## when it guesses the step ID the request will carry. Otherwise a port
## could answer a question it has not been asked yet.
func _post(event: PortEvent) -> void:
	if not _is_awaited(event):
		return
	_events.append(event)
	if _draining:
		return
	_draining = true
	_drain()
	_draining = false


func _drain() -> void:
	while not _events.is_empty():
		var event: PortEvent = _events.pop_front()
		if _is_awaited(event):
			_handle(event)


## True when the report carries the current step and the session is in the
## phase that asked for this kind of report.
func _is_awaited(event: PortEvent) -> bool:
	if event.step_id != _step_id:
		return false
	if event.kind == PortEvent.Kind.ADVANCED and _phase == HandObservation.Phase.TEACHING_LINE:
		return true
	return _phase == AWAITED_IN[event.kind]


## Called only for a report [method _is_awaited] accepted.
func _handle(event: PortEvent) -> void:
	match event.kind:
		PortEvent.Kind.CARD_CHOSEN:
			_choose_card(event.card_ids[0])
		PortEvent.Kind.PASS_CHOSEN:
			_choose_pass(event.card_ids)
		PortEvent.Kind.PLAY_ANIMATED:
			_after_play()
		PortEvent.Kind.PASS_ANIMATED:
			if _is_current(_take_step(HandObservation.Phase.BUSY)):
				_say(
					TeachingPlanner.after_pass(
						_context(), _game.pass_decisions(), _game.current_round.pass_direction
					),
					Next.TURN
				)
		PortEvent.Kind.TRICK_COLLECTED:
			_after_trick()
		PortEvent.Kind.ADVANCED:
			if _phase == HandObservation.Phase.TEACHING_LINE:
				_after_teaching_line()
			else:
				_leave_score()


func _on_card_chosen(step_id: int, card_id: StringName) -> void:
	var ids: Array[StringName] = [card_id]
	_post(PortEvent.new(PortEvent.Kind.CARD_CHOSEN, step_id, ids))


func _on_pass_chosen(step_id: int, card_ids: Array[StringName]) -> void:
	_post(PortEvent.new(PortEvent.Kind.PASS_CHOSEN, step_id, card_ids))


func _on_play_animated(step_id: int) -> void:
	_post(PortEvent.new(PortEvent.Kind.PLAY_ANIMATED, step_id))


func _on_pass_animated(step_id: int) -> void:
	_post(PortEvent.new(PortEvent.Kind.PASS_ANIMATED, step_id))


func _on_trick_collected(step_id: int) -> void:
	_post(PortEvent.new(PortEvent.Kind.TRICK_COLLECTED, step_id))


func _on_advanced(step_id: int) -> void:
	_post(PortEvent.new(PortEvent.Kind.ADVANCED, step_id))


func _begin_hand(release_first: bool) -> void:
	var step_id: int = _take_step(HandObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	_options.clear()
	_table_trick.clear()
	_settled.clear()
	journal = TableJournal.new(&"hearts")
	_refusal_count = 0
	_result = null
	_current_line = null
	_highlights.clear()
	_input_enabled = false
	_queue.clear()
	_spoken = null
	_pending_play = null
	_pending_decision = null
	_pending_trick = null
	_last_verdict = null
	_prompt_concept = &""
	_score_beat = null
	_score_board = null
	_trick_beat = null
	_quiet = false
	_memory.begin_hand()
	if release_first and not _release_presentation(step_id):
		return
	var view: TableSnapshot = _audience_view()
	_table.show_table(view)
	if not _is_current(step_id):
		return
	var hand: HeartsRound = _game.current_round
	var passing: bool = hand.phase == HeartsRound.Phase.PASSING
	_say(
		TeachingPlanner.hand_start(_context(), view, hand.pass_direction),
		Next.PASS if passing else Next.TURN
	)


func _context() -> TeachingContext:
	var context: TeachingContext = TeachingContext.new(
		_commentary, _game.visibility, _game.rules.snapshot, _memory
	)
	context.quiet = _quiet
	context.voices = _voices
	return context


## Delivers the planned lines one at a time, then goes on with
## [param next]. With nothing to say it goes on at once and takes no step,
## so a silent hand makes the port calls it always made. Called with the
## phase BUSY and no line up.
func _say(requests: Array[TeachingRequest], next: Next) -> void:
	_queue = requests
	_next = next
	_say_next()


func _say_next() -> void:
	if _quiet:
		# The learner asked to hurry. What was still queued is dropped
		# unsaid and stays untold.
		_queue.clear()
	# The level may have been lowered since these lines were planned. A
	# line the level in force would not have planned is dropped unsaid.
	while not _queue.is_empty() and not _is_still_wanted(_queue[0]):
		_queue.pop_front()
	if _queue.is_empty():
		_spoken = null
		_continue()
		return
	_spoken = _queue.pop_front()
	if _is_current(_take_step(HandObservation.Phase.BUSY)):
		_show_line(_spoken.line, HandObservation.Phase.TEACHING_LINE)


## True when the commentary level in force still allows a planned line:
## the planner's first rule, asked again at the moment of saying. OFF says
## nothing, RULES says the table's explanations and the weightier score
## cues, FULL says everything. A trick's result line is the table's own
## and is always said.
func _is_still_wanted(request: TeachingRequest) -> bool:
	if request.line.key == LessonLine.RESULT_TRICK_TAKEN:
		return true
	match _commentary:
		Commentary.Level.OFF:
			return false
		Commentary.Level.FULL:
			return true
	match request.kind:
		TeachingRequest.Kind.CONCEPT:
			return true
		TeachingRequest.Kind.CUE:
			return _score_beat != null and not _score_beat.headline.is_minor
	return false


## The learner advanced past a teaching line. Only now does it count as
## told.
##
## It is recorded before the next step is registered. A port that restarts
## the hand from inside [method TableView.note_step_id] then deals a hand
## that already knows the line was read, and does not say it again.
func _after_teaching_line() -> void:
	var told: TeachingRequest = _spoken
	_spoken = null
	if told != null:
		_memory.note(told)
	var step_id: int = _take_step(HandObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	_current_line = null
	_highlights.clear()
	_lines.dismiss()
	if not _is_current(step_id):
		return
	_table.clear_highlights()
	if not _is_current(step_id):
		return
	_say_next()


func _continue() -> void:
	match _next:
		Next.PASS:
			_begin_pass()
		Next.TURN:
			_begin_turn()
		Next.COMMIT:
			_commit(_pending_play.seat, _pending_play.card, _pending_decision)
		Next.PLAYED:
			_after_play_said()
		Next.COLLECT:
			_collect(_pending_trick)
		Next.HAND_DONE:
			_finish_hand()
		Next.TRICK_DONE:
			_after_trick_said()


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


## The bots' passes are fixed first, each from its own cards, so nothing
## the learner does can reach them.
func _begin_pass() -> void:
	_game.submit_bot_passes(BOTS)
	var hand: HeartsRound = _game.current_round
	var request: PassRequest = PassRequest.new(
		Hearts.Seat.LEARNER,
		hand.pass_direction,
		_game.rules.snapshot.policies.pass_count,
		hand.hand(Hearts.Seat.LEARNER)
	)
	var none: Array[PlayingCard] = []
	var prompt: LessonLine = LessonLine.new(
		LessonLine.PROMPT_PASS, Hearts.Speaker.TABLE, false, none
	)
	prompt.pass_request = request
	prompt.rule_text = HandText.pass_prompt(request)
	prompt.about_seat(Hearts.Seat.LEARNER)
	var step_id: int = _take_step(HandObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	if not _show_line(prompt, HandObservation.Phase.BUSY):
		return
	_phase = HandObservation.Phase.PASS_INPUT
	_input_enabled = true
	_quiet = false
	_table.enable_pass_input(step_id, request)


func _choose_pass(card_ids: Array[StringName]) -> void:
	var cards: Array[PlayingCard] = []
	for card_id: StringName in card_ids:
		cards.append(PlayingCard.from_id(card_id))
	var hand: HeartsRound = _game.current_round
	var verdict: PassResult = hand.submit_pass(Hearts.Seat.LEARNER, cards)
	if not verdict.allowed:
		_refuse_pass(verdict)
		return
	var step_id: int = _take_step(HandObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	# The ports are told to let go of the input first. A port that looks
	# at the session from inside one of those calls still sees the hand as
	# dealt and no leader: the exchange is made only now, and the pass
	# animation is what shows it.
	if not _leave_input(step_id):
		return
	journal.hint_level = 0
	var exchange: PassExchange = hand.exchange()
	_phase = HandObservation.Phase.PASS_ANIMATING
	_table.animate_pass(step_id, PassView.new(exchange, _game.visibility, _audience_view()))


## The step stays the same, so the table's input is still valid afterward.
func _refuse_pass(verdict: PassResult) -> void:
	_refusal_count += 1
	var none: Array[PlayingCard] = []
	var refusal: LessonLine = LessonLine.new(
		LessonLine.REFUSAL_PASS, Hearts.Speaker.TABLE, false, none
	)
	# The line repeats only the offered cards the learner really holds.
	refusal.pass_result = verdict.limited_to(_game.current_round.hand(verdict.seat))
	refusal.rule_text = HandText.pass_refusal(verdict)
	refusal.about_seat(verdict.seat)
	_show_line(refusal, HandObservation.Phase.PASS_INPUT)


## Called with the phase BUSY and a step no port has been given.
func _begin_turn() -> void:
	var hand: HeartsRound = _game.current_round
	var seat: Hearts.Seat = hand.turn
	if not Hearts.is_learner(seat):
		var decision: PlayDecision = _game.bot_play(seat)
		_pending_play = TrickPlay.new(seat, decision.card)
		_pending_decision = decision
		_say(
			TeachingPlanner.before_bot_play(_context(), decision, hand.observation(seat)),
			Next.COMMIT
		)
		return
	_options = hand.evaluate(seat)
	var legal: Array[PlayingCard] = []
	for option: RuleResult in _options:
		if option.allowed:
			legal.append(option.card)
	var prompt: LessonLine = LessonLine.new(
		HandText.prompt_key(_options), Hearts.Speaker.TABLE, false, legal
	)
	_prompt_concept = PROMPT_CONCEPTS.get(prompt.key, &"")
	prompt.about_seat(seat)
	if not _table_trick.is_empty():
		prompt.with_led_suit(_table_trick[0].card.suit)
	var step_id: int = _take_step(HandObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	if not _show_line(prompt, HandObservation.Phase.BUSY):
		return
	_phase = HandObservation.Phase.LEARNER_INPUT
	_input_enabled = true
	_quiet = false
	# The table gets its own array. The results in it cannot be changed.
	_table.enable_input(step_id, _options.duplicate())


func _choose_card(card_id: StringName) -> void:
	var hand: HeartsRound = _game.current_round
	var seat: Hearts.Seat = hand.turn
	var card: PlayingCard = PlayingCard.from_id(card_id)
	var verdict: RuleResult = hand.validate_play(seat, card)
	if verdict.allowed:
		journal.hearts_pick(card, hand.observation(seat))
		_commit(seat, card)
	elif LessonLine.refusal_key(verdict.reason) != &"":
		_refuse(verdict)
	# Anything else is an adapter naming a card the learner does not hold.
	# It is dropped. Play does not advance and nothing is said.


## The step stays the same, so the table's input is still valid afterward.
func _refuse(verdict: RuleResult) -> void:
	_refusal_count += 1
	var refusal: LessonLine = LessonLine.new(
		LessonLine.refusal_key(verdict.reason), Hearts.Speaker.TABLE, false, verdict.relevant_cards
	)
	refusal.card = verdict.card
	refusal.rule_result = verdict
	refusal.rule_text = HeartsRuleText.restriction_text(verdict)
	refusal.about_seat(verdict.seat)
	if verdict.has_led_suit:
		refusal.with_led_suit(verdict.led_suit)
	_show_line(refusal, HandObservation.Phase.LEARNER_INPUT)


## The one place a card is played. The rules check it again before the
## state changes.
func _commit(seat: Hearts.Seat, card: PlayingCard, decision: PlayDecision = null) -> void:
	var verdict: RuleResult = _game.play(seat, card, decision)
	if not verdict.allowed:
		return
	_last_verdict = verdict
	if Hearts.is_learner(seat):
		# The learner acted on the prompt, so what it said counts as told.
		_memory.introduce(_prompt_concept)
		_prompt_concept = &""
	var step_id: int = _take_step(HandObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	var play: TrickPlay = TrickPlay.new(seat, card)
	_table_trick.append(play)
	_options.clear()
	if not _leave_input(step_id):
		return
	_phase = HandObservation.Phase.ANIMATING
	_table.animate_play(step_id, play)


## Locks input if it was open and takes down the line and its highlights
## if one is up. Returns false when a port interrupted the step.
func _leave_input(step_id: int) -> bool:
	var was_taking_input: bool = _input_enabled
	var had_line: bool = _current_line != null
	_input_enabled = false
	_current_line = null
	_highlights.clear()
	if was_taking_input:
		_table.lock_input()
		if not _is_current(step_id):
			return false
	if had_line:
		_lines.dismiss()
		if not _is_current(step_id):
			return false
		_table.clear_highlights()
	return _is_current(step_id)


func _after_play() -> void:
	var step_id: int = _take_step(HandObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	if not _release(NarrativeCue.Release.AFTER_PLAY, step_id):
		return
	var play: TrickPlay = _table_trick[_table_trick.size() - 1]
	_say(
		TeachingPlanner.after_play(_context(), play, _last_verdict, _game.last_play_broke_hearts),
		Next.PLAYED
	)


func _after_play_said() -> void:
	if not _game.current_round.is_trick_complete():
		_begin_turn()
		return
	var trick: TrickResult = _game.settle_trick()
	_settled.append(_game.previous_trick())
	journal.trick(_settled[-1])
	var evidence: Array[PlayingCard] = [trick.winning_card]
	for card: PlayingCard in trick.penalty_cards:
		if not evidence.has(card):
			evidence.append(card)
	# The first trick, and the first that costs points, wait to be read.
	var concepts: Array[StringName] = TeachingPlanner.trick_concepts(_context(), trick)
	var line: LessonLine = LessonLine.new(
		LessonLine.RESULT_TRICK_TAKEN, Hearts.Speaker.TABLE, not concepts.is_empty(), evidence
	)
	line.trick_result = trick
	line.rule_text = HeartsRuleText.trick_summary(trick)
	line.about_seat(trick.winner)
	line.with_led_suit(trick.led_suit)
	if not concepts.is_empty():
		_pending_trick = trick
		var waiting: Array[TeachingRequest] = [TeachingPlanner.trick_request(line, concepts)]
		_say(waiting, Next.COLLECT)
		return
	var step_id: int = _take_step(HandObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	if not _show_line(line, HandObservation.Phase.BUSY):
		return
	_table_trick.clear()
	_phase = HandObservation.Phase.COLLECTING
	_table.collect_trick(step_id, trick, _audience_view())


## Collects a trick whose result line the learner has already advanced
## past.
func _collect(trick: TrickResult) -> void:
	var step_id: int = _take_step(HandObservation.Phase.COLLECTING)
	if not _is_current(step_id):
		return
	_table_trick.clear()
	_table.collect_trick(step_id, trick, _audience_view())


func _after_trick() -> void:
	var step_id: int = _take_step(HandObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	_current_line = null
	_highlights.clear()
	_lines.dismiss()
	if not _is_current(step_id):
		return
	_table.clear_highlights()
	if not _is_current(step_id):
		return
	if not _release(NarrativeCue.Release.AFTER_TRICK, step_id):
		return
	# With nothing to praise this goes straight on and takes no step.
	var beat: CueBeat = _trick_beat
	_trick_beat = null
	_say(TeachingPlanner.after_trick(_context(), beat), Next.TRICK_DONE)


func _after_trick_said() -> void:
	if _game.scored == null:
		_begin_turn()
	else:
		_present_score()


## Hands the host the cues due at this moment, if any. Returns false when
## the host restarted or closed the session from inside the signal.
func _release(moment: NarrativeCue.Release, step_id: int) -> bool:
	var beat: CueBeat = _game.take_beat(moment)
	if beat == null:
		return true
	if moment == NarrativeCue.Release.AFTER_SCORE_DISPLAY:
		_score_beat = beat
	elif moment == NarrativeCue.Release.AFTER_TRICK:
		_trick_beat = beat
	cues_released.emit(beat)
	return _is_current(step_id)


func _present_score() -> void:
	var over: bool = _game.is_match_over()
	var board: ScoreBoard = ScoreBoard.new(_game.scored, _game.totals(), over)
	var none: Array[PlayingCard] = []
	var line: LessonLine = LessonLine.new(
		LessonLine.RESULT_MATCH_OVER if over else LessonLine.RESULT_HAND_SCORED,
		Hearts.Speaker.TABLE,
		true,
		none
	)
	line.score_board = board
	line.rule_text = HandText.hand_score(board)
	if over:
		line.rule_text += " " + HandText.match_result(board)
	elif _game.plays_on_level():
		line.rule_text += " " + HandText.PLAYS_ON
	var step_id: int = _take_step(HandObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	_quiet = false
	_score_board = board
	_table.show_scores(board)
	if not _is_current(step_id):
		return
	if not _show_line(line, HandObservation.Phase.HAND_RESULT_LINE):
		return
	_release(NarrativeCue.Release.AFTER_SCORE_DISPLAY, step_id)


## The learner advanced past the score. What the hand's cues add is said
## now, as one line, before the next deal.
func _leave_score() -> void:
	var requests: Array[TeachingRequest] = TeachingPlanner.hand_end(
		_context(), _score_beat, _score_board
	)
	if requests.is_empty():
		_finish_hand()
		return
	var step_id: int = _take_step(HandObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	_current_line = null
	_lines.dismiss()
	if _is_current(step_id):
		_say(requests, Next.HAND_DONE)


## Deal the next hand or finish. The host gets its snapshot first.
func _finish_hand() -> void:
	if not _game.is_match_over():
		# Between two hands the session takes no step of its own, so the
		# next hand's calls carry the step IDs they carried in v0.2. The
		# step in force marks the moment: a host that restarts or closes
		# from inside the signal moves it on. Nothing is awaited meanwhile.
		var marker: int = _step_id
		_phase = HandObservation.Phase.BUSY
		_game.advance()
		_memory.next_hand()
		hand_completed.emit(_stamp(_game.boundary()))
		if _is_current(marker):
			_begin_hand(true)
		return
	var step_id: int = _take_step(HandObservation.Phase.BUSY)
	if not _is_current(step_id):
		return
	_current_line = null
	_highlights.clear()
	if not _release_presentation(step_id):
		return
	var outcome: MatchResult = _game.result()
	_stamp(outcome.boundary)
	hand_completed.emit(outcome.boundary)
	if not _is_current(step_id):
		return
	_phase = HandObservation.Phase.FINISHED
	_result = outcome
	finished.emit(_result)


## Writes what only the session knows into a snapshot: the commentary
## level now, the concepts the learner has been through and the praise
## said so far.
func _stamp(mark: HandBoundary) -> HandBoundary:
	mark.commentary = _commentary
	mark.introduced_concepts = _memory.introduced()
	mark.praise_count = _memory.praise_count()
	mark.praise_last = _memory.praise_last()
	# The hand in play. A finished match has none.
	mark.praise_in_hand = 0 if mark.match_over else _memory.praise_in_hand()
	return mark


## Raises the line's evidence, then presents the line under the current
## step ID. Callbacks are accepted only once [param phase_when_presented]
## takes effect. Returns false when a port interrupted the step.
func _show_line(line: LessonLine, phase_when_presented: HandObservation.Phase) -> bool:
	var step_id: int = _step_id
	_current_line = line
	_highlights = line.cards
	_table.raise_highlights(line.cards)
	if not _is_current(step_id):
		return false
	_phase = phase_when_presented
	_lines.present_line(step_id, line)
	return _is_current(step_id)


func _audience_view() -> TableSnapshot:
	return TableSnapshot.audience_view(
		_game.current_round.position(),
		_game.visibility,
		_game.current_round.hand_number,
		_game.totals(),
		_game.current_round.has_leader
	)
