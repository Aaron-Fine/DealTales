# SPDX-License-Identifier: MPL-2.0
class_name CassinoObservation
extends RefCounted
## Builds and settled plays are public records, replaced on change.
var seat: int
var hand: Array[PlayingCard]
var loose: Array[PlayingCard]
var builds: Array[CassinoBuild]
var taken: Array[CardList]
var history: Array[CassinoPlay]
var rules: CassinoRulesSnapshot
var totals: Array[int]
var sweeps: Array[int]
var last_capturer: int
var dealer: int
var deal: int


func _init(game: CassinoRound, scores: Array[int] = [0, 0]) -> void:
	var state: CassinoState = game.state
	seat = state.turn
	hand = state.hands[seat].cards()
	loose = state.loose.duplicate()
	builds = state.builds.duplicate()
	taken = [state.taken[0].copy(), state.taken[1].copy()]
	history = game.history.duplicate()
	rules = state.rules
	totals = scores.duplicate()
	sweeps = state.sweeps.duplicate()
	last_capturer = state.last_capturer
	dealer = game.dealer
	deal = state.deal


func options() -> Array[CassinoPlay]:
	var table: CassinoState = CassinoState.new(rules)
	table.turn = seat
	table.hands[seat] = CardList.new(hand)
	table.loose = loose
	table.builds = builds
	return CassinoRules.legal_plays(table, seat)


func fingerprint() -> String:
	var fields: PackedStringArray = PackedStringArray(
		[
			str(seat),
			str(dealer),
			str(deal),
			str(last_capturer),
			str(sweeps),
			str(totals),
			str(rules.raise_own),
			str(rules.sweeps),
			CardList.new(hand).ids(),
			CardList.new(loose).ids(),
			taken[0].ids(),
			taken[1].ids(),
			_piles(builds)
		]
	)
	for play: CassinoPlay in history:
		fields.append(
			(
				"%d/%s/%d/%s/%s"
				% [
					play.kind,
					play.card.id,
					play.value,
					CardList.new(play.loose).ids(),
					_piles(play.builds)
				]
			)
		)
	return "|".join(fields)


func _piles(items: Array[CassinoBuild]) -> String:
	var result: PackedStringArray = []
	for pile: CassinoBuild in items:
		var groups: PackedStringArray = []
		for group: CardList in pile.groups:
			groups.append(group.ids())
		result.append("%d:%d:%s" % [pile.owner, pile.value, "+".join(groups)])
	return ",".join(result)
