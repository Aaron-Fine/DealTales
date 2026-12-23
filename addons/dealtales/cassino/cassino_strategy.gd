# SPDX-License-Identifier: MPL-2.0
class_name CassinoStrategy
extends DuelStrategy
## Three ways to play Cassino.
##
## James takes the most cards he sees and never builds. William goes for
## what scores and builds when he can. Emily also counts which ranks are
## still out and what each play would leave for the next hand.

## How often a build is still there a turn later, taken on trust by
## William. Emily works out the danger herself.
const BUILD_TRUST: float = 0.6
const TRAIL_COST: float = 0.05
const HAND_SIZE: int = 4
## How many moves are thought through. A table full of small cards allows
## thousands of captures that differ by a card.
const MOST_WEIGHED: int = 80
const CROWDED: int = 300
const MOST_WEIGHED_CROWDED: int = 12

var _moves: Array[DuelMove] = []


## [method choose] with the legal moves already at hand.
func choose(view: DuelView) -> DuelChoice:
	var seen: CassinoView = view as CassinoView
	_moves = CassinoMoves.of(seen)
	var best: DuelMove = _moves[0]
	var best_value: float = -INF
	for move: DuelMove in _worth_weighing(seen):
		var value: float = _value(seen, move)
		if value > best_value + 0.0001:
			best = move
			best_value = value
	return _explain(seen, best)


## Every move, or the ones that touch the dearest cards when there are too
## many to think through. A card left on the table is always among them.
func _worth_weighing(seen: CassinoView) -> Array[DuelMove]:
	if _moves.size() <= MOST_WEIGHED:
		return _moves
	var worth: Dictionary[DuelMove, float] = {}
	for move: DuelMove in _moves:
		var is_trail: bool = move.kind == CassinoGame.TRAIL
		worth[move] = INF if is_trail else CassinoWorth.of(CassinoWorth.taken_by(seen, move))
	var ranked: Array[DuelMove] = _moves.duplicate()
	ranked.sort_custom(func(a: DuelMove, b: DuelMove) -> bool: return worth[a] > worth[b])
	return ranked.slice(0, MOST_WEIGHED_CROWDED if _moves.size() > CROWDED else MOST_WEIGHED)


func _value(seen: CassinoView, move: DuelMove) -> float:
	var cards: Array[PlayingCard] = CassinoWorth.taken_by(seen, move)
	if character == Duel.Character.JAMES:
		if move.kind == CassinoGame.TAKE:
			return cards.size()
		if move.kind == CassinoGame.BUILD:
			return -100.0
		return -DuelGame.order(move.card) * 0.01 - CassinoWorth.points(move.card)
	var after: CassinoView = CassinoMoves.after(seen, move)
	var value: float = 0.0
	match move.kind:
		CassinoGame.TAKE:
			value = CassinoWorth.of(cards)
			if after.loose.is_empty() and after.builds.is_empty() and seen.counts_sweeps:
				value += 1.0
		CassinoGame.BUILD:
			var trust: float = BUILD_TRUST if character == Duel.Character.WILLIAM else 0.9
			for each: CassinoBuild in after.builds:
				if each.value == move.amount:
					value = CassinoWorth.of(each.cards()) * trust
		CassinoGame.TRAIL:
			value = -TRAIL_COST - CassinoWorth.points(move.card) * 1.0
			value -= DuelGame.order(move.card) * 0.001
	if character == Duel.Character.EMILY:
		value -= left_for_other(seen, after)
	return value


## What the other side takes next on average, if it holds a card that
## takes the best of what is left. An estimate: every unseen card is taken
## to be equally likely in that hand.
static func left_for_other(seen: CassinoView, after: CassinoView) -> float:
	var known: Array[PlayingCard] = seen.hand + seen.loose
	for each: CassinoBuild in seen.builds:
		known.append_array(each.cards())
	for pile: Array in seen.taken:
		known.append_array(pile)
	var left: Dictionary[int, int] = {}
	var sample: Dictionary[int, PlayingCard] = {}
	var unseen: int = 0
	for card: PlayingCard in PlayingCard.deck():
		if not known.has(card):
			unseen += 1
			left[DuelGame.order(card)] = left.get(DuelGame.order(card), 0) + 1
			sample[DuelGame.order(card)] = card
	# An empty hand is filled again before the next turn, unless the deck is
	# out.
	var other_count: int = seen.other_count
	if other_count == 0:
		if seen.stock_count == 0:
			return 0.0
		other_count = HAND_SIZE
	var on_table: int = after.loose.size()
	for each: CassinoBuild in after.builds:
		on_table += each.cards().size()
	var risk: float = 0.0
	for order: int in left:
		var got: Array[PlayingCard] = CassinoWorth.best_take(
			after.loose, after.builds, sample[order], seen.takes_all_pictures
		)
		if not got.is_empty():
			var held: float = 1.0 - pow(1.0 - float(left[order]) / unseen, other_count)
			var sweeps: bool = seen.counts_sweeps and got.size() == on_table
			risk += (CassinoWorth.of(got) + (1.0 if sweeps else 0.0)) * held
	return risk


func _explain(seen: CassinoView, move: DuelMove) -> DuelChoice:
	var cards: Array[PlayingCard] = CassinoWorth.taken_by(seen, move)
	var choice: DuelChoice
	match move.kind:
		CassinoGame.TAKE:
			choice = DuelChoice.of(move, &"take_most", _take_words(cards))
			choice.public_why = choice.why
			if CassinoWorth.points_in(cards) > 0:
				choice.reason = &"take_points"
				choice.notable = true
		CassinoGame.BUILD:
			choice = DuelChoice.of(
				move,
				&"build",
				(
					(
						"Your %s takes it all next turn. Only another %s could take it first, "
						+ "or a card that raises it."
					)
					% [DuelText.number(move.amount), DuelText.number(move.amount)]
				)
			)
			choice.notable = true
		_:
			choice = DuelChoice.of(move, &"trail_low", _trail_words(seen, move.card))
			if _moves.size() == 1:
				choice.reason = &"forced"
	choice.cards = cards
	return choice


func _take_words(cards: Array[PlayingCard]) -> String:
	var special: Array[PlayingCard] = []
	var spades: int = 0
	for card: PlayingCard in cards:
		if CassinoWorth.points(card) > 0:
			special.append(card)
		if card.suit == PlayingCard.Suit.SPADES:
			spades += 1
	var words: String = "That is %s for the pile" % DuelText.count_of(cards.size(), "card")
	if spades > 0:
		words += (
			", %s of them %s" % [DuelText.number(spades), "a spade" if spades == 1 else "spades"]
		)
	words += "."
	if not special.is_empty():
		words += (
			" %s %s worth %s."
			% [
				DuelText.capital(DuelText.list(special)),
				"is" if special.size() == 1 else "are",
				DuelText.points(CassinoWorth.points_in(special))
			]
		)
	return words


func _trail_words(seen: CassinoView, card: PlayingCard) -> String:
	var could_take: bool = false
	for move: DuelMove in _moves:
		could_take = could_take or move.kind == CassinoGame.TAKE
	if could_take:
		return "What there is to take now would open the table for more."
	if character == Duel.Character.EMILY and _moves.size() > 1:
		return (
			"Nothing here can be taken. %s gives the other side the least."
			% DuelText.capital(HeartsRuleText.card_phrase(card))
		)
	if CassinoWorth.points(card) == 0 and seen.hand.size() > 1:
		return "Nothing here can be taken, and this card scores nothing by itself."
	return "Nothing here can be taken."
