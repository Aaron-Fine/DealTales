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
var _had_choice: bool = false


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
	var options: int = seen.allowed_cards().size()
	_had_choice = options > 1
	if _had_choice:
		var advice: HandAdvice = HandAdvice.for_play(seen)
		var label: String = "Coach agrees" if advice.cards.has(card) else "Alternative"
		_decision += " %d legal choices.\n%s — %s" % [options, label, advice.text]
	else:
		_decision += " It was the only legal card."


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
	# A costly forced play is no more instructive than a genuine decision.
	# Reserve weight zero for the rare hand in which no choice existed.
	_consider(1 + view.points if _had_choice else 0, "%s\n%s" % [_decision, line])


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
