# SPDX-License-Identifier: MPL-2.0
class_name DuelSession
extends RefCounted
## Runs one match of a two-player game for a scene or a host.
##
## The scene pulls. It asks [method next] for one [DuelBeat] at a time,
## shows it in its own time and asks again. When [method next] returns null
## the session waits: for the learner's move through [method offer], or for
## [method deal_next] once a deal is counted. Nothing here waits on a
## callback, so there is no stale one to guard against. A scene that stops
## asking simply stops the match, and a new session starts clean.
##
## The rules stay in the [DuelGame], what a side may know in its
## [DuelView] and the judgment in the [DuelJudge]. The session decides
## only what is said and when, by the [enum Commentary.Level].

const BIG_MOMENTS: Array[StringName] = [&"show", &"ending", &"tally"]

var setup: DuelSetup
var commentary: Commentary.Level = Commentary.Level.FULL
## Lessons given so far, the ones from the setup included.
var introduced: Array[StringName] = []
var cues: Array[StringName] = []

var _game: DuelGame
var _other: DuelStrategy
var _coach: DuelStrategy
var _judge: DuelJudge
var _queue: Array[DuelBeat] = []
var _best: Array[int] = [0, 0]
var _started: bool = false
var _greeted: bool = false
## True once advice was asked for the move now to be made.
var _advised: bool = false


func _init(match_setup: DuelSetup, with_audience: bool = true) -> void:
	setup = match_setup
	commentary = setup.commentary
	introduced = setup.introduced.duplicate()
	_game = DuelKit.game_for(setup.rules, setup.seed_value)
	_game.with_audience = with_audience
	_game.face_up = setup.face_up
	var own_way: DuelProfile = setup.opponent_profile
	if own_way == null or own_way.game != setup.rules.game:
		own_way = DuelKit.profile(setup.rules.game, setup.opponent)
	_other = DuelPlanner.new(own_way)
	_coach = DuelKit.strategy(setup.rules.game, Duel.Character.EMILY)
	_judge = DuelKit.judge(setup.rules.game)


#region What a scene reads


func opponent_name() -> String:
	return setup.name_of_opponent()


## The learner's view, with the other hand when the hands are face up.
func view() -> DuelView:
	return _game.audience_view()


## The learner's view as a player at a real table has it, whatever is
## shown: what somebody playing in the learner's place decides from.
func view_for_stand_in() -> DuelView:
	return _game.view(Duel.Seat.LEARNER)


func rules() -> DuelRules:
	return _game.rules.copy()


func scores() -> Array[int]:
	return _game.scores.duplicate()


func deal_points() -> Array[int]:
	return _game.deal_points.duplicate()


## True when the learner has to move now.
func is_learners_turn() -> bool:
	return (
		_started
		and _queue.is_empty()
		and not _game.is_deal_over()
		and _game.to_act() == Duel.Seat.LEARNER
	)


## True when a deal is counted and everything about it was told.
func is_deal_over() -> bool:
	return _queue.is_empty() and _game.is_deal_over()


func is_match_over() -> bool:
	return _queue.is_empty() and _game.is_match_over()


## Null until the match is over.
func result() -> DuelResult:
	if not _game.is_match_over():
		return null
	var made: DuelResult = DuelResult.new()
	made.game = setup.rules.game
	made.opponent = setup.opponent
	made.opponent_name = setup.name_of_opponent()
	made.winner = _game.winner()
	made.scores = scores()
	made.deals = _game.deal_number
	made.best = _best.duplicate()
	made.seed_value = setup.seed_value
	made.cues = cues.duplicate()
	return made


## A setup that goes on from the start of the deal in play, or from the
## next one when this one is counted. Null once the match is over, or
## before it began. The host's own: it names every card.
func to_resume() -> DuelSetup:
	if not _started or _game.is_match_over():
		return null
	var later: DuelSetup = DuelSetup.new()
	later.rules = rules()
	later.seed_value = setup.seed_value
	later.opponent = setup.opponent
	later.opponent_name = setup.opponent_name
	later.opponent_profile = setup.opponent_profile
	later.face_up = setup.face_up
	later.commentary = commentary
	later.introduced = introduced.duplicate()
	later.mark = _game.start_of_deal()
	return later


#endregion

#region What a scene asks for


## The next thing to show, or null when it is the learner's turn or the
## deal is over. A lesson counts as given once it is handed over here.
func next() -> DuelBeat:
	if _queue.is_empty():
		_go_on()
	if _queue.is_empty():
		return null
	var beat: DuelBeat = _queue.pop_front()
	if beat.line != null and beat.line.kind == DuelLine.Kind.LESSON:
		introduced.append(beat.line.key)
	return beat


## Whether the learner may do this now. Changes nothing.
func check(move: DuelMove) -> DuelCheck:
	if not is_learners_turn():
		return DuelCheck.no(&"not_your_turn", "It is not your turn yet.")
	return _named(_game.check(Duel.Seat.LEARNER, move))


