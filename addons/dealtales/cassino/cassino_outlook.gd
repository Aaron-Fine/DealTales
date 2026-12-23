# SPDX-License-Identifier: MPL-2.0
class_name CassinoOutlook
extends DuelOutlook
## One turn of Cassino as the techniques see it.

const HAND_SIZE: int = 4
## How many moves are thought through. A table full of small cards allows
## thousands of captures that differ by a card.
const MOST_WEIGHED: int = 80
const CROWDED: int = 300
const MOST_WEIGHED_CROWDED: int = 12

var seen: CassinoView
## True when some card in the hand could take something.
var can_take: bool = false

var _after: Dictionary[DuelMove, CassinoView] = {}
var _left: Dictionary[DuelMove, float] = {}
var _ending: Dictionary[DuelMove, int] = {}
var _is_ending_known: bool = false
var _hidden: Array[PlayingCard] = []
var _unseen: Dictionary[int, int] = {}
var _sample: Dictionary[int, PlayingCard] = {}


func _init(view: CassinoView) -> void:
	seen = view
	moves = CassinoMoves.of(seen)
	for move: DuelMove in moves:
		can_take = can_take or move.kind == CassinoGame.TAKE
	if moves.size() > MOST_WEIGHED:
		moves = _dearest()
	_count_unseen()


func settled() -> DuelChoice:
	if moves.size() > 1 or moves[0].kind != CassinoGame.TRAIL:
		return null
	var choice: DuelChoice = DuelChoice.of(moves[0], &"forced", "Nothing here can be taken.")
	choice.cards = [moves[0].card]
	return choice


func cards_of(move: DuelMove) -> Array[PlayingCard]:
	return CassinoWorth.taken_by(seen, move)


## The table once the move is made.
func after(move: DuelMove) -> CassinoView:
	if not _after.has(move):
		_after[move] = CassinoMoves.after(seen, move)
	return _after[move]


func sweeps(move: DuelMove) -> bool:
	var table: CassinoView = after(move)
	return move.kind == CassinoGame.TAKE and table.loose.is_empty() and table.builds.is_empty()


## How many cards of this number the side has not seen.
func unseen(order: int) -> int:
	return _unseen.get(order, 0)


## How likely the other side is to hold one of that number at its next
## turn, every unseen card being equally likely in its hand.
func odds_held(order: int) -> float:
	return odds(unseen(order), _hidden.size(), _other_count())


## What the other side takes next on average, if it holds a card that
## takes the best of what is left.
func left_for_other(move: DuelMove) -> float:
	if _left.has(move):
		return _left[move]
	var table: CassinoView = after(move)
	var on_table: int = table.loose.size()
	for each: CassinoBuild in table.builds:
		on_table += each.cards().size()
	var gains: Dictionary[int, float] = {}
	for order: int in _unseen:
		var got: Array[PlayingCard] = CassinoWorth.best_take(
			table.loose, table.builds, _sample[order], seen.takes_all_pictures
		)
		if not got.is_empty():
			var clears: bool = seen.counts_sweeps and got.size() == on_table
			gains[order] = CassinoWorth.of(got) + (1.0 if clears else 0.0)
	# One card is played, so a lesser capture counts only when no better one
	# can be made.
	var by_gain: Array[int] = gains.keys()
	by_gain.sort_custom(func(a: int, b: int) -> bool: return gains[a] > gains[b])
	var risk: float = 0.0
	var not_yet: float = 1.0
	for order: int in by_gain:
		var held: float = odds_held(order)
		risk += gains[order] * held * not_yet
		not_yet *= 1.0 - held
	_left[move] = risk
	return risk


## How the deal ends after each move, or nothing while that is not known.
func ending() -> Dictionary[DuelMove, int]:
	if not _is_ending_known:
		_is_ending_known = true
		_ending = CassinoEnding.margins(seen, moves, _hidden)
	return _ending


func _other_count() -> int:
	# An empty hand is filled again before the next turn, unless the deck is
	# out.
	if seen.other_count > 0:
		return seen.other_count
	return mini(HAND_SIZE, seen.stock_count)


func _count_unseen() -> void:
	var known: Array[PlayingCard] = seen.hand + seen.loose
	for each: CassinoBuild in seen.builds:
		known.append_array(each.cards())
	for pile: Array in seen.taken:
		known.append_array(pile)
	for card: PlayingCard in PlayingCard.deck():
		if not known.has(card):
			var order: int = DuelGame.order(card)
			_hidden.append(card)
			_unseen[order] = unseen(order) + 1
			_sample[order] = card


## The moves that touch the dearest cards. A card left on the table is
## always among them.
func _dearest() -> Array[DuelMove]:
	var worth: Dictionary[DuelMove, float] = {}
	for move: DuelMove in moves:
		var is_trail: bool = move.kind == CassinoGame.TRAIL
		worth[move] = INF if is_trail else CassinoWorth.of(cards_of(move))
	var ranked: Array[DuelMove] = moves.duplicate()
	ranked.sort_custom(func(a: DuelMove, b: DuelMove) -> bool: return worth[a] > worth[b])
	return ranked.slice(0, MOST_WEIGHED_CROWDED if moves.size() > CROWDED else MOST_WEIGHED)
