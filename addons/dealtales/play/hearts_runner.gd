# SPDX-License-Identifier: MPL-2.0
class_name HeartsRunner
extends RefCounted
## Plays a whole match with no scene and no ports and returns the same
## [MatchResult] a session would.
##
## The three bots play their seats. The learner's seat follows a script of
## actions, taken in order each time the learner must pass or play. When
## the script runs out, the learner's seat is played by the same bot
## strategy. A scripted action the rules refuse stops the run.

## Why the last run returned null. Empty after a completed run.
var failure: String = ""
## The setup report of the last run.
var report: SetupReport


## Returns null for an invalid setup or a refused scripted action, and
## says why in [member failure].
func run(setup: HandSetup, learner_actions: Array[HandAction] = []) -> MatchResult:
	failure = ""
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
	return game.result() if failure == "" else null


func _play_hand(game: HeartsGame, script: Array[HandAction]) -> void:
	var hand: HeartsRound = game.current_round
	if hand.phase == HeartsRound.Phase.PASSING:
		var bots: Array[Hearts.Seat] = [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]
		game.submit_bot_passes(bots)
		var passed: Array[PlayingCard] = game.bot_pass(Hearts.Seat.LEARNER).cards
		if not script.is_empty():
			var scripted_pass: HandAction = script.pop_front()
			passed = scripted_pass.cards
		var verdict: PassResult = hand.submit_pass(Hearts.Seat.LEARNER, passed)
		if not verdict.allowed:
			failure = "%s: pass refused, %s" % [game.hand_id, _reason(verdict.reason)]
			return
		hand.exchange()
	while hand.phase == HeartsRound.Phase.PLAYING:
		var seat: Hearts.Seat = hand.turn
		var card: PlayingCard = null
		if Hearts.is_learner(seat) and not script.is_empty():
			var scripted_play: HandAction = script.pop_front()
			var cards: Array[PlayingCard] = scripted_play.cards
			card = cards[0] if cards.size() == 1 else null
		else:
			card = game.bot_play(seat).card
		var result: RuleResult = hand.play(seat, card)
		if not result.allowed:
			failure = "%s: %s refused, %s" % [game.hand_id, card, _reason(result.reason)]
			return
		if hand.is_trick_complete():
			game.settle_trick()


func _reason(reason: Hearts.RuleReason) -> String:
	return String(Hearts.rule_reason_key(reason))
