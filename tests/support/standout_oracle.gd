# SPDX-License-Identifier: MPL-2.0
class_name StandoutOracle
extends RefCounted
## A second account of the standout judgment, for the tests that compare
## the judge with what an audience was shown. It is given plain cards and
## seat numbers, calls nothing under test and reads suits and ranks only.
##
## It does not reason about the trick. It plays it out. For a card of the
## seat's it lists every way the trick can end: each seat still to play
## puts down either one of the cards the seat has not seen, or a card that
## changes nothing, neither of the suit led nor a penalty card. A fact is
## certain when it holds in every ending.
##
## [method points] answers one question: how many points did this play
## certainly avoid or shed in its trick, compared with a legal card that
## certainly would not have, when with either card no seat can take every
## penalty card any more. Zero when the play is no standout at the given
## threshold.
##
## "No moon" is the plain definition. In every ending, the seats that
## have taken a penalty card, with this trick's winner added when the
## trick holds one, are two or more.

const SEATS: int = 4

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
	var unseen: Array[PlayingCard] = []
	for card: PlayingCard in PlayingCard.deck():
		if not held.has(card) and not trick_cards.has(card) and not gone.has(card):
			unseen.append(card)
	var led: PlayingCard.Suit = trick_cards[0].suit
	# Who wins depends on the cards of the suit led alone.
	var later: int = SEATS - 1 - trick_cards.size()
	var ways: Array[Array] = _endings(later, _matter(unseen, led, false))
	if _takes(seat, chosen, trick_seats, trick_cards, ways) > 0:
		return 0
	var on_table: int = 0
	for card: PlayingCard in trick_cards:
		on_table += cost(card)
	var own: int = cost(chosen)
	var sheds_most: bool = own > 0
	for card: PlayingCard in legal:
		sheds_most = sheds_most and cost(card) <= own
	var found: int = 0
	var chosen_is_safe: int = -1
	# Who may still shoot depends on penalty cards as well.
	var all_ways: Array[Array] = []
	for card: PlayingCard in legal:
		if card == chosen:
			continue
		var takes: int = _takes(seat, card, trick_seats, trick_cards, ways)
		var endings: int = ways.size()
		var gap: int = 0
		if takes == endings:
			gap = on_table
		if sheds_most and (cost(card) == 0 or takes == endings):
			gap = maxi(gap, own)
		elif sheds_most and takes == 0:
			gap = maxi(gap, own - cost(card))
		if gap < least or gap <= found:
			continue
		if chosen_is_safe < 0:
			all_ways = _endings(later, _matter(unseen, led, true))
			chosen_is_safe = (
				1 if _no_moon(seat, chosen, trick_seats, trick_cards, all_ways, holders) else 0
			)
		if chosen_is_safe != 1:
			continue
		if _no_moon(seat, card, trick_seats, trick_cards, all_ways, holders):
			found = gap
	return found


func cost(card: PlayingCard) -> int:
	if card.suit == PlayingCard.Suit.HEARTS:
		return heart_points
	return queen_points if _is_queen(card) else 0


## The unseen cards that can change how a trick ends: those of the suit
## led and, when asked, the penalty cards. Every other card ends the trick
## the way the card that changes nothing does.
func _matter(
	unseen: Array[PlayingCard], led: PlayingCard.Suit, with_penalties: bool
) -> Array[PlayingCard]:
	var found: Array[PlayingCard] = []
	for card: PlayingCard in unseen:
		if card.suit == led or (with_penalties and _is_penalty(card)):
			found.append(card)
	return found


## Every way the trick can end after the seat's card, as one list per
## ending with an entry per seat still to play: the card it puts down, or null for a card
## that changes nothing. No card is put down twice.
func _endings(still_to_play: int, pool: Array[PlayingCard]) -> Array[Array]:
	var endings: Array[Array] = [[]]
	for turn: int in range(still_to_play):
		var longer: Array[Array] = []
		for ending: Array in endings:
			longer.append(ending + [null])
			for card: PlayingCard in pool:
				if not ending.has(card):
					longer.append(ending + [card])
		endings = longer
	return endings


## In how many of the endings the seat takes the trick with [param card].
func _takes(
	seat: int,
	card: PlayingCard,
	trick_seats: Array[int],
	trick_cards: Array[PlayingCard],
	ways: Array[Array]
) -> int:
	var count: int = 0
	for ending: Array in ways:
		if _play_out(seat, card, trick_seats, trick_cards, ending).x == seat:
			count += 1
	return count


## True when, in every ending, two seats or more hold a penalty card once
## the trick is taken.
func _no_moon(
	seat: int,
	card: PlayingCard,
	trick_seats: Array[int],
	trick_cards: Array[PlayingCard],
	ways: Array[Array],
	holders: Array[int]
) -> bool:
	for ending: Array in ways:
		var result: Vector2i = _play_out(seat, card, trick_seats, trick_cards, ending)
		var holding: Array[int] = holders.duplicate()
		if result.y == 1 and not holding.has(result.x):
			holding.append(result.x)
		if holding.size() < 2:
			return false
	return true


## One ending played out: the winner's seat, and 1 when the four cards
## hold a penalty card. The winner is the highest card of the suit led.
func _play_out(
	seat: int,
	card: PlayingCard,
	trick_seats: Array[int],
	trick_cards: Array[PlayingCard],
	ending: Array
) -> Vector2i:
	var seats: Array[int] = trick_seats.duplicate()
	var cards: Array[PlayingCard] = trick_cards.duplicate()
	seats.append(seat)
	cards.append(card)
	for later: Variant in ending:
		seats.append((seats[seats.size() - 1] + 1) % SEATS)
		var put_down: PlayingCard = later
		cards.append(put_down)
	var winner: int = seats[0]
	var high: int = cards[0].rank
	var penalty: int = 0
	for index: int in range(cards.size()):
		var played: PlayingCard = cards[index]
		if played == null:
			continue
		if played.suit == cards[0].suit and played.rank > high:
			high = played.rank
			winner = seats[index]
		if _is_penalty(played):
			penalty = 1
	return Vector2i(winner, penalty)


func _is_queen(card: PlayingCard) -> bool:
	return card.suit == PlayingCard.Suit.SPADES and card.rank == PlayingCard.Rank.QUEEN


func _is_penalty(card: PlayingCard) -> bool:
	return card.suit == PlayingCard.Suit.HEARTS or _is_queen(card)
