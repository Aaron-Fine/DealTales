# SPDX-License-Identifier: MPL-2.0
class_name CassinoReasons
extends RefCounted

const Teacher = preload("cassino_teacher.gd")
const K = CassinoPlay.Kind
const TEXT: Dictionary[StringName,String] = {
	&"forced": "This is my only legal play.",
	&"pair": "I can take one loose card of the same rank.",
	&"clear": "This capture clears the table.",
	&"points": "This capture banks at least one card worth points on its own.",
	&"take": "I can add these cards to my pile.",
	&"counted_build": "I can build and all four cards of that value are accounted for.",
	&"build": "I can build and keep a matching card in hand.",
	&"unpaired": "I can trail this card. I know where the other three of its rank are.",
	&"trail": "I can leave this card loose on the table.",
	&"obligation": "I own a build, so I cannot trail."
}


## Audit before commit. Only the auditor may inspect the two concealed zones.
static func holds(game: CassinoRound, choice: Teacher.Decision) -> bool:
	var state: CassinoState = game.state
	var play: CassinoPlay = choice.play
	var result: CassinoResult = CassinoRules.evaluate(state, state.turn, play)
	if not result.allowed or not result.canonical.same_as(play):
		return false
	var cards: Array[PlayingCard] = [play.card]
	cards.append_array(play.loose)
	for pile: CassinoBuild in play.builds:
		cards.append_array(pile.cards())
	if choice.reason == &"build":
		for held: PlayingCard in state.hands[state.turn].cards():
			if held != play.card and CassinoRules.value(held) == play.value:
				cards.append(held)
				break
	if choice.reason in [&"counted_build", &"unpaired"]:
		var number: int = play.value if play.kind == K.BUILD else CassinoRules.value(play.card)
		for card: PlayingCard in PlayingCard.deck():
			if CassinoRules.value(card) == number and not cards.has(card):
				cards.append(card)
	if cards != choice.support:
		return false
	return _claim(state, choice)


static func _claim(state: CassinoState, choice: Teacher.Decision) -> bool:
	var play: CassinoPlay = choice.play
	match choice.reason:
		&"forced":
			return CassinoRules.legal_plays(state, state.turn).size() == 1
		&"pair":
			return (
				play.kind == K.CAPTURE
				and choice.support.size() == 2
				and play.card.rank == choice.support[1].rank
				and play.builds.is_empty()
			)
		&"clear":
			return (
				play.kind == K.CAPTURE
				and play.loose.size() == state.loose.size()
				and play.builds.size() == state.builds.size()
			)
		&"points":
			for card: PlayingCard in choice.support:
				if card.id in [&"TD", &"2S"] or card.rank == PlayingCard.Rank.ACE:
					return play.kind == K.CAPTURE
		&"take":
			return play.kind == K.CAPTURE
	return _non_capture(state, choice)


static func _non_capture(state: CassinoState, choice: Teacher.Decision) -> bool:
	var play: CassinoPlay = choice.play
	match choice.reason:
		&"build", &"counted_build":
			for card: PlayingCard in state.hands[state.turn].cards():
				if card != play.card and CassinoRules.value(card) == play.value:
					return (
						play.kind == K.BUILD
						and (choice.reason == &"build" or _accounted(state, play.value))
					)
		&"trail":
			return play.kind == K.TRAIL
		&"unpaired":
			return play.kind == K.TRAIL and _accounted(state, CassinoRules.value(play.card))
		&"obligation":
			for pile: CassinoBuild in state.builds:
				if pile.owner == state.turn:
					return true
	return false


static func _accounted(state: CassinoState, number: int) -> bool:
	var hidden: Array[PlayingCard] = state.hands[1 - state.turn].cards()
	hidden.append_array(state.stock)
	for card: PlayingCard in hidden:
		if CassinoRules.value(card) == number:
			return false
	return true
