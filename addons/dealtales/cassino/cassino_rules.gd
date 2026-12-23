# SPDX-License-Identifier: MPL-2.0
class_name CassinoRules
extends RefCounted

const R = CassinoResult.Reason
const K = CassinoPlay.Kind


static func value(card: PlayingCard) -> int:
	return 1 if card.rank == PlayingCard.Rank.ACE else card.rank


static func evaluate(state: CassinoState, seat: int, play: CassinoPlay) -> CassinoResult:
	if seat != state.turn or seat < 0 or seat > 1:
		return CassinoResult.new(R.TURN, play)
	if play == null or not state.hands[seat].has(play.card):
		return CassinoResult.new(R.NOT_HELD, play)
	for i: int in play.loose.size():
		if not state.loose.has(play.loose[i]) or play.loose.find(play.loose[i]) != i:
			return CassinoResult.new(R.SELECTION, play)
	for i: int in play.builds.size():
		if not state.builds.has(play.builds[i]) or play.builds.find(play.builds[i]) != i:
			return CassinoResult.new(R.SELECTION, play)
	var canonical: CassinoPlay = play.normalized(state)
	var result: CassinoResult = _evaluate(state, seat, canonical, false)
	result.canonical = canonical
	return result


## Enumeration already proves table membership, disjointness and exact sums.
## A submitted play must prove these again and materialize its new build.
static func _evaluate(
	state: CassinoState, seat: int, play: CassinoPlay, grouped: bool
) -> CassinoResult:
	var remaining: Array[PlayingCard] = state.hands[seat].cards()
	remaining.erase(play.card)
	for pile: CassinoBuild in state.builds:
		if pile.owner != seat:
			continue
		if play.kind == K.TRAIL:
			return CassinoResult.new(R.OWNER_TRAIL, play, pile)
		if not play.builds.has(pile) and not _holds(remaining, pile.value):
			return CassinoResult.new(R.LAST_MATCH, play, pile)
	return _action(state, seat, play, remaining, grouped)


static func _holds(hand: Array[PlayingCard], target: int) -> bool:
	for card: PlayingCard in hand:
		if value(card) == target:
			return true
	return false


static func _action(
	state: CassinoState, seat: int, play: CassinoPlay, remaining: Array[PlayingCard], grouped: bool
) -> CassinoResult:
	var empty: bool = play.loose.is_empty() and play.builds.is_empty()
	if play.kind == K.BUILD:
		return _build(state, seat, play, remaining, grouped)
	if play.value != 0 or empty != (play.kind == K.TRAIL):
		return CassinoResult.new(R.ACTION, play)
	if play.kind == K.TRAIL:
		return CassinoResult.new()
	if play.kind != K.CAPTURE:
		return CassinoResult.new(R.ACTION, play)
	return _capture(play, grouped)


static func _capture(play: CassinoPlay, grouped: bool) -> CassinoResult:
	var target: int = value(play.card)
	if target > 10:
		if play.loose.size() != 1 or not play.builds.is_empty() or value(play.loose[0]) != target:
			return CassinoResult.new(R.FACE, play)
		return CassinoResult.new()
	for pile: CassinoBuild in play.builds:
		if pile.value != target:
			return CassinoResult.new(R.BUILD_VALUE, play, pile)
	if not grouped and not CassinoGroups.new(play.loose).split(target, []):
		return _leftovers(play.loose, target)
	return CassinoResult.new()


static func _build(
	state: CassinoState, seat: int, play: CassinoPlay, remaining: Array[PlayingCard], grouped: bool
) -> CassinoResult:
	var target: int = play.value
	if value(play.card) > 10:
		return CassinoResult.new(R.FACE, play)
	if target < 1 or target > 10:
		return CassinoResult.new(R.VALUE, play)
	if not _holds(remaining, target):
		return CassinoResult.new(R.NO_MATCH, play)
	return _combine(state, seat, play, grouped)


