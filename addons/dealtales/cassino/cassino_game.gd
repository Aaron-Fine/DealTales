# SPDX-License-Identifier: MPL-2.0
class_name CassinoGame
extends DuelGame
## Royal Cassino for two, with builds.
##
## Four cards each and four face up. A turn plays one card: it takes cards
## of its rank and groups that add up to it, or it builds, or it is left
## on the table. Picture cards only match their rank. A side that owns a
## build holds a card that takes it and may not leave a card on the table
## until the build is gone. When both hands are empty four more cards each
## are dealt. After the last, what lies on the table goes to whoever took
## cards last.

const PLAY: StringName = &"play"

const TAKE: StringName = &"take"
const BUILD: StringName = &"build"
const TRAIL: StringName = &"trail"

const TARGET: StringName = &"target"
const SWEEPS: StringName = &"sweeps"
const PICTURES: StringName = &"pictures"
const HAND: int = 4

var _hands: Array[Array] = [[], []]
var _taken: Array[Array] = [[], []]
var _sweeps: Array[int] = [0, 0]
var _deck: Array[PlayingCard] = []
var _loose: Array[PlayingCard] = []
var _builds: Array[CassinoBuild] = []
var _built: int = 0
var _last_taker: Duel.Seat = Duel.Seat.LEARNER
var _tally: CassinoTally


static func default_rules() -> DuelRules:
	return (
		DuelRules
		. of(
			Duel.GameId.CASSINO,
			[
				DuelOption.of(
					TARGET,
					"Match length",
					"The first player ahead with this many points after a deal wins.",
					[21, 11, 1],
					["21 points", "11 points", "One deal"]
				),
				DuelOption.of(
					SWEEPS,
					"Sweeps",
					"Taking every card on the table with one play.",
					[1, 0],
					["Worth 1 point", "Worth nothing"]
				),
				DuelOption.of(
					PICTURES,
					"Picture cards",
					"How many cards of its rank a jack, queen or king takes.",
					[0, 1],
					["Take one card", "Take every match"]
				),
			]
		)
	)


func legal_moves() -> Array[DuelMove]:
	var found: Array[DuelMove] = []
	if phase != PLAY:
		return found
	for card: PlayingCard in _cards_of(_turn):
		var wanted: Array[DuelMove] = _takes_with(card) + _builds_with(card)
		wanted.append(DuelMove.of(TRAIL, card))
		for move: DuelMove in wanted:
			if _check(_turn, move).allowed:
				found.append(move)
	return found


func teachable() -> Array[StringName]:
	var topics: Array[StringName] = [phase]
	for move: DuelMove in legal_moves():
		var topic: StringName = move.kind
		if move.kind == TAKE and move.cards.size() > 1:
			topic = &"take_sum"
		if move.kind != TRAIL and not topics.has(topic):
			topics.append(topic)
	return topics


func _takes_with(card: PlayingCard) -> Array[DuelMove]:
	var moves: Array[DuelMove] = []
	if not CassinoSums.has_number(card):
		var same: Array[PlayingCard] = []
		for each: PlayingCard in _loose:
			if each.rank == card.rank:
				same.append(each)
				moves.append(DuelMove.of(TAKE, card, [each]))
		if same.size() > 1:
			moves.append(DuelMove.of(TAKE, card, same))
		return moves
	var value: int = order(card)
	var numbers: Array[int] = []
	for each: CassinoBuild in _builds:
		if each.value == value:
			numbers.append(each.number)
	for union: Array in CassinoSums.unions(CassinoSums.groups_of(_loose, value)):
		var cards: Array[PlayingCard] = []
		cards.assign(union)
		if not cards.is_empty():
			moves.append(DuelMove.of(TAKE, card, cards))
		if not numbers.is_empty():
			var all: DuelMove = DuelMove.of(TAKE, card, cards)
			all.builds = numbers.duplicate()
			moves.append(all)
	return moves