## Makes the learner's move when it is allowed. A refusal changes nothing.
func offer(move: DuelMove) -> DuelCheck:
	var answer: DuelCheck = check(move)
	if not answer.allowed:
		return answer
	var verdict: DuelVerdict = DuelVerdict.none()
	if commentary == Commentary.Level.FULL:
		var seen: DuelView = _game.view(Duel.Seat.LEARNER)
		verdict = _judge.judge(seen, move)
		# A local scoring opportunity may be a deliberate sacrifice.
		if verdict.kind == DuelVerdict.Kind.REMARK:
			var preferred: DuelChoice = _coach.choose(seen)
			if preferred.move.fingerprint() == move.fingerprint():
				verdict = DuelVerdict.none()
	# A move somebody else suggested earns its maker no praise.
	if _advised and verdict.kind == DuelVerdict.Kind.PRAISE:
		verdict = DuelVerdict.none()
	_advised = false
	var events: Array[DuelEvent] = _game.commit(Duel.Seat.LEARNER, move)
	for index: int in range(events.size()):
		_enqueue(events[index])
		if index == 0 and verdict.kind != DuelVerdict.Kind.NONE:
			_say_verdict(verdict)
	return answer


## What Emily would do in the learner's place and why, from the learner's
## own view. Null when it is not the learner's turn. Changes no card.
func advise() -> DuelChoice:
	if not is_learners_turn():
		return null
	_advised = true
	return _coach.choose(_game.view(Duel.Seat.LEARNER))


## Deals the next hand once the last one is counted.
func deal_next() -> void:
	if is_deal_over() and not _game.is_match_over():
		_enqueue_all(_game.deal_next())


## Deals the hand in play again from its first card.
func deal_again() -> void:
	if not _started or _game.is_match_over():
		return
	_queue.clear()
	_advised = false
	_enqueue_all(_game.deal_again())


#endregion


func _go_on() -> void:
	if not _started:
		_started = true
		if setup.mark != null:
			_enqueue_all(_game.go_on_from(setup.mark))
		else:
			_enqueue_all(_game.deal_next())
		return
	if _game.is_deal_over():
		return
	if _game.to_act() == Duel.Seat.LEARNER:
		for topic: StringName in _game.teachable():
			_teach(StringName("turn_%s" % topic))
		return
	var choice: DuelChoice = _other.choose(_game.view(Duel.Seat.OPPONENT))
	if setup.face_up and choice.notable:
		_say_reason(choice, choice.why)
	var events: Array[DuelEvent] = _game.commit(Duel.Seat.OPPONENT, choice.move)
	for index: int in range(events.size()):
		_enqueue(events[index])
		# A character says one thing at a time. What it feels goes first.
		var reacts: bool = DuelReactions.key_for(events[index]) != &""
		if index == 0 and not setup.face_up and choice.notable and not reacts:
			_say_reason(choice, choice.public_why)


func _enqueue_all(events: Array[DuelEvent]) -> void:
	for event: DuelEvent in events:
		_enqueue(event)


func _enqueue(event: DuelEvent) -> void:
	event.text = _with_name(event.text)
	if event.kind in BIG_MOMENTS:
		_best[event.side] = maxi(_best[event.side], event.points)
	_queue.append(DuelBeat.happened(event))
	if event.kind == &"deal":
		_teach(&"intro")
	if not _greeted:
		_greeted = true
		_react(&"greet")
	_teach(StringName("after_%s" % event.kind))
	var cue: StringName = DuelReactions.key_for(event)
	if cue != &"":
		_react(cue)


func _teach(topic: StringName) -> void:
	if commentary == Commentary.Level.OFF:
		return
	var concept: StringName = StringName("%s_%s" % [Duel.GAME_KEYS[setup.rules.game], topic])
	if introduced.has(concept) or _is_queued(concept):
		return
	var text: String = DuelLessons.text(concept, _game.rules)
	if text.is_empty():
		return
	var line: DuelLine = DuelLine.new()
	line.key = concept
	line.text = _with_name(text)
	_queue.append(DuelBeat.said(line))


func _is_queued(concept: StringName) -> bool:
	for beat: DuelBeat in _queue:
		if beat.line != null and beat.line.key == concept:
			return true
	return false


func _say_verdict(verdict: DuelVerdict) -> void:
	var line: DuelLine = DuelLine.new()
	line.kind = DuelLine.Kind.VERDICT
	line.key = verdict.reason
	line.text = verdict.text
	line.cards = verdict.cards
	line.is_praise = verdict.kind == DuelVerdict.Kind.PRAISE
	_queue.append(DuelBeat.said(line))


func _say_reason(choice: DuelChoice, text: String) -> void:
	if commentary != Commentary.Level.FULL or text.is_empty():
		return
	var line: DuelLine = DuelLine.new()
	line.kind = DuelLine.Kind.REASON
	line.key = choice.reason
	line.speaker = opponent_name()
	line.text = _with_name(text)
	line.cards = choice.cards if setup.face_up else ([] as Array[PlayingCard])
	_queue.append(DuelBeat.said(line))


func _react(cue: StringName) -> void:
	cues.append(cue)
	if commentary != Commentary.Level.FULL:
		return
	var line: DuelLine = DuelLine.new()
	line.kind = DuelLine.Kind.REACTION
	line.key = cue
	line.speaker = opponent_name()
	line.character = setup.opponent
	_queue.append(DuelBeat.said(line))


func _named(answer: DuelCheck) -> DuelCheck:
	answer.text = _with_name(answer.text)
	return answer


func _with_name(text: String) -> String:
	return text.replace(DuelText.OPPONENT, opponent_name())