static func _combine(
	state: CassinoState, seat: int, play: CassinoPlay, grouped: bool
) -> CassinoResult:
	var target: int = play.value
	var joined: CassinoBuild = state.build_at(target)
	var raised: CassinoBuild = null
	for pile: CassinoBuild in play.builds:
		if pile == joined:
			continue
		if pile.multiple:
			return CassinoResult.new(R.MULTIPLE, play)
		if pile.owner == seat and not state.rules.raise_own:
			return CassinoResult.new(R.OWN_RAISE, play)
		if raised != null or pile.value + value(play.card) != target:
			return CassinoResult.new(R.RAISE, play)
		raised = pile
	if raised == null and joined == null and play.loose.is_empty():
		return CassinoResult.new(R.ACTION, play)
	if grouped:
		return CassinoResult.new()
	return _form(seat, play, joined, raised)


static func _form(
	seat: int, play: CassinoPlay, joined: CassinoBuild, raised: CassinoBuild
) -> CassinoResult:
	var target: int = play.value
	var parts: Array[CardList] = []
	var loose: Array[PlayingCard] = play.loose.duplicate()
	if joined != null:
		parts.append_array(joined.groups)
	if raised != null:
		var group: CardList = raised.groups[0].copy()
		group.add(play.card)
		parts.append(group)
	else:
		loose.append(play.card)
	if not CassinoGroups.new(loose).split(target, parts):
		return _leftovers(loose, target)
	var result: CassinoResult = CassinoResult.new()
	result.formed = CassinoBuild.new(target, parts, seat)
	return result


static func _leftovers(cards: Array[PlayingCard], target: int) -> CassinoResult:
	var result: CassinoResult = CassinoResult.new(R.GROUPS)
	result.evidence = CassinoGroups.new(cards).remainder(target)
	return result


static func legal_plays(state: CassinoState, seat: int) -> Array[CassinoPlay]:
	var plays: Array[CassinoPlay] = []
	if seat != state.turn or seat < 0 or seat > 1:
		return plays
	var groups: CassinoGroups = CassinoGroups.new(state.loose)
	var hand: Array[PlayingCard] = state.hands[seat].cards()
	for card: PlayingCard in hand:
		_offer(state, plays, CassinoPlay.new(K.TRAIL, card))
		var number: int = value(card)
		if number > 10:
			for loose: PlayingCard in state.loose:
				if value(loose) == number:
					_offer(state, plays, CassinoPlay.new(K.CAPTURE, card, [loose]))
			continue
		var pile: CassinoBuild = state.build_at(number)
		for mask: int in groups.selections(number):
			var selected: Array[PlayingCard] = groups.cards(mask)
			if mask != 0:
				_offer(state, plays, CassinoPlay.new(K.CAPTURE, card, selected))
			if pile != null:
				_offer(state, plays, CassinoPlay.new(K.CAPTURE, card, selected, [pile]))
		var tried: Array[int] = []
		for held: PlayingCard in hand:
			var target: int = value(held)
			if held == card or target < number or target > 10 or tried.has(target):
				continue
			tried.append(target)
			_builds(state, plays, groups, card, target)
	return plays


static func _builds(
	state: CassinoState,
	plays: Array[CassinoPlay],
	groups: CassinoGroups,
	card: PlayingCard,
	target: int
) -> void:
	var delta: int = target - value(card)
	var joined: CassinoBuild = state.build_at(target)
	var piles: Array[CassinoBuild] = []
	if joined != null:
		piles.append(joined)
	for mask: int in groups.selections(target, delta):
		if mask != 0 or joined != null:
			_offer(state, plays, CassinoPlay.new(K.BUILD, card, groups.cards(mask), piles, target))
	var raised: CassinoBuild = state.build_at(delta)
	if raised != null and not raised.multiple:
		piles.append(raised)
		for mask: int in groups.selections(target):
			_offer(state, plays, CassinoPlay.new(K.BUILD, card, groups.cards(mask), piles, target))


static func _offer(state: CassinoState, plays: Array[CassinoPlay], play: CassinoPlay) -> void:
	if _evaluate(state, state.turn, play, true).allowed:
		plays.append(play)