func _builds_with(card: PlayingCard) -> Array[DuelMove]:
	var moves: Array[DuelMove] = []
	if not CassinoSums.has_number(card):
		return moves
	var values: Array[int] = []
	for each: PlayingCard in _hands[_turn]:
		if each != card and CassinoSums.has_number(each) and not values.has(order(each)):
			values.append(order(each))
	for value: int in values:
		var need: int = value - order(card)
		if need < 0:
			continue
		var starts: Array[Array] = CassinoSums.groups_of(_loose, need)
		if need == 0:
			starts = [[]]
		for start: Array in starts:
			_add_builds(moves, card, value, start, [])
		for each: CassinoBuild in _builds:
			if each.value == need and not each.is_multiple():
				_add_builds(moves, card, value, [], [each.number])
	return moves


func _add_builds(
	moves: Array[DuelMove], card: PlayingCard, value: int, start: Array, raised: Array[int]
) -> void:
	var rest: Array[PlayingCard] = []
	for each: PlayingCard in _loose:
		if not start.has(each):
			rest.append(each)
	# Many ways to start a build leave less room to add to each.
	var most: int = maxi(2, CassinoSums.MOST_UNIONS - moves.size())
	for union: Array in CassinoSums.unions(CassinoSums.groups_of(rest, value), most):
		var cards: Array[PlayingCard] = []
		cards.assign(start + union)
		var move: DuelMove = DuelMove.of(BUILD, card, cards)
		move.amount = value
		move.builds = raised.duplicate()
		moves.append(move)


func view(side: Duel.Seat) -> DuelView:
	var seen: CassinoView = CassinoView.new()
	_fill(seen, side)
	seen.loose = _loose.duplicate()
	for each: CassinoBuild in _builds:
		seen.builds.append(each.copy())
	seen.taken = [_taken[0].duplicate(), _taken[1].duplicate()]
	seen.sweeps = _sweeps.duplicate()
	seen.last_taker = _last_taker
	seen.stock_count = _deck.size()
	seen.target = rules.value(TARGET)
	seen.counts_sweeps = rules.value(SWEEPS) == 1
	seen.takes_all_pictures = rules.value(PICTURES) == 1
	seen.tally = _tally
	return seen


func all_cards() -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = _deck + _loose
	for each: CassinoBuild in _builds:
		cards.append_array(each.cards())
	for side: Duel.Seat in Duel.sides():
		cards.append_array(_hands[side])
		cards.append_array(_taken[side])
	return cards


func _cards_of(side: Duel.Seat) -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	cards.assign(_hands[side])
	return cards


func _deal() -> void:
	_deck = _random.shuffled_deck()
	_loose = _deck.slice(0, HAND)
	_deck = _deck.slice(HAND)
	_builds = []
	_built = 0
	_taken = [[], []]
	_sweeps = [0, 0]
	_last_taker = dealer
	_tally = null
	phase = PLAY
	_deal_hands()
	_tell(
		&"deal",
		dealer,
		"%s four cards each and four to the table." % DuelText.does(dealer, "deal"),
		_loose
	)


func _deal_hands() -> void:
	for side: Duel.Seat in Duel.sides():
		_hands[side] = by_rank(_deck.slice(0, HAND))
		_deck = _deck.slice(HAND)
	_turn = Duel.other(dealer)


#region What is allowed


func _check(side: Duel.Seat, move: DuelMove) -> DuelCheck:
	if move.card == null or not _hands[side].has(move.card):
		return DuelCheck.no(&"not_held", "Choose a card from your hand first.")
	var answer: DuelCheck = _check_on_table(move)
	if not answer.allowed:
		return answer
	match move.kind:
		TAKE:
			answer = _check_take(move)
		BUILD:
			answer = _check_build(side, move)
		TRAIL:
			return _check_trail(side)
		_:
			return DuelCheck.no(&"unknown", "Take, build or leave the card.")
	return answer if not answer.allowed else _check_promise(side, move)


