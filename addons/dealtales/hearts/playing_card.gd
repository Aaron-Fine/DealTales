# SPDX-License-Identifier: MPL-2.0
class_name PlayingCard
extends RefCounted
## One card of a standard deck. Read-only.
##
## Cards are shared definitions. Get them from [method of] or
## [method from_id], which always return the same object for the same card,
## so two references to one card compare equal. The table below is a constant
## list of definitions. It holds no play state.

enum Suit { CLUBS = 0, DIAMONDS = 1, SPADES = 2, HEARTS = 3 }

enum Rank {
	TWO = 2,
	THREE = 3,
	FOUR = 4,
	FIVE = 5,
	SIX = 6,
	SEVEN = 7,
	EIGHT = 8,
	NINE = 9,
	TEN = 10,
	JACK = 11,
	QUEEN = 12,
	KING = 13,
	ACE = 14,
}

const SUIT_CODES: String = "CDSH"
const RANK_CODES: String = "23456789TJQKA"
## Thirteen hearts and the queen of spades.
const PENALTY_CARD_COUNT: int = 14

static var _cards: Dictionary[StringName, PlayingCard] = {}

## Stable external ID. Rank code then suit code, for example [code]JC[/code],
## [code]9C[/code], [code]TD[/code], [code]QS[/code].
var id: StringName:
	get:
		return _id

var suit: Suit:
	get:
		return _suit

var rank: Rank = Rank.TWO:
	get:
		return _rank

var _id: StringName
var _suit: Suit
var _rank: Rank = Rank.TWO


func _init(card_suit: Suit, card_rank: Rank) -> void:
	_suit = card_suit
	_rank = card_rank
	_id = StringName(RANK_CODES[card_rank - Rank.TWO] + SUIT_CODES[card_suit])


static func of(card_suit: Suit, card_rank: Rank) -> PlayingCard:
	_ensure_cards()
	var key: StringName = StringName(RANK_CODES[card_rank - Rank.TWO] + SUIT_CODES[card_suit])
	return _cards[key]


## Returns the card for an external ID, or null when the ID names no card.
static func from_id(card_id: StringName) -> PlayingCard:
	_ensure_cards()
	var found: PlayingCard = _cards.get(card_id)
	return found


static func all_suits() -> Array[Suit]:
	return [Suit.CLUBS, Suit.DIAMONDS, Suit.SPADES, Suit.HEARTS]


func is_queen_of_spades() -> bool:
	return _suit == Suit.SPADES and _rank == Rank.QUEEN


func is_heart() -> bool:
	return _suit == Suit.HEARTS


## True for the cards that can carry penalty points under any Hearts ruleset.
func is_penalty_card() -> bool:
	return is_heart() or is_queen_of_spades()


## Rank first, then the stable suit order clubs, diamonds, spades, hearts.
static func sorts_before(left: PlayingCard, right: PlayingCard) -> bool:
	if left.rank != right.rank:
		return left.rank < right.rank
	return left.suit < right.suit


## Suit first in the stable suit order, then rank. The order of a held hand.
static func hand_order(left: PlayingCard, right: PlayingCard) -> bool:
	if left.suit != right.suit:
		return left.suit < right.suit
	return left.rank < right.rank


## All 52 cards in [method hand_order]. A fresh array each call.
static func deck() -> Array[PlayingCard]:
	_ensure_cards()
	var cards: Array[PlayingCard] = []
	for card_suit: Suit in all_suits():
		for rank_value: int in range(Rank.TWO, Rank.ACE + 1):
			cards.append(of(card_suit, rank_value as Rank))
	return cards


func is_two_of_clubs() -> bool:
	return _suit == Suit.CLUBS and _rank == Rank.TWO


func _to_string() -> String:
	return String(_id)


static func _ensure_cards() -> void:
	if not _cards.is_empty():
		return
	for card_suit: Suit in all_suits():
		for rank_value: int in range(Rank.TWO, Rank.ACE + 1):
			var card: PlayingCard = PlayingCard.new(card_suit, rank_value as Rank)
			_cards[card.id] = card
