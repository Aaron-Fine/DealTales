# SPDX-License-Identifier: MPL-2.0
class_name GinGame
extends DuelGame
## Gin Rummy for two.
##
## Ten cards each and one turned up. The side that did not deal may take
## it, then the dealer may, and if both pass the first side draws from the
## stock. From then on a turn is a draw from either pile and a discard. A
## side whose loose cards cost ten or less may knock as it discards. The
## other side then lays off what it can on the knocker's melds. The lower
## deadwood scores the difference. Level or lower for the other side is an
## undercut. With nothing loose it is gin, and nothing may be laid off.

const UPCARD: StringName = &"upcard"
const DRAW: StringName = &"draw"
const DISCARD: StringName = &"discard"

const TAKE: StringName = &"take"
const PASS: StringName = &"pass"
const STOCK: StringName = &"stock"
const KNOCK: StringName = &"knock"

const TARGET: StringName = &"target"
const LIMIT: StringName = &"limit"
const BONUSES: StringName = &"bonuses"
const MODERN: int = 25
const CLASSIC: int = 20
const HAND: int = 10
## With this many cards left in the stock and no knock the deal is void.
const STOCK_FLOOR: int = 2

var _hands: Array[Array] = [[], []]
var _took: Array[Array] = [[], []]
var _let_go: Array[Array] = [[], []]
var _stock: Array[PlayingCard] = []
var _discards: Array[PlayingCard] = []
var _just_taken: PlayingCard
var _stock_only: bool = false
var _ending: GinEnding
var _next: Duel.Seat = Duel.Seat.LEARNER


static func default_rules() -> DuelRules:
	return (
		DuelRules
		. of(
			Duel.GameId.GIN,
			[
				DuelOption.of(
					TARGET,
					"Match length",
					"The first player to reach this score wins.",
					[100, 50, 1],
					["100 points", "50 points", "One deal"]
				),
				DuelOption.of(
					LIMIT,
					"Knocking",
					"The most your loose cards may cost when you knock.",
					[10, 5, 0],
					["At 10 or less", "At 5 or less", "Only with gin"]
				),
				DuelOption.of(
					BONUSES,
					"Bonuses",
					"What going gin and undercutting a knock are worth.",
					[CLASSIC, MODERN],
					["Gin 20, undercut 10", "Gin 25, undercut 25"]
				),
			]
		)
	)


static func gin_bonus(rules_in_play: DuelRules) -> int:
	return rules_in_play.value(BONUSES)


static func undercut_bonus(rules_in_play: DuelRules) -> int:
	return 25 if rules_in_play.value(BONUSES) == MODERN else 10


func legal_moves() -> Array[DuelMove]:
	var moves: Array[DuelMove] = []
	match phase:
		UPCARD:
			moves.append(DuelMove.of(TAKE))
			moves.append(DuelMove.of(PASS))
		DRAW:
			moves.append(DuelMove.of(STOCK))
			if not _stock_only:
				moves.append(DuelMove.of(TAKE))
		DISCARD:
			for card: PlayingCard in _cards_of(_turn):
				for kind: StringName in [DISCARD, KNOCK]:
					var move: DuelMove = DuelMove.of(kind, card)
					if _check(_turn, move).allowed:
						moves.append(move)
	return moves


func teachable() -> Array[StringName]:
	var topics: Array[StringName] = [phase]
	for move: DuelMove in legal_moves():
		if move.kind == KNOCK:
			topics.append(KNOCK)
			break
	return topics


func view(side: Duel.Seat) -> DuelView:
	var seen: GinView = GinView.new()
	_fill(seen, side)
	seen.discards = _discards.duplicate()
	seen.stock_count = _stock.size()
	seen.other_took.assign(_took[Duel.other(side)])
	seen.other_let_go.assign(_let_go[Duel.other(side)])
	seen.known_mine.assign(_took[side])
	seen.just_taken = _just_taken if _turn == side else null
	seen.stock_only = _stock_only
	seen.limit = rules.value(LIMIT)
	seen.target = rules.value(TARGET)
	seen.ending = _ending
	return seen


