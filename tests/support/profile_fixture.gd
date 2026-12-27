# SPDX-License-Identifier: MPL-2.0
class_name ProfileFixture
extends RefCounted
## A position as one seat observes it, written out for the profile tests:
## the seat's hand, the tricks already played and the open trick. Expected
## cards and reasons stay in the tests.
##
## A trick is written "W:2C E:5C L:AC J:9C", one play per seat in the order
## played. The history counts as complete, as in a dealt hand, so a card
## that is neither played nor held is in some other hand.

const SEATS: Dictionary[String, Hearts.Seat] = {
	"W": Hearts.Seat.WILLIAM,
	"E": Hearts.Seat.EMILY,
	"L": Hearts.Seat.LEARNER,
	"J": Hearts.Seat.JAMES,
}


static func plays(text: String) -> Array[TrickPlay]:
	var found: Array[TrickPlay] = []
	for part: String in text.split(" ", false):
		var seat: Hearts.Seat = SEATS[part.get_slice(":", 0)]
		found.append(TrickPlay.new(seat, PlayingCard.from_id(StringName(part.get_slice(":", 1)))))
	return found


## What [param seat] observes holding [param hand] after the given settled
## tricks, with [param open_trick] on the table. Hearts count as broken
## once a heart is in a settled trick.
## A history that breaks the rule of following suit, or deals a card
## twice, is refused: an error is raised and null returned, so the test
## that wrote it fails.
static func observation(
	seat: Hearts.Seat,
	hand: String,
	settled: Array[String],
	open_trick: String = "",
	ruleset: HeartsRuleset = null
) -> SeatObservation:
	var wrong: Array[String] = problems(seat, hand, settled, open_trick)
	if not wrong.is_empty():
		push_error("ProfileFixture: no hand can reach this position: %s" % ", ".join(wrong))
		return null
	var rules: HeartsRules = HandTestSupport.rules(ruleset)
	var tricks: Array[TrickResult] = []
	var broken: bool = false
	for text: String in settled:
		var trick: TrickResult = rules.settle_trick(plays(text))
		tricks.append(trick)
		for card: PlayingCard in trick.penalty_cards:
			broken = broken or card.is_heart()
	var on_table: Array[TrickPlay] = plays(open_trick)
	var piles: Array[CardList] = [CardList.new(), CardList.new(), CardList.new(), CardList.new()]
	piles[seat] = CardList.new(HandTestSupport.cards(hand))
	var leader: Hearts.Seat = seat
	for play: TrickPlay in on_table:
		piles[play.seat].add(play.card)
	if not on_table.is_empty():
		leader = on_table[0].seat
	var state: HeartsState = HeartsState.new(
		&"test.profile", piles, leader, broken, settled.is_empty()
	)
	for play: TrickPlay in on_table:
		rules.commit_play(state, play.seat, play.card)
	var knowledge: HandKnowledge = HandKnowledge.new(4, Hearts.PassDirection.HOLD, false)
	# The points of the settled tricks, as every seat has seen them fall.
	var tally: HeartsState = state.duplicate_state()
	for trick: TrickResult in tricks:
		tally.capture(trick)
	knowledge.with_public(tally, tricks)
	var seen: SeatObservation = (
		SeatObservation
		. new(seat, state.hand(seat), state.trick(), rules.evaluate(state, seat))
		. with_knowledge(knowledge)
	)
	if rules.bars_penalties(state):
		seen.with_barred_penalties()
	return seen


## Why no real hand can reach the position, or nothing. A seat that played
## another suit than the one led had none of it, so it plays none of it
## later and, if it is the observing seat, holds none of it now. No card
## appears twice.
static func problems(
	seat: Hearts.Seat, hand: String, settled: Array[String], open_trick: String = ""
) -> Array[String]:
	var found: Array[String] = []
	var used: Dictionary[StringName, bool] = {}
	# For each seat, the suits it has shown it does not hold.
	var voids: Array[Array] = [[], [], [], []]
	var tricks: Array[String] = settled.duplicate()
	if open_trick != "":
		tricks.append(open_trick)
	for index: int in range(tricks.size()):
		var trick: Array[TrickPlay] = plays(tricks[index])
		for play: TrickPlay in trick:
			if used.has(play.card.id):
				found.append("%s is played twice" % play.card.id)
			used[play.card.id] = true
			if voids[play.seat].has(play.card.suit):
				found.append(
					(
						"trick %d: seat %d plays %s after showing it has none of the suit"
						% [index + 1, play.seat, play.card.id]
					)
				)
			if (
				play.card.suit != trick[0].card.suit
				and not voids[play.seat].has(trick[0].card.suit)
			):
				voids[play.seat].append(trick[0].card.suit)
	for card: PlayingCard in HandTestSupport.cards(hand):
		if used.has(card.id):
			found.append("%s is held and was played" % card.id)
		if voids[seat].has(card.suit):
			found.append("seat %d holds %s after showing it has none of the suit" % [seat, card.id])
	return found


## "9H discard_heart", the card and the reason key of a profile's choice.
static func choice(kind: StrategyProfile.Kind, seen: SeatObservation) -> String:
	var decision: PlayDecision = StrategyProfile.strategy(kind).choose(seen)
	return "%s %s" % [decision.card.id, Hearts.strategy_reason_key(decision.reason)]


## The three profiles' choices, casual, positional, card tracking.
static func choices(seen: SeatObservation) -> Array[String]:
	var found: Array[String] = []
	for kind: StrategyProfile.Kind in StrategyProfile.kinds():
		found.append(choice(kind, seen))
	return found