func _check_on_table(move: DuelMove) -> DuelCheck:
	for card: PlayingCard in move.cards:
		if not _loose.has(card) or move.cards.count(card) > 1:
			return DuelCheck.no(&"not_on_table", "Choose cards that lie on the table.")
	for number: int in move.builds:
		if _find(number) == null or move.builds.count(number) > 1:
			return DuelCheck.no(&"not_on_table", "That build is not on the table.")
	return DuelCheck.yes()


func _check_trail(side: Duel.Seat) -> DuelCheck:
	for each: CassinoBuild in _builds:
		if each.owner == side:
			return DuelCheck.no(
				&"owns_build",
				(
					"You own a build of %d. Take it, or build again, before you leave a card."
					% each.value
				),
				each.cards()
			)
	return DuelCheck.yes()


func _check_take(move: DuelMove) -> DuelCheck:
	if move.cards.is_empty() and move.builds.is_empty():
		return DuelCheck.no(&"nothing_chosen", "Choose the cards on the table to take.")
	if not CassinoSums.has_number(move.card):
		return _check_picture(move)
	var value: int = order(move.card)
	for number: int in move.builds:
		if _find(number).value != value:
			return DuelCheck.no(
				&"wrong_build",
				(
					"That build is worth %d. Only a card worth %d takes it."
					% [_find(number).value, _find(number).value]
				)
			)
	if not move.cards.is_empty() and CassinoSums.split(move.cards, value).is_empty():
		return DuelCheck.no(&"wrong_sum", _sum_problem(move.cards, value), move.cards)
	return DuelCheck.yes()


func _check_picture(move: DuelMove) -> DuelCheck:
	var name: String = DuelText.an(move.card)
	for card: PlayingCard in move.cards:
		if card.rank != move.card.rank:
			return DuelCheck.no(
				&"picture_matches",
				"%s only takes %s." % [DuelText.capital(name), "another of its rank"],
				[card]
			)
	if not move.builds.is_empty():
		return DuelCheck.no(
			&"picture_matches", "%s has no number, so it takes no build." % DuelText.capital(name)
		)
	if move.cards.size() > 1 and rules.value(PICTURES) == 0:
		return DuelCheck.no(&"picture_one", "%s takes one card at a time." % DuelText.capital(name))
	return DuelCheck.yes()


## Why these cards are not groups of [param value].
static func _sum_problem(cards: Array[PlayingCard], value: int) -> String:
	for card: PlayingCard in cards:
		if not CassinoSums.has_number(card):
			return (
				"%s has no number, so it is part of no sum."
				% DuelText.capital(HeartsRuleText.card_phrase(card))
			)
	var sum: int = CassinoSums.total(cards)
	if cards.size() == 1:
		return "That card is worth %d, not %d." % [sum, value]
	if sum % value == 0:
		return "Those cards do not split into groups of %d." % value
	return "Those cards add up to %d, not %d." % [sum, value]


func _check_build(side: Duel.Seat, move: DuelMove) -> DuelCheck:
	var shape: DuelCheck = _check_shape(move)
	if not shape.allowed:
		return shape
	var value: int = move.amount
	var used: Array[PlayingCard] = with_card(move.cards, move.card)
	var raised: CassinoBuild = _find(move.builds[0]) if not move.builds.is_empty() else null
	if raised != null and raised.value != value:
		var raising: DuelCheck = _check_raise(raised, move)
		if not raising.allowed:
			return raising
		used = move.cards
	elif move.cards.is_empty() and _build_of(value) == null:
		return DuelCheck.no(&"nothing_chosen", "Choose the cards on the table to build with.")
	if not used.is_empty() and CassinoSums.split(used, value).is_empty():
		return DuelCheck.no(&"wrong_sum", _sum_problem(used, value), move.cards)
	return _check_holds(side, move.card, value)


