# SPDX-License-Identifier: MPL-2.0
class_name DuelTestSupport
extends RefCounted
## Arranged positions for the two-player games. A game built here holds a
## full deck with chosen cards in chosen places, so a test can start from
## a hand worked out on paper.


## "4H 5H TD" as cards.
static func cards(names: String) -> Array[PlayingCard]:
	var found: Array[PlayingCard] = []
	for id: String in names.split(" ", false):
		found.append(PlayingCard.from_id(StringName(id)))
	return found


static func card(id: String) -> PlayingCard:
	return PlayingCard.from_id(StringName(id))


## The IDs in the order given, for a readable assertion.
static func ids(of_cards: Array[PlayingCard]) -> String:
	return DuelView.ids(of_cards)


static func group_ids(groups: Array[Array]) -> Array[String]:
	var found: Array[String] = []
	for group: Array in groups:
		var typed: Array[PlayingCard] = []
		typed.assign(group)
		found.append(ids(DuelGame.by_rank(typed)))
	found.sort()
	return found


static func move(kind: StringName, played: String = "", others: String = "") -> DuelMove:
	return DuelMove.of(kind, card(played) if played != "" else null, cards(others))


static func as_cards(some: Array) -> Array[PlayingCard]:
	var found: Array[PlayingCard] = []
	found.assign(some)
	return found


static func rest_of_deck(used: Array[PlayingCard]) -> Array[PlayingCard]:
	var left: Array[PlayingCard] = []
	for each: PlayingCard in PlayingCard.deck():
		if not used.has(each):
			left.append(each)
	return left


## Six cards each and a starter, with the learner to lay away second.
static func cribbage(
	learner: String, other: String, starter: String, learner_deals: bool, target: int = 121
) -> CribbageGame:
	var rules: DuelRules = CribbageGame.default_rules()
	rules.choose(CribbageGame.TARGET, target)
	var game: CribbageGame = CribbageGame.new(rules, 1)
	game.deal_next()
	game.dealer = Duel.Seat.LEARNER if learner_deals else Duel.Seat.OPPONENT
	game._hands = [cards(learner), cards(other)]
	game._deck = rest_of_deck(cards(learner) + cards(other) + cards(starter))
	game._deck.append(card(starter))
	return game


## The learner to draw first, with the top of the stock last in
## [param stock_top].
static func gin(learner: String, other: String, upcard: String, stock_top: String = "") -> GinGame:
	var game: GinGame = GinGame.new(GinGame.default_rules(), 1)
	game.deal_next()
	game.dealer = Duel.Seat.OPPONENT
	game._turn = Duel.Seat.LEARNER
	game._hands = [cards(learner), cards(other)]
	game._discards = cards(upcard)
	game._stock = rest_of_deck(cards(learner) + cards(other) + cards(upcard) + cards(stock_top))
	game._stock.append_array(cards(stock_top))
	return game


## The learner to play first.
static func cassino(learner: String, other: String, table: String) -> CassinoGame:
	var game: CassinoGame = CassinoGame.new(CassinoGame.default_rules(), 1)
	game.deal_next()
	game.dealer = Duel.Seat.OPPONENT
	game._turn = Duel.Seat.LEARNER
	game._hands = [cards(learner), cards(other)]
	game._loose = cards(table)
	game._deck = rest_of_deck(cards(learner) + cards(other) + cards(table))
	return game


static func kinds(events: Array[DuelEvent]) -> Array[StringName]:
	var found: Array[StringName] = []
	for event: DuelEvent in events:
		found.append(event.kind)
	return found


static func reasons(moves: Array[DuelMove]) -> Array[String]:
	var found: Array[String] = []
	for each: DuelMove in moves:
		found.append(each.fingerprint())
	return found
