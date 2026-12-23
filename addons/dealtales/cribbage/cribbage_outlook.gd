# SPDX-License-Identifier: MPL-2.0
class_name CribbageOutlook
extends DuelOutlook
## One decision of Cribbage as the techniques see it: which two of six to
## lay away, or which card to play.

## What a side makes in one deal on average, hand, crib and play together.
const DEALER_MEAN: float = 16.2
const OTHER_MEAN: float = 10.1

var seen: CribbageView
var open: Array[PlayingCard] = []
## True when the crib of this deal is this side's own.
var own_crib: bool = false

var _keeps: Dictionary[DuelMove, CribbageKeep] = {}
var _risks: Dictionary[DuelMove, float] = {}
var _unseen: Dictionary[int, int] = {}
var _sample: Dictionary[int, PlayingCard] = {}
var _unseen_count: int = 0


func _init(view: CribbageView) -> void:
	seen = view
	own_crib = seen.dealer == seen.side
	if seen.phase == CribbageGame.LAY_AWAY:
		for each: CribbageKeep in CribbageKeep.all_of(seen.hand, own_crib):
			var move: DuelMove = DuelMove.of(CribbageGame.LAY_AWAY, null, each.away)
			moves.append(move)
			_keeps[move] = each
	elif seen.phase == CribbageGame.PLAY:
		open = seen.open_cards()
		for card: PlayingCard in seen.hand:
			if seen.count + DuelGame.pips(card) <= CribbagePeg.LIMIT:
				moves.append(DuelMove.of(CribbageGame.PLAY, card))
		_count_unseen()


## A count is a sum and not a decision, and one card that fits is played.
func settled() -> DuelChoice:
	if is_play():
		if moves.size() > 1:
			return null
		return DuelChoice.of(moves[0], &"forced", "No other card fits under 31.")
	if is_lay_away():
		return null
	var is_crib: bool = not seen.crib.is_empty()
	var cards: Array[PlayingCard] = seen.crib if is_crib else seen.laid_by(seen.side)
	var count: CribbageCount = CribbageCount.of(cards, seen.starter, is_crib)
	var move: DuelMove = DuelMove.of(CribbageGame.COUNT)
	move.amount = count.total
	return DuelChoice.of(move, &"count", count.spoken())


func cards_of(move: DuelMove) -> Array[PlayingCard]:
	if is_lay_away():
		return keep(move).kept
	return peg(move).cards


func is_play() -> bool:
	return seen.phase == CribbageGame.PLAY


func is_lay_away() -> bool:
	return seen.phase == CribbageGame.LAY_AWAY


func keep(move: DuelMove) -> CribbageKeep:
	return _keeps[move]


## What the card scores as it is laid.
func peg(move: DuelMove) -> CribbagePeg:
	return CribbagePeg.of(DuelGame.with_card(open, move.card))


## The count once the card is laid.
func count_after(move: DuelMove) -> int:
	return seen.count + DuelGame.pips(move.card)


## Points this side still needs to win.
func need(side: Duel.Seat = seen.side) -> int:
	return maxi(1, seen.target - seen.scores[side])


## How likely the other side is to hold a card of this number, every unseen
## card being equally likely in its hand.
func odds_held(order: int) -> float:
	var wanted: int = _unseen.get(order, 0)
	return odds(wanted, _unseen_count, seen.other_count)


## What the other side scores with its next card on average, if it lays the
## best of what it may hold. Only one card is laid, so the best reply is
## counted first and a lesser one only when that one is not held.
func risk(move: DuelMove) -> float:
	if _risks.has(move):
		return _risks[move]
	var laid: Array[PlayingCard] = DuelGame.with_card(open, move.card)
	var total: int = CribbagePeg.total(laid)
	var gains: Dictionary[int, int] = {}
	for order: int in _unseen:
		var reply: PlayingCard = _sample[order]
		if total + DuelGame.pips(reply) > CribbagePeg.LIMIT:
			continue
		var gain: int = CribbagePeg.of(DuelGame.with_card(laid, reply)).points
		if gain > 0:
			gains[order] = gain
	var by_gain: Array[int] = gains.keys()
	by_gain.sort_custom(func(a: int, b: int) -> bool: return gains[a] > gains[b])
	var sum: float = 0.0
	var not_yet: float = 1.0
	for order: int in by_gain:
		var held: float = odds_held(order)
		sum += gains[order] * held * not_yet
		not_yet *= 1.0 - held
	_risks[move] = sum
	return sum


## How far this side is ahead of the other in the race, in deals: positive
## when it would come home first if both made their average from here.
func race() -> float:
	var pace: float = (DEALER_MEAN + OTHER_MEAN) * 0.5
	var turn: float = (DEALER_MEAN - OTHER_MEAN) * 0.5
	var ahead: float = seen.scores[seen.side] - seen.scores[Duel.other(seen.side)]
	return (ahead + (turn if own_crib else -turn)) / pace


func _count_unseen() -> void:
	var known: Array[PlayingCard] = seen.hand + seen.away
	if seen.starter != null:
		known.append(seen.starter)
	for each: CribbageView.Laid in seen.laid:
		known.append(each.card)
	for card: PlayingCard in PlayingCard.deck():
		if not known.has(card):
			var order: int = DuelGame.order(card)
			_unseen_count += 1
			_unseen[order] = _unseen.get(order, 0) + 1
			_sample[order] = card