func _check_shape(move: DuelMove) -> DuelCheck:
	if not CassinoSums.has_number(move.card):
		return DuelCheck.no(&"picture_build", "A picture card has no number to build with.")
	if move.amount < 1 or move.amount > 10:
		return DuelCheck.no(&"build_value", "A build is worth ten at the most.")
	if move.builds.size() > 1:
		return DuelCheck.no(&"one_build", "Change one build at a time.")
	return DuelCheck.yes()


func _check_raise(raised: CassinoBuild, move: DuelMove) -> DuelCheck:
	if raised.is_multiple():
		return DuelCheck.no(
			&"build_fixed",
			"That is a multiple build of %d. Its value cannot change." % raised.value,
			raised.cards()
		)
	var made: int = raised.value + order(move.card)
	if made != move.amount:
		return DuelCheck.no(
			&"wrong_sum",
			"The build of %d and your card make %d, not %d." % [raised.value, made, move.amount]
		)
	return DuelCheck.yes()


func _check_holds(side: Duel.Seat, played: PlayingCard, value: int) -> DuelCheck:
	for held: PlayingCard in _hands[side]:
		if held != played and CassinoSums.has_number(held) and order(held) == value:
			return DuelCheck.yes()
	return DuelCheck.no(
		&"no_card_for_build",
		"To build %d you must keep a card worth %d to take it with." % [value, value]
	)


## Every build a side still owns after a move needs a card left in its
## hand that takes it.
func _check_promise(side: Duel.Seat, move: DuelMove) -> DuelCheck:
	for each: CassinoBuild in _builds:
		if each.owner != side or move.builds.has(each.number):
			continue
		var kept: bool = false
		for held: PlayingCard in _hands[side]:
			if held != move.card and order(held) == each.value:
				kept = true
		if not kept:
			return DuelCheck.no(
				&"build_needs_card",
				"Your build of %d needs that card to take it." % each.value,
				each.cards()
			)
	return DuelCheck.yes()


#endregion

#region Playing


## Puts the table of a view in this game, for [CassinoMoves]. The other
## hand and the stock stay empty: a view does not know them.
func set_table(seen: CassinoView) -> void:
	phase = PLAY
	_turn = seen.side
	_hands[seen.side] = seen.hand.duplicate()
	_loose = seen.loose.duplicate()
	_taken = [seen.taken[0].duplicate(), seen.taken[1].duplicate()]
	_sweeps = seen.sweeps.duplicate()
	_last_taker = seen.last_taker
	for each: CassinoBuild in seen.builds:
		_builds.append(each.copy())
		_built = maxi(_built, each.number)


## Makes a move on such a table and stops there, with no new cards.
func play_out(move: DuelMove) -> void:
	_hands[_turn].erase(move.card)
	match move.kind:
		TAKE:
			_take(_turn, move)
		BUILD:
			_make_build(_turn, move)
		TRAIL:
			_loose.append(move.card)


func _find(number: int) -> CassinoBuild:
	for each: CassinoBuild in _builds:
		if each.number == number:
			return each
	return null


func _build_of(value: int) -> CassinoBuild:
	for each: CassinoBuild in _builds:
		if each.value == value:
			return each
	return null


func _commit(side: Duel.Seat, move: DuelMove) -> void:
	_hands[side].erase(move.card)
	_turn = Duel.other(side)
	match move.kind:
		TAKE:
			_take(side, move)
		BUILD:
			_make_build(side, move)
		TRAIL:
			_loose.append(move.card)
			_tell(
				&"trail",
				side,
				(
					"%s %s on the table."
					% [DuelText.does(side, "leave"), HeartsRuleText.card_phrase(move.card)]
				),
				[move.card]
			)
	if not _hands[0].is_empty() or not _hands[1].is_empty():
		return
	if not _deck.is_empty():
		_deal_hands()
		_tell(
			&"new_cards",
			dealer,
			(
				"Four more cards each. These are the last."
				if _deck.is_empty()
				else "Four more cards each. %d are left." % _deck.size()
			)
		)
		return
	_finish_deal()


