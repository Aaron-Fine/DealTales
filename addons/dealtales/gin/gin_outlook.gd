# SPDX-License-Identifier: MPL-2.0
class_name GinOutlook
extends DuelOutlook
## One decision of Gin Rummy as the techniques see it: whether to take the
## card on the pile, or what to let go and whether to knock with it.

## The stock when the first turn begins.
const FULL_STOCK: int = 31

var seen: GinView
## What may go, the one leaving the cheapest hand first.
var discards: Array[GinDiscard] = []

var _of: Dictionary[DuelMove, GinDiscard] = {}
var _helpers: Dictionary[GinDiscard, int] = {}
var _finishers: Dictionary[GinDiscard, int] = {}
var _gain: Array[PlayingCard] = []


func _init(view: GinView) -> void:
	seen = view
	if seen.phase != GinGame.DISCARD:
		_gain = gain_from(seen, seen.top())
		var refuse: StringName = GinGame.PASS if seen.phase == GinGame.UPCARD else GinGame.STOCK
		moves.append(DuelMove.of(refuse))
		if not seen.stock_only:
			moves.append(DuelMove.of(GinGame.TAKE))
		return
	discards = GinDiscard.all_of(seen)
	for each: GinDiscard in discards:
		# Alike in all else, a knock comes first: a technique has to argue
		# against one, and then it says why.
		for kind: StringName in [GinGame.KNOCK, GinGame.DISCARD]:
			if kind == GinGame.KNOCK and each.deadwood > seen.limit:
				continue
			var move: DuelMove = DuelMove.of(kind, each.card)
			moves.append(move)
			_of[move] = each


func settled() -> DuelChoice:
	if seen.phase != GinGame.DISCARD and seen.stock_only:
		return DuelChoice.of(moves[0], &"forced", "Both players passed the first card.")
	return null


func cards_of(move: DuelMove) -> Array[PlayingCard]:
	var card: PlayingCard = move.card if move.card != null else seen.top()
	var cards: Array[PlayingCard] = []
	if card != null:
		cards.append(card)
	return cards


func is_draw() -> bool:
	return seen.phase != GinGame.DISCARD


## What letting this card go leaves. Null for a draw.
func discard(move: DuelMove) -> GinDiscard:
	return _of.get(move)


## How many unseen cards would help once the card is gone.
func helpers(each: GinDiscard) -> int:
	if not _helpers.has(each):
		_helpers[each] = each.helpers(seen).size()
	return _helpers[each]


## How many unseen cards would leave nothing loose once the card is gone.
func finishers(each: GinDiscard) -> int:
	if not _finishers.has(each):
		_finishers[each] = each.finishers(seen).size()
	return _finishers[each]


## Turns gone by, as the stock tells them: every draw from it is one.
func turns() -> int:
	return maxi(0, FULL_STOCK - seen.stock_count)


## The meld the card on the pile would complete, when that makes the hand
## cheaper.
func gain() -> Array[PlayingCard]:
	return _gain


## How far the deal has gone, from 0 at the first turn to 1 at the last.
func stage() -> float:
	return clampf(float(turns()) / (FULL_STOCK - GinGame.STOCK_FLOOR), 0.0, 1.0)


## The meld the card on the pile would complete, when taking it makes the
## hand cheaper. Else nothing.
static func gain_from(view: GinView, top: PlayingCard) -> Array[PlayingCard]:
	var none: Array[PlayingCard] = []
	if top == null:
		return none
	var with_top: GinHand = GinHand.best(DuelGame.with_card(view.hand, top))
	var meld: Array[PlayingCard] = with_top.meld_of(top)
	if meld.is_empty():
		return none
	var now: int = GinHand.best(view.hand).deadwood
	var dearest: int = 0
	for card: PlayingCard in with_top.loose:
		dearest = maxi(dearest, DuelGame.pips(card))
	return meld if with_top.deadwood - dearest < now or with_top.deadwood == 0 else none
