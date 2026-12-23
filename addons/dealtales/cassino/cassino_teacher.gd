# SPDX-License-Identifier: MPL-2.0
class_name CassinoTeacher
extends RefCounted

enum Profile { MATCHER, COMBINER, COUNTER }

const Observation = preload("cassino_observation.gd")
const Memory = preload("cassino_memory.gd")
const K = CassinoPlay.Kind


class Decision:
	var play: CassinoPlay
	var reason: StringName
	var support: Array[PlayingCard]

	func _init(choice: CassinoPlay, why: StringName) -> void:
		play = choice
		reason = why
		support = [choice.card]
		support.append_array(choice.loose)
		for pile: CassinoBuild in choice.builds:
			support.append_array(pile.cards())


static func choose(seen: Observation, profile: Profile) -> Decision:
	var options: Array[CassinoPlay] = seen.options()
	if options.size() == 1:
		return Decision.new(options[0], &"forced")
	if profile == Profile.MATCHER:
		return _match(options)
	var memory: Memory = Memory.new(seen) if profile == Profile.COUNTER else null
	var best: CassinoPlay = null
	var high: int = -100000
	for play: CassinoPlay in options:
		var score: int = _priority(play, seen, memory)
		if score > high:
			high = score
			best = play
	return _explain(best, memory, seen)


static func _explain(best: CassinoPlay, memory: Memory, seen: Observation) -> Decision:
	if best.kind == K.CAPTURE:
		if best.loose.size() == seen.loose.size() and best.builds.size() == seen.builds.size():
			return Decision.new(best, &"clear")
		return Decision.new(best, &"points" if _weight(best) >= 100 else &"take")
	return _explain_table(best, memory, seen)


static func _explain_table(best: CassinoPlay, memory: Memory, seen: Observation) -> Decision:
	if best.kind == K.BUILD:
		if memory and memory.unseen(best.value) == 0:
			return _counted(best, &"counted_build", best.value)
		var decision: Decision = Decision.new(best, &"build")
		for held: PlayingCard in seen.hand:
			if held != best.card and CassinoRules.value(held) == best.value:
				decision.support.append(held)
				break
		return decision
	if memory and memory.unseen(CassinoRules.value(best.card)) == 0:
		return _counted(best, &"unpaired", CassinoRules.value(best.card))
	return Decision.new(best, &"trail")


static func _counted(play: CassinoPlay, reason: StringName, number: int) -> Decision:
	var decision: Decision = Decision.new(play, reason)
	for suit: PlayingCard.Suit in PlayingCard.all_suits():
		var card: PlayingCard = PlayingCard.of(
			suit, (14 if number == 1 else number) as PlayingCard.Rank
		)
		if not decision.support.has(card):
			decision.support.append(card)
	return decision


static func _match(options: Array[CassinoPlay]) -> Decision:
	var take: CassinoPlay = null
	var trail: CassinoPlay = null
	for play: CassinoPlay in options:
		if play.kind == K.CAPTURE and play.loose.size() == 1 and play.builds.is_empty():
			if take == null or CassinoRules.value(play.card) > CassinoRules.value(take.card):
				take = play
		if play.kind == K.TRAIL:
			if trail == null or CassinoRules.value(play.card) < CassinoRules.value(trail.card):
				trail = play
	if take:
		return Decision.new(take, &"pair")
	if trail:
		return Decision.new(trail, &"trail")
	return Decision.new(options[0], &"obligation")


static func _priority(play: CassinoPlay, seen: Observation, memory: Memory) -> int:
	var n: int = CassinoRules.value(play.card)
	if play.kind == K.CAPTURE:
		var clear: bool = (
			play.loose.size() == seen.loose.size() and play.builds.size() == seen.builds.size()
		)
		if memory and clear and seen.rules.sweeps:
			return 20000 + _weight(play)
		return 10000 + _weight(play)
	if play.kind == K.BUILD:
		return _build_priority(play, seen, memory)
	return -n - _card_weight(play.card)


static func _build_priority(play: CassinoPlay, seen: Observation, memory: Memory) -> int:
	for pile: CassinoBuild in seen.builds:
		if pile.owner != seen.seat and pile.value == play.value:
			return -5000
	if memory:
		if seen.deal == 6 and memory.unseen(play.value) > 0:
			return -4000
		return 10030 + (_weight(play) >> 1) - 12 * memory.unseen(play.value)
	return 500 + _weight(play)


static func _weight(play: CassinoPlay) -> int:
	var score: int = _card_weight(play.card)
	for card: PlayingCard in play.loose:
		score += _card_weight(card)
	for pile: CassinoBuild in play.builds:
		for card: PlayingCard in pile.cards():
			score += _card_weight(card)
	return score


static func _card_weight(card: PlayingCard) -> int:
	var points: int = 0
	if card.id == &"TD":
		points = 2
	elif card.id == &"2S" or card.rank == PlayingCard.Rank.ACE:
		points = 1
	return 100 * points + (4 if card.suit == PlayingCard.Suit.SPADES else 1)
