# SPDX-License-Identifier: MPL-2.0
class_name StandoutOracle
extends RefCounted
## A second account of the standout judgment, for the tests that compare
## the judge with what an audience was shown. It is given plain cards and
## seat numbers, calls nothing under test and reads suits and ranks only.
##
## [method points] answers one question: how many points did this play
## certainly avoid or shed in its trick, when a legal card certainly would
## not have, and no seat can take every penalty card any more. Zero when
## the play is no standout at the given threshold.

const SEATS: int = 4
const ACE: int = 14

## What a heart and the queen of spades cost.
var heart_points: int = 1
var queen_points: int = 13
## The least points that count. Zero switches the judgment off.
var least: int = 4


static func of(heart: int, queen: int, threshold: int) -> StandoutOracle:
	var oracle: StandoutOracle = StandoutOracle.new()
	oracle.heart_points = heart
	oracle.queen_points = queen
	oracle.least = threshold
	return oracle


## [param held] is the seat's hand before the play and [param legal] the
## cards it may play. [param trick_seats] and [param trick_cards] are the
## open trick in play order. [param gone] holds every card of the settled
## tricks. [param holders] are the seats that have taken a penalty card.
func points(
	seat: int,
	held: Array[PlayingCard],
	legal: Array[PlayingCard],
	chosen: PlayingCard,
	trick_seats: Array[int],
	trick_cards: Array[PlayingCard],
	gone: Array[PlayingCard],
	holders: Array[int]
) -> int:
	if least < 1 or legal.size() < 2 or not legal.has(chosen) or trick_cards.is_empty():
		return 0
	var led: PlayingCard.Suit = trick_cards[0].suit
	var best: int = 0
	var on_table: int = 0
	var penalty_card: bool = _is_penalty(chosen)
	for index: int in range(trick_cards.size()):
		var card: PlayingCard = trick_cards[index]
		if card.suit == led and card.rank > trick_cards[best].rank:
			best = index
		on_table += cost(card)
		penalty_card = penalty_card or _is_penalty(card)
	var top_rank: int = trick_cards[best].rank
	if chosen.suit == led and chosen.rank > top_rank:
		return 0
	var last: bool = trick_cards.size() == SEATS - 1
	var moon_gone: bool = holders.size() >= 2
	if holders.size() == 1 and holders[0] != seat:
		moon_gone = last and penalty_card and trick_seats[best] != holders[0]
	if not moon_gone:
		return 0
	var avoided: int = 0
	var shed: int = 0
	var own: int = cost(chosen)
	var sheds_most: bool = own > 0
	for card: PlayingCard in legal:
		if card == chosen:
			continue
		var worth: int = cost(card)
		if worth > own:
			sheds_most = false
		var above: bool = card.suit == led and card.rank > top_rank
		var takes: bool = above and (last or _nothing_above(card, held, trick_cards, gone))
		if takes:
			avoided = maxi(avoided, on_table)
		if worth == 0 or takes:
			shed = maxi(shed, own)
		elif not above:
			shed = maxi(shed, own - worth)
	var found: int = maxi(avoided, shed if sheds_most else 0)
	return found if found >= least else 0


func cost(card: PlayingCard) -> int:
	if card.suit == PlayingCard.Suit.HEARTS:
		return heart_points
	return queen_points if _is_queen(card) else 0


## True when every higher card of the suit is in the seat's own hand, on
## the table or in a settled trick.
func _nothing_above(
	card: PlayingCard,
	held: Array[PlayingCard],
	trick_cards: Array[PlayingCard],
	gone: Array[PlayingCard]
) -> bool:
	for rank: int in range(card.rank + 1, ACE + 1):
		var seen: bool = false
		for known: PlayingCard in held + trick_cards + gone:
			seen = seen or (known.suit == card.suit and known.rank == rank)
		if not seen:
			return false
	return true


func _is_queen(card: PlayingCard) -> bool:
	return card.suit == PlayingCard.Suit.SPADES and card.rank == PlayingCard.Rank.QUEEN


func _is_penalty(card: PlayingCard) -> bool:
	return card.suit == PlayingCard.Suit.HEARTS or _is_queen(card)
