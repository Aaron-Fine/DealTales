# SPDX-License-Identifier: MPL-2.0
class_name CardMemory
extends RefCounted
## What a seat that counts cards remembers. Read-only.
##
## It is built from one [SeatObservation] and from nothing else: the settled
## tricks, the open trick and the seat's own hand. Every fact in it follows
## from a card played face up in front of the whole table, so a seat that
## cannot tell two deals apart remembers the same thing in both.
##
## Two kinds of fact are kept apart. A shown void is an observation: a seat
## failed to follow a suit. An outstanding card is a count: all 52 cards were
## dealt, so a card that is neither played nor in this hand is in another
## hand. The count needs every trick since the deal and is refused,
## [member can_count] false, for a hand that began mid-way.

var can_count: bool:
	get:
		return _can_count

var _seat: Hearts.Seat
var _can_count: bool = false
var _hand: Array[PlayingCard] = []
var _played: Array[PlayingCard] = []
## The off-suit card that showed each void, keyed by seat * 4 + suit.
var _voids: Dictionary[int, PlayingCard] = {}


static func from_observation(observation: SeatObservation) -> CardMemory:
	var memory: CardMemory = CardMemory.new()
	memory._seat = observation.seat
	memory._hand = observation.hand
	var knowledge: HandKnowledge = observation.knowledge
	if knowledge != null:
		memory._can_count = knowledge.is_complete_history and not knowledge.is_passing
		for trick: TrickResult in knowledge.tricks:
			memory._note_plays(trick.plays)
	memory._note_plays(observation.trick)
	return memory


func is_played(card: PlayingCard) -> bool:
	return _played.has(card)


## True when [param seat] failed to follow [param suit] in front of everyone.
func has_shown_void(seat: Hearts.Seat, suit: PlayingCard.Suit) -> bool:
	return _voids.has(_key(seat, suit))


## The off-suit card that showed the void, or null.
func void_evidence(seat: Hearts.Seat, suit: PlayingCard.Suit) -> PlayingCard:
	var found: PlayingCard = _voids.get(_key(seat, suit))
	return found


## The first other seat, clockwise from this one, that has shown a void in
## [param suit]. Check [method any_other_void] first.
func other_void_seat(suit: PlayingCard.Suit) -> Hearts.Seat:
	var seat: Hearts.Seat = Hearts.next_seat(_seat)
	while seat != _seat:
		if has_shown_void(seat, suit):
			return seat
		seat = Hearts.next_seat(seat)
	return _seat


func any_other_void(suit: PlayingCard.Suit) -> bool:
	return other_void_seat(suit) != _seat


## The cards of a suit that are in another seat's hand: not played and not
## held here. Empty when [member can_count] is false.
func outstanding(suit: PlayingCard.Suit) -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	if not _can_count:
		return cards
	for rank_value: int in range(PlayingCard.Rank.TWO, PlayingCard.Rank.ACE + 1):
		var card: PlayingCard = PlayingCard.of(suit, rank_value as PlayingCard.Rank)
		if not _played.has(card) and not _hand.has(card):
			cards.append(card)
	return cards


## True when the queen of spades is known to be in another seat's hand.
func queen_is_out() -> bool:
	var queen: PlayingCard = PlayingCard.of(PlayingCard.Suit.SPADES, PlayingCard.Rank.QUEEN)
	return _can_count and not _played.has(queen) and not _hand.has(queen)


## True when another seat holds a card of the suit above [param card] and
## no other seat holds one below it. Led by this seat, such a card cannot
## win: whoever holds the higher card must follow with a card above it.
func cannot_win_if_led(card: PlayingCard) -> bool:
	var others: Array[PlayingCard] = outstanding(card.suit)
	if others.is_empty():
		return false
	for other: PlayingCard in others:
		if other.rank < card.rank:
			return false
	return true


func _note_plays(plays: Array[TrickPlay]) -> void:
	if plays.is_empty():
		return
	var led: PlayingCard.Suit = plays[0].card.suit
	for play: TrickPlay in plays:
		_played.append(play.card)
		if play.card.suit != led and not _voids.has(_key(play.seat, led)):
			_voids[_key(play.seat, led)] = play.card


func _key(seat: Hearts.Seat, suit: PlayingCard.Suit) -> int:
	return seat * Hearts.SEAT_COUNT + suit
