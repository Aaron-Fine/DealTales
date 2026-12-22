# SPDX-License-Identifier: MPL-2.0
class_name HeartsDeal
extends RefCounted
## The cards of one hand as they were dealt, before any pass. Read-only.
##
## A hand restarts from its deal. A seeded deal also records the random
## state it was drawn from and the state it left, so the same hand can be
## dealt again and the next hand follows from it.

const HAND_SIZE: int = 13

## The private replay ID, for example [code]hearts.seed.42/hand1[/code].
## With the seed it rebuilds every hand, so it belongs to the host's record
## and never to anything shown to an audience.
var deal_id: StringName:
	get:
		return _deal_id

## Counted from 1. It decides the direction of the pass.
var hand_number: int:
	get:
		return _hand_number

## False for a deal a test or a scenario wrote out by hand.
var is_seeded: bool:
	get:
		return _random_before != 0

var random_before: int:
	get:
		return _random_before

var random_after: int:
	get:
		return _random_after

var _deal_id: StringName
var _hand_number: int
var _random_before: int = 0
var _random_after: int = 0
var _hands: Array[CardList] = []
var _unknown_cards: int = 0


## Shuffles from the given random state and deals one card at a time,
## starting with the first seat.
static func from_random(prefix: StringName, number: int, random_state: int) -> HeartsDeal:
	var random: DealRandom = DealRandom.from_state(random_state)
	if random == null:
		return null
	var deal: HeartsDeal = HeartsDeal.new()
	deal._deal_id = StringName("%s/hand%d" % [prefix, number])
	deal._hand_number = number
	deal._random_before = random_state
	var piles: Array[CardList] = [CardList.new(), CardList.new(), CardList.new(), CardList.new()]
	var deck: Array[PlayingCard] = random.shuffled_deck()
	for index: int in range(deck.size()):
		piles[index % Hearts.SEAT_COUNT].add(deck[index])
	deal._random_after = random.state
	deal._set_hands(piles)
	return deal


## A deal written out by hand, one list of card IDs per seat from the first
## seat. Check [method is_complete] before playing it.
static func from_ids(
	id: StringName, number: int, hands_by_seat: Array[PackedStringArray]
) -> HeartsDeal:
	var deal: HeartsDeal = HeartsDeal.new()
	deal._deal_id = id
	deal._hand_number = number
	var piles: Array[CardList] = []
	for card_ids: PackedStringArray in hands_by_seat:
		var pile: CardList = CardList.new()
		for card_id: String in card_ids:
			var card: PlayingCard = PlayingCard.from_id(StringName(card_id))
			if card == null:
				deal._unknown_cards += 1
			else:
				pile.add(card)
		piles.append(pile)
	deal._set_hands(piles)
	return deal


## One seat's cards in hand order: clubs, diamonds, spades, hearts, each
## from low to high.
func hand(seat: Hearts.Seat) -> Array[PlayingCard]:
	return _hands[seat].cards()


func hands() -> Array[CardList]:
	var copies: Array[CardList] = []
	for pile: CardList in _hands:
		copies.append(pile.copy())
	return copies


## True when four seats hold thirteen cards each, all 52 are distinct and
## the hand number is at least 1.
func is_complete() -> bool:
	if _unknown_cards > 0 or _hands.size() != Hearts.SEAT_COUNT or _deal_id == &"":
		return false
	if _hand_number < 1:
		return false
	var seen: Array[PlayingCard] = []
	for pile: CardList in _hands:
		if pile.size() != HAND_SIZE:
			return false
		for card: PlayingCard in pile.cards():
			if seen.has(card):
				return false
			seen.append(card)
	return true


## Private identity of the four sorted hands, independent of replay metadata.
func hands_key() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for pile: CardList in _hands:
		parts.append(pile.ids())
	return "|".join(parts)


func fingerprint() -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append(
		"%s hand=%d random=%d>%d" % [_deal_id, _hand_number, _random_before, _random_after]
	)
	for pile: CardList in _hands:
		parts.append("[%s]" % pile.ids())
	return " ".join(parts)


func _set_hands(piles: Array[CardList]) -> void:
	_hands.clear()
	for pile: CardList in piles:
		var sorted: Array[PlayingCard] = pile.cards()
		sorted.sort_custom(PlayingCard.hand_order)
		_hands.append(CardList.new(sorted))
