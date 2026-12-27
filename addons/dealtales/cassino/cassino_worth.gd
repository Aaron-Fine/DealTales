# SPDX-License-Identifier: MPL-2.0
class_name CassinoWorth
extends RefCounted
## What cards are worth to a Cassino pile. The aces and the two Cassinos
## score by themselves. A card and a spade count toward a majority: three
## points for 27 cards and one for seven spades, shared out evenly.

const PER_CARD: float = 3.0 / 27.0
const PER_SPADE: float = 1.0 / 7.0


## Points the card scores on its own.
static func points(card: PlayingCard) -> int:
	if card.id == &"TD":
		return 2
	if card.id == &"2S" or card.rank == PlayingCard.Rank.ACE:
		return 1
	return 0


static func points_in(cards: Array[PlayingCard]) -> int:
	var sum: int = 0
	for card: PlayingCard in cards:
		sum += points(card)
	return sum


static func of(cards: Array[PlayingCard]) -> float:
	var sum: float = 0.0
	for card: PlayingCard in cards:
		sum += points(card) + PER_CARD
		if card.suit == PlayingCard.Suit.SPADES:
			sum += PER_SPADE
	return sum


## The cards a move takes from the table and the card it takes them with.
static func taken_by(seen: CassinoView, move: DuelMove) -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = [move.card]
	cards.append_array(move.cards)
	for number: int in move.builds:
		cards.append_array(seen.build(number).cards())
	return cards


## The dearest set of table cards one card of this number could take.
static func best_take(
	loose: Array[PlayingCard], builds: Array[CassinoBuild], card: PlayingCard, all_pictures: bool
) -> Array[PlayingCard]:
	var best: Array[PlayingCard] = []
	if not CassinoSums.has_number(card):
		for each: PlayingCard in loose:
			if each.rank != card.rank:
				continue
			if all_pictures:
				best.append(each)
			elif best.is_empty() or of([each]) > of(best):
				best = [each]
		return best
	var value: int = DuelGame.order(card)
	for union: Array in CassinoSums.unions(CassinoSums.groups_of(loose, value), 100):
		var cards: Array[PlayingCard] = []
		cards.assign(union)
		if of(cards) > of(best):
			best = cards
	for each: CassinoBuild in builds:
		if each.value == value:
			best.append_array(each.cards())
	return best
