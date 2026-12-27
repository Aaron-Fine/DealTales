# SPDX-License-Identifier: MPL-2.0
class_name DuelJournal
extends TableJournal
## Keep the two-player game implementations out of the Hearts script graph.

var _reply: String = ""
var _ply: int = 0


func decision(seen: DuelView, move: DuelMove, preferred: DuelChoice) -> void:
	hint_level = 0
	_ply += 1
	_decision = ""
	_reply = ""
	var different: bool = move.fingerprint() != preferred.move.fingerprint()
	var weight: int = 3 if different else 0
	if move.kind == CribbageGame.COUNT:
		add("Counts attempted")
		add("Correct counts", int(not different))
		return
	if preferred.reason == &"forced":
		return
	if seen is GinView and move.kind == GinGame.KNOCK:
		weight += 4
	if seen is CassinoView and move.kind == CassinoGame.TAKE:
		weight += CassinoWorth.points_in(CassinoWorth.taken_by(seen as CassinoView, move))
	if seen is CribbageView and move.kind == CribbageGame.PLAY:
		var open: Array[PlayingCard] = (seen as CribbageView).open_cards()
		if not open.is_empty() and open[-1].rank == move.card.rank:
			weight += 4
	var chosen: String = DuelKit.advice_text(DuelChoice.of(move, &"played"))
	_decision = "Decision %d   ·   Your choice — %s" % [_ply, chosen]
	if seen is CribbageView and move.kind == CribbageGame.PLAY:
		_decision += " Count before play: %d." % (seen as CribbageView).count
	elif seen is GinView:
		_decision += " Stock: %d." % (seen as GinView).stock_count
	elif seen is CassinoView and move.kind == CassinoGame.TAKE:
		var pile: Array[PlayingCard] = CassinoWorth.taken_by(seen as CassinoView, move)
		_decision += " %d cards including yours." % pile.size()
	if different:
		_decision += "\nAlternative — %s %s" % [DuelKit.advice_text(preferred), preferred.why]
	else:
		_decision += "\nCoach agrees. " + preferred.why
	_consider(weight, _decision)


func record(event: DuelEvent) -> void:
	if event.kind == &"deal" or event.text.is_empty():
		return
	history.append(event.text)
	if event.kind in [&"peg", &"go"] and event.side == Duel.Seat.LEARNER:
		add("Pegging points", event.points)
	if not _decision.is_empty() and event.side == Duel.Seat.OPPONENT and _reply.is_empty():
		_reply = event.text
		if review == _decision:
			review += "\nWhat happened next — " + _reply
		if event.points > 0:
			_consider(event.points + 2, _decision + "\nWhat happened next — " + _reply)


func finish(seen: DuelView) -> void:
	if seen is CassinoView:
		var table: CassinoView = seen as CassinoView
		add("Sweeps", table.sweeps[0])
		add("Majorities by count", int(table.taken[0].size() > 26))
		add("Cards captured", table.taken[0].size())
	elif seen is GinView:
		var end: GinEnding = (seen as GinView).ending
		if end != null and end.knocker == Duel.Seat.LEARNER:
			add("Knocks")
			add("Deadwood at knock", end.deadwood_of(Duel.Seat.LEARNER))
			add("Gins", int(end.is_gin))
			add("Undercuts against you", int(end.is_undercut))