func _take(side: Duel.Seat, move: DuelMove) -> void:
	var got: Array[PlayingCard] = move.cards.duplicate()
	for card: PlayingCard in move.cards:
		_loose.erase(card)
	for number: int in move.builds:
		var build: CassinoBuild = _find(number)
		got.append_array(build.cards())
		_builds.erase(build)
	_taken[side].append(move.card)
	_taken[side].append_array(got)
	_last_taker = side
	_tell(
		&"take",
		side,
		(
			"%s %s with %s."
			% [
				DuelText.does(side, "take"),
				DuelText.list(got),
				HeartsRuleText.card_phrase(move.card)
			]
		),
		with_card(got, move.card)
	)
	if _loose.is_empty() and _builds.is_empty():
		_sweeps[side] += 1
		if rules.value(SWEEPS) == 1:
			_tell(&"sweep", side, "The table is bare. A sweep, worth 1 point.")


func _make_build(side: Duel.Seat, move: DuelMove) -> void:
	var build: CassinoBuild = _find(move.builds[0]) if not move.builds.is_empty() else null
	var used: Array[PlayingCard] = move.cards.duplicate()
	for card: PlayingCard in move.cards:
		_loose.erase(card)
	if build != null and build.value != move.amount:
		build.groups[0].append(move.card)
		build.value = move.amount
	else:
		used.append(move.card)
	# One build of a value at a time: a second joins the first.
	for each: CassinoBuild in _builds.duplicate():
		if each == build or each.value != move.amount:
			continue
		if build == null:
			build = each
		else:
			build.groups.append_array(each.groups)
			_builds.erase(each)
	if build == null:
		_built += 1
		build = CassinoBuild.new()
		build.number = _built
		build.value = move.amount
		_builds.append(build)
	if not used.is_empty():
		build.groups.append_array(CassinoSums.split(used, move.amount))
	build.owner = side
	_tell(
		&"build",
		side,
		(
			"%s %d with %s."
			% [DuelText.does(side, "build"), move.amount, HeartsRuleText.card_phrase(move.card)]
		),
		build.cards()
	)


func _finish_deal() -> void:
	var left: Array[PlayingCard] = _loose.duplicate()
	for each: CassinoBuild in _builds:
		left.append_array(each.cards())
	_loose = []
	_builds = []
	if not left.is_empty():
		_taken[_last_taker].append_array(left)
		_tell(
			&"last_cards",
			_last_taker,
			(
				"%s cards last, so the table goes there: %s."
				% [DuelText.does(_last_taker, "took", "took"), DuelText.list(left)]
			),
			left
		)
	_tally = CassinoTally.of(_taken, _sweeps, rules.value(SWEEPS) == 1)
	# A second one for the event. A view holds the first, and a tally that
	# held that view in turn would never be freed.
	var told: CassinoTally = CassinoTally.of(_taken, _sweeps, rules.value(SWEEPS) == 1)
	for side: Duel.Seat in Duel.sides():
		scores[side] += _tally.totals[side]
		deal_points[side] = _tally.totals[side]
	phase = DEAL_OVER
	told.side = Duel.Seat.LEARNER if told.totals[0] >= told.totals[1] else Duel.Seat.OPPONENT
	told.points = told.totals[told.side]
	told.text = (
		"The deal is counted: %d for you and %d for %s."
		% [told.totals[0], told.totals[1], DuelText.OPPONENT]
	)
	if with_audience:
		told.view = audience_view()
	_events.append(told)
	if scores[0] != scores[1] and maxi(scores[0], scores[1]) >= rules.value(TARGET):
		phase = MATCH_OVER
		_tell(
			&"match_over",
			winner(),
			(
				"%s the match, %d to %d."
				% [DuelText.does(winner(), "win"), scores[winner()], scores[Duel.other(winner())]]
			)
		)

#endregion