func all_cards() -> Array[PlayingCard]:
	return _stock + _discards + _cards_of(Duel.Seat.LEARNER) + _cards_of(Duel.Seat.OPPONENT)


func _cards_of(side: Duel.Seat) -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	cards.assign(_hands[side])
	return cards


## The winner of a deal deals the next, so the loser gets the first choice
## of the card turned up. After a void deal the same side deals again.
func _next_dealer() -> Duel.Seat:
	return _next


func _deal() -> void:
	var deck: Array[PlayingCard] = _random.shuffled_deck()
	for side: Duel.Seat in Duel.sides():
		_hands[side] = by_rank(deck.slice(side * HAND, side * HAND + HAND))
	_took = [[], []]
	_let_go = [[], []]
	_discards = [deck[HAND * 2]]
	_stock = deck.slice(HAND * 2 + 1)
	_just_taken = null
	_stock_only = false
	_ending = null
	phase = UPCARD
	_turn = Duel.other(dealer)
	_tell(
		&"deal",
		dealer,
		(
			"%s. %s is turned up."
			% [
				DuelText.does(dealer, "deal"),
				DuelText.capital(HeartsRuleText.card_phrase(_discards[-1]))
			]
		),
		[_discards[-1]]
	)


func _check(side: Duel.Seat, move: DuelMove) -> DuelCheck:
	match phase:
		UPCARD:
			if move.kind == TAKE or move.kind == PASS:
				return DuelCheck.yes()
			return DuelCheck.no(
				&"take_or_pass", "Take the card turned up or pass. The stock comes after."
			)
		DRAW:
			return _check_draw(move)
	if move.kind != DISCARD and move.kind != KNOCK:
		return DuelCheck.no(&"discard_now", "You have eleven cards. Discard one.")
	if move.card == null or not _hands[side].has(move.card):
		return DuelCheck.no(&"not_held", "Choose a card from your hand.")
	return _check_letting_go(side, move)


func _check_draw(move: DuelMove) -> DuelCheck:
	if move.kind == STOCK:
		return DuelCheck.yes()
	if move.kind != TAKE:
		return DuelCheck.no(&"draw_first", "Draw a card first, from the stock or the pile.")
	if _stock_only:
		return DuelCheck.no(&"stock_only", "Both players passed that card. Draw from the stock.")
	return DuelCheck.yes()


func _check_letting_go(side: Duel.Seat, move: DuelMove) -> DuelCheck:
	if move.card == _just_taken:
		return DuelCheck.no(
			&"just_taken",
			"You took that card from the pile this turn, so it may not go straight back.",
			[move.card]
		)
	if move.kind == KNOCK:
		var after: GinHand = GinHand.best(_without(side, move.card))
		if after.deadwood > rules.value(LIMIT):
			return DuelCheck.no(
				&"too_much_deadwood",
				(
					"Your loose cards would cost %d. To knock they may cost at most %d."
					% [after.deadwood, rules.value(LIMIT)]
				),
				after.loose
			)
	return DuelCheck.yes()


func _without(side: Duel.Seat, card: PlayingCard) -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = _cards_of(side)
	cards.erase(card)
	return cards


func _commit(side: Duel.Seat, move: DuelMove) -> void:
	match move.kind:
		PASS:
			_pass(side)
		TAKE:
			_take(side)
		STOCK:
			var drawn: PlayingCard = _stock.pop_back()
			_hands[side].append(drawn)
			_hands[side].sort_custom(ace_low)
			_stock_only = false
			phase = DISCARD
			_tell(&"stock", side, "%s from the stock." % DuelText.does(side, "draw"))
		DISCARD:
			_discard(side, move.card)
		KNOCK:
			_knock(side, move.card)


func _pass(side: Duel.Seat) -> void:
	_turn = Duel.other(side)
	if side == dealer:
		phase = DRAW
		_stock_only = true
	_tell(
		&"pass",
		side,
		(
			"%s on %s."
			% [DuelText.does(side, "pass", "passes"), HeartsRuleText.card_phrase(_discards[-1])]
		)
	)


