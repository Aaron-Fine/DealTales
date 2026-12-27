# SPDX-License-Identifier: MPL-2.0
class_name TableJournal
extends RefCounted
## A hand-local record. Never retain a view, a seed or a hidden hand.
var game: StringName
var hint_level: int = 0
var assisted: bool = false
var history: Array[String] = []
var review: String = ""
var measures: Dictionary[String,int] = {}
var _weight: int = -1
var _decision: String = ""
var _reply: String = ""
var _ply: int = 0


func _init(key: StringName) -> void:
	game = key
	match key:
		&"hearts":
			add("Penalty points taken", 0)
			add("Queens taken", 0)
		&"cribbage":
			add("Pegging points", 0)
		&"gin":
			add("Knocks", 0)
			add("Gins", 0)
			add("Undercuts against you", 0)


func add(key: String, amount: int = 1) -> void:
	measures[key] = measures.get(key, 0) + amount


func _consider(weight: int, words: String) -> void:
	if weight > _weight:
		_weight = weight
		review = words


func hearts_pick(card: PlayingCard, seen: SeatObservation) -> void:
	_decision = "You played %s." % card.id
	if seen.allowed_cards().size() > 1:
		_decision += " Coach at the time — %s" % HandAdvice.for_play(seen).text


func trick(view: TrickView) -> void:
	var plays: Array[String] = []
	for play: TrickPlay in view.plays:
		var note: String = "%s %s" % [HandText.seat_name(play.seat), play.card.id]
		if play.card.suit != view.led_suit:
			note += " (out of %s)" % HeartsRuleText.suit_name(view.led_suit)
		plays.append(note)
	var line: String = (
		"%d. %s   →   %s took %d"
		% [view.number, ", ".join(plays), HandText.seat_name(view.winner), view.points]
	)
	history.append(line)
	hint_level = 0
	if view.winner == Hearts.Seat.LEARNER:
		add("Penalty points taken", view.points)
		for card: PlayingCard in view.penalty_cards:
			if card.is_queen_of_spades():
				add("Queens taken")
	_consider(view.points, "%s\n%s" % [_decision, line])


func decision(seen: DuelView, move: DuelMove, preferred: DuelChoice) -> void:
	hint_level = 0
	_ply += 1
	var different: bool = move.fingerprint() != preferred.move.fingerprint()
	var weight: int = 3 if different else 0
	if move.kind == CribbageGame.COUNT:
		add("Counts attempted")
		add("Correct counts", int(not different))
		return
	if seen is GinView and move.kind == GinGame.KNOCK:
		weight += 4
	if seen is CassinoView and move.kind == CassinoGame.TAKE:
		weight += CassinoWorth.points_in(CassinoWorth.taken_by(seen as CassinoView, move))
	if seen is CribbageView and move.kind == CribbageGame.PLAY:
		var open: Array[PlayingCard] = (seen as CribbageView).open_cards()
		if not open.is_empty() and open[-1].rank == move.card.rank:
			weight += 4
	_decision = (
		"Decision %d   ·   Your choice — %s\nCoach — %s %s"
		% [
			_ply,
			DuelKit.advice_text(DuelChoice.of(move, &"played")),
			DuelKit.advice_text(preferred),
			preferred.why
		]
	)
	_reply = ""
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


func pages(done: bool) -> Array[RuleReferenceEntry]:
	var rows: Array[RuleReferenceEntry] = []
	if done and not review.is_empty():
		rows.append(
			RuleReferenceEntry.with_rows(
				&"review",
				"Turning point",
				review + "\n\nThe result is hindsight. Judge the choice by what you knew then.",
				[]
			)
		)
	var per_page: int = 4
	for stop: int in range(history.size(), 0, -per_page):
		var first: int = maxi(0, stop - per_page)
		rows.append(
			RuleReferenceEntry.with_rows(
				StringName("notes_%d" % first),
				"Plays %d–%d" % [first + 1, stop],
				"\n\n".join(history.slice(first, stop)),
				[]
			)
		)
	if rows.is_empty():
		rows.append(
			RuleReferenceEntry.with_rows(
				&"empty", "Public plays", "The first public plays will appear here.", []
			)
		)
	return rows
