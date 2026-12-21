# SPDX-License-Identifier: MPL-2.0
class_name HeartsRunner
extends RefCounted
## Plays a whole match with no scene and no ports and returns the same
## [MatchResult] a session would.
##
## The three bots play their seats. The learner's seat follows a script of
## actions, taken in order each time the learner must pass or play. When
## the script runs out, the learner's seat is played by the same bot
## strategy. A scripted action that is not the learner's, is not of the kind
## now due, or that the rules refuse stops the run.

## Why the last run returned null. Empty after a completed run.
var failure: String = ""
## The setup report of the last run.
var report: SetupReport
## The host's snapshot after each hand of the last run, the last one
## after the match. Host side only.
var boundaries: Array[HandBoundary] = []


## Returns null for an invalid setup or a refused scripted action, and
## says why in [member failure].
func run(setup: HandSetup, learner_actions: Array[HandAction] = []) -> MatchResult:
	failure = ""
	# A run that is refused leaves nothing of the run before it.
	boundaries.clear()
	var game: HeartsGame = HeartsGame.new()
	report = game.prepare(setup)
	if not report.is_ok():
		failure = "invalid setup: %s" % str(report.issues)
		return null
	var script: Array[HandAction] = learner_actions.duplicate()
	game.begin_hand()
	while failure == "":
		_play_hand(game, script)
		if failure != "" or game.is_match_over():
			break
		game.advance()
		boundaries.append(game.boundary())
	if failure != "":
		return null
	var outcome: MatchResult = game.result()
	boundaries.append(outcome.boundary)
	return outcome


func _play_hand(game: HeartsGame, script: Array[HandAction]) -> void:
	var hand: HeartsRound = game.current_round
	if hand.phase == HeartsRound.Phase.PASSING:
		var bots: Array[Hearts.Seat] = [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]
		game.submit_bot_passes(bots)
		var passed: Array[PlayingCard] = game.bot_pass(Hearts.Seat.LEARNER).cards
		if not script.is_empty():
			var scripted_pass: HandAction = script.pop_front()
			if not _fits(game, scripted_pass, HandAction.Kind.PASS):
				return
			passed = scripted_pass.cards
		var verdict: PassResult = hand.submit_pass(Hearts.Seat.LEARNER, passed)
		if not verdict.allowed:
			failure = "%s: pass refused, %s" % [game.hand_id, _reason(verdict.reason)]
			return
		hand.exchange()
	while hand.phase == HeartsRound.Phase.PLAYING:
		var seat: Hearts.Seat = hand.turn
		var card: PlayingCard = null
		var decision: PlayDecision = null
		if Hearts.is_learner(seat) and not script.is_empty():
			var scripted_play: HandAction = script.pop_front()
			if not _fits(game, scripted_play, HandAction.Kind.PLAY):
				return
			card = scripted_play.cards[0]
		else:
			decision = game.bot_play(seat)
			card = decision.card
		var result: RuleResult = game.play(seat, card, decision)
		if not result.allowed:
			failure = "%s: %s refused, %s" % [game.hand_id, card, _reason(result.reason)]
			return
		# Nobody watches a run, so each beat is handed out at the moment
		# a session would hand it out: after the play, after the trick and
		# after the score. The ledger in a snapshot is then the session's.
		game.take_beat(NarrativeCue.Release.AFTER_PLAY)
		if hand.is_trick_complete():
			game.settle_trick()
			game.take_beat(NarrativeCue.Release.AFTER_TRICK)
	if game.scored != null:
		game.take_beat(NarrativeCue.Release.AFTER_SCORE_DISPLAY)


## A scripted action must be the learner's, of the kind now due, and a play
## must name exactly one card. Anything else stops the run and says why.
func _fits(game: HeartsGame, action: HandAction, due: HandAction.Kind) -> bool:
	var due_name: String = "pass" if due == HandAction.Kind.PASS else "play"
	if action == null:
		failure = "%s: a %s is due but the script holds no action" % [game.hand_id, due_name]
	elif action.seat != Hearts.Seat.LEARNER:
		failure = (
			"%s: a learner %s is due but the script names %s"
			% [game.hand_id, due_name, Hearts.seat_key(action.seat)]
		)
	elif action.kind != due:
		failure = "%s: a %s is due but the script holds '%s'" % [game.hand_id, due_name, action]
	elif due == HandAction.Kind.PLAY and action.cards.size() != 1:
		failure = "%s: a play names one card, the script holds '%s'" % [game.hand_id, action]
	return failure == ""


func _reason(reason: Hearts.RuleReason) -> String:
	return String(Hearts.rule_reason_key(reason))