func _take(side: Duel.Seat) -> void:
	var card: PlayingCard = _discards.pop_back()
	_hands[side].append(card)
	_hands[side].sort_custom(ace_low)
	_took[side].append(card)
	_just_taken = card
	phase = DISCARD
	_tell(
		&"take",
		side,
		"%s %s." % [DuelText.does(side, "take"), HeartsRuleText.card_phrase(card)],
		[card]
	)


func _put_down(side: Duel.Seat, card: PlayingCard) -> void:
	_hands[side].erase(card)
	_took[side].erase(card)
	_let_go[side].append(card)
	_discards.append(card)
	_just_taken = null


func _discard(side: Duel.Seat, card: PlayingCard) -> void:
	_put_down(side, card)
	_turn = Duel.other(side)
	phase = DRAW
	_tell(
		&"discard",
		side,
		"%s %s." % [DuelText.does(side, "discard"), HeartsRuleText.card_phrase(card)],
		[card]
	)
	if _stock.size() <= STOCK_FLOOR:
		_next = dealer
		phase = DEAL_OVER
		_tell(
			&"void",
			side,
			"Two cards are left in the stock and nobody knocked. The deal is void and nobody scores."
		)


func _knock(side: Duel.Seat, card: PlayingCard) -> void:
	_put_down(side, card)
	var other: Duel.Seat = Duel.other(side)
	var end: GinEnding = GinEnding.new()
	end.kind = &"ending"
	end.knocker = side
	end.knocker_hand = GinHand.best(_cards_of(side))
	end.is_gin = end.knocker_hand.deadwood == 0
	if end.is_gin:
		end.knocker_melds = end.knocker_hand.melds
		end.other_hand = GinHand.best(_cards_of(other))
	else:
		var off: GinLayOff = GinLayOff.best(_cards_of(other), end.knocker_hand.melds)
		end.knocker_melds = off.melds
		end.laid_off = off.laid_off
		end.other_hand = off.hand
	var mine: int = end.knocker_hand.deadwood
	var theirs: int = end.other_hand.deadwood
	end.side = side
	if end.is_gin:
		end.bonus = gin_bonus(rules)
		end.points = theirs + end.bonus
	elif theirs <= mine:
		end.is_undercut = true
		end.side = other
		end.bonus = undercut_bonus(rules)
		end.points = mine - theirs + end.bonus
	else:
		end.points = theirs - mine
	_ending = end.plain()
	scores[end.side] += end.points
	deal_points[end.side] += end.points
	_next = end.side
	phase = DEAL_OVER
	_tell(
		&"gin" if end.is_gin else &"knock",
		side,
		(
			"%s gin!" % DuelText.does(side, "go", "goes")
			if end.is_gin
			else "%s with %d." % [DuelText.does(side, "knock"), mine]
		),
		[card]
	)
	end.text = _ending_text(end, mine, theirs)
	if with_audience:
		end.view = audience_view()
	_events.append(end)
	if scores[end.side] >= rules.value(TARGET):
		phase = MATCH_OVER
		_tell(
			&"match_over",
			end.side,
			(
				"%s the match, %d to %d."
				% [DuelText.does(end.side, "win"), scores[end.side], scores[Duel.other(end.side)]]
			)
		)


func _ending_text(end: GinEnding, mine: int, theirs: int) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if not end.laid_off.is_empty():
		parts.append(
			(
				"%s off %s."
				% [DuelText.does(Duel.other(end.knocker), "lay"), DuelText.list(end.laid_off)]
			)
		)
	if end.is_gin:
		parts.append("No deadwood against %d, and %d for gin." % [theirs, end.bonus])
	elif end.is_undercut:
		parts.append(
			"%d against the knocker’s %d: an undercut, worth %d more." % [theirs, mine, end.bonus]
		)
	else:
		parts.append("Deadwood %d against %d." % [mine, theirs])
	parts.append("%s %s." % [DuelText.does(end.side, "score"), DuelText.points(end.points)])
	return " ".join(parts)
