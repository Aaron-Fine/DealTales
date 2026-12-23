# SPDX-License-Identifier: MPL-2.0
class_name CassinoRound
extends RefCounted

var state: CassinoState
var dealer: int
var finished: bool:
	get:
		return state.turn == -1


func _init(
	random: DealRandom,
	dealer_seat: int = 1,
	rules: CassinoRulesSnapshot = CassinoRuleset.new().snapshot()
) -> void:
	dealer = dealer_seat
	state = CassinoState.new(rules)
	state.stock = random.shuffled_deck()
	state.stock.reverse()
	_deal()


func _deal() -> void:
	state.deal += 1
	state.turn = 1 - dealer
	for pair: int in 2:
		_draw_pair(state.hands[state.turn])
		if state.deal == 1:
			for index: int in 2:
				var card: PlayingCard = state.stock.pop_back()
				state.loose.append(card)
		_draw_pair(state.hands[dealer])


func _draw_pair(hand: CardList) -> void:
	for index: int in 2:
		var card: PlayingCard = state.stock.pop_back()
		hand.add(card)


func commit(seat: int, play: CassinoPlay) -> CassinoResult:
	var result: CassinoResult = CassinoRules.evaluate(state, seat, play)
	if not result.allowed:
		return result
	state.hands[seat].remove(play.card)
	for card: PlayingCard in play.loose:
		state.loose.erase(card)
	for pile: CassinoBuild in play.builds:
		state.builds.erase(pile)
	match play.kind:
		CassinoPlay.Kind.TRAIL:
			state.loose.append(play.card)
		CassinoPlay.Kind.CAPTURE:
			_capture(seat, play)
		CassinoPlay.Kind.BUILD:
			var joined: CassinoBuild = state.build_at(play.value)
			if joined != null:
				state.builds.erase(joined)
			state.builds.append(result.formed)
	state.turn = 1 - seat
	if state.hands[0].size() + state.hands[1].size() == 0:
		if state.stock.is_empty():
			_finish()
		else:
			_deal()
	return result


func _capture(seat: int, play: CassinoPlay) -> void:
	state.last_capturer = seat
	var won: CardList = state.taken[seat]
	won.add(play.card)
	for card: PlayingCard in play.loose:
		won.add(card)
	for pile: CassinoBuild in play.builds:
		for card: PlayingCard in pile.cards():
			won.add(card)
	if state.loose.is_empty() and state.builds.is_empty():
		state.sweeps[seat] += 1


func _finish() -> void:
	state.turn = -1
	if state.last_capturer < 0:
		return
	for card: PlayingCard in state.loose:
		state.taken[state.last_capturer].add(card)
	state.loose.clear()
