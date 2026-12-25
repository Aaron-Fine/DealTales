# SPDX-License-Identifier: MPL-2.0
class_name CribbageGame
extends DuelGame
## Six-card Cribbage for two.
##
## Each side lays two of six cards away to the crib, which counts for the
## dealer. The top card is turned as the starter. Cards are laid in turn
## without passing 31 and score as they fall. Then both hands and the crib
## are counted, the non-dealer first. The first to the target wins at once.

const LAY_AWAY: StringName = &"lay_away"
const PLAY: StringName = &"play"
const SHOW: StringName = &"show"
const COUNT: StringName = &"count"

const TARGET: StringName = &"target"
const COUNTING: StringName = &"counting"
const TABLE_COUNTS: int = 0
const YOU_COUNT: int = 1
## The best hand there is.
const MOST: int = 29

var _hands: Array[Array] = [[], []]
var _kept: Array[Array] = [[], []]
var _away: Array[Array] = [[], []]
var _deck: Array[PlayingCard] = []
var _starter: PlayingCard
var _laid: Array[CribbageView.Laid] = []
var _count_from: int = 0
var _count: int = 0
var _show_step: int = 0
## True once a side has said “go” in this count.
var _go_said: bool = false
var _crib_open: bool = false


static func default_rules() -> DuelRules:
	return (
		DuelRules
		. of(
			Duel.GameId.CRIBBAGE,
			[
				DuelOption.of(
					TARGET,
					"Match length",
					"The first to this many points wins at once.",
					[121, 61, 31],
					[
						"121 points, the full game",
						"61 points, once around",
						"31 points, a short one"
					]
				),
				DuelOption.of(
					COUNTING,
					"Counting hands",
					"Counting your own hand first is the best practice there is.",
					[TABLE_COUNTS, YOU_COUNT],
					["The table counts for you", "You count first"]
				),
			]
		)
	)


func legal_moves() -> Array[DuelMove]:
	var moves: Array[DuelMove] = []
	if is_deal_over():
		return moves
	var hand: Array[PlayingCard] = _cards_of(_turn)
	match phase:
		LAY_AWAY:
			for first: int in range(hand.size()):
				for second: int in range(first + 1, hand.size()):
					moves.append(DuelMove.of(LAY_AWAY, null, [hand[first], hand[second]]))
		PLAY:
			for card: PlayingCard in hand:
				if _fits(card):
					moves.append(DuelMove.of(PLAY, card))
		SHOW:
			for amount: int in range(MOST + 1):
				var move: DuelMove = DuelMove.of(COUNT)
				move.amount = amount
				moves.append(move)
	return moves


func view(side: Duel.Seat) -> DuelView:
	var seen: CribbageView = CribbageView.new()
	_fill(seen, side)
	seen.starter = _starter
	seen.laid = _laid.duplicate()
	seen.count_from = _count_from
	seen.count = _count
	seen.away.assign(_away[side])
	seen.crib_count = _away[0].size() + _away[1].size()
	if _crib_open:
		seen.crib = _crib()
	seen.target = rules.value(TARGET)
	return seen


func all_cards() -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = _deck.duplicate()
	for side: Duel.Seat in Duel.sides():
		cards.append_array(_hands[side])
		cards.append_array(_away[side])
	for each: CribbageView.Laid in _laid:
		cards.append(each.card)
	if _starter != null:
		cards.append(_starter)
	return cards


func _cards_of(side: Duel.Seat) -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	cards.assign(_hands[side])
	return cards


func _crib() -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	cards.append_array(_away[0])
	cards.append_array(_away[1])
	return by_rank(cards)


func _deal() -> void:
	_deck = _random.shuffled_deck()
	_starter = null
	_laid = []
	_count_from = 0
	_count = 0
	_go_said = false
	_crib_open = false
	_away = [[], []]
	_kept = [[], []]
	for side: Duel.Seat in Duel.sides():
		_hands[side] = by_rank(_deck.slice(side * 6, side * 6 + 6))
	_deck = _deck.slice(12)
	phase = LAY_AWAY
	# The other side's choice is made before the learner's, so it cannot
	# follow from it.
	_turn = Duel.Seat.OPPONENT
	_tell(
		&"deal",
		dealer,
		(
			"%s. The crib counts for %s."
			% [
				DuelText.does(dealer, "deal"),
				"you" if dealer == Duel.Seat.LEARNER else DuelText.OPPONENT
			]
		)
	)


func _check(side: Duel.Seat, move: DuelMove) -> DuelCheck:
	match phase:
		LAY_AWAY:
			return _check_away(side, move)
		PLAY:
			return _check_play(side, move)
	if move.kind != COUNT or move.amount < 0 or move.amount > MOST:
		return DuelCheck.no(&"count_range", "Say a number from 0 to 29.")
	return DuelCheck.yes()


func _check_away(side: Duel.Seat, move: DuelMove) -> DuelCheck:
	if move.kind != LAY_AWAY or move.cards.size() != 2 or move.cards[0] == move.cards[1]:
		return DuelCheck.no(&"two_cards", "Lay away exactly two cards.")
	for card: PlayingCard in move.cards:
		if not _hands[side].has(card):
			return DuelCheck.no(&"not_held", "That card is not in this hand.")
	return DuelCheck.yes()


func _check_play(side: Duel.Seat, move: DuelMove) -> DuelCheck:
	if move.kind != PLAY or move.card == null or not _hands[side].has(move.card):
		return DuelCheck.no(&"not_held", "Play a card from your hand.")
	if not _fits(move.card):
		return DuelCheck.no(
			&"over_31",
			"That would make %d. The count may not pass 31." % (_count + pips(move.card)),
			[move.card]
		)
	return DuelCheck.yes()


func _commit(side: Duel.Seat, move: DuelMove) -> void:
	match phase:
		LAY_AWAY:
			_lay_away(side, move.cards)
		PLAY:
			_play(side, move.card)
		SHOW:
			_show_one(move.amount)


func _lay_away(side: Duel.Seat, cards: Array[PlayingCard]) -> void:
	for card: PlayingCard in cards:
		_hands[side].erase(card)
		_away[side].append(card)
	_kept[side] = _hands[side].duplicate()
	_turn = Duel.Seat.LEARNER
	_tell(&"laid_away", side, "%s two cards away to the crib." % DuelText.does(side, "lay"))
	if side == Duel.Seat.OPPONENT:
		return
	_starter = _deck.pop_back()
	phase = PLAY
	_turn = Duel.other(dealer)
	_tell(
		&"cut",
		dealer,
		"%s is the starter." % DuelText.capital(HeartsRuleText.card_phrase(_starter)),
		[_starter]
	)
	if _starter.rank == PlayingCard.Rank.JACK:
		_score(
			&"heels",
			dealer,
			2,
			"A jack is turned up, which gives the dealer 2: “two for his heels”.",
			[_starter]
		)


func _fits(card: PlayingCard) -> bool:
	return _count + pips(card) <= CribbagePeg.LIMIT


func _can_play(side: Duel.Seat) -> bool:
	for card: PlayingCard in _hands[side]:
		if _fits(card):
			return true
	return false


func _play(side: Duel.Seat, card: PlayingCard) -> void:
	_hands[side].erase(card)
	_laid.append(CribbageView.Laid.new(side, card))
	_count += pips(card)
	var open: Array[PlayingCard] = []
	for each: CribbageView.Laid in _laid.slice(_count_from):
		open.append(each.card)
	var peg: CribbagePeg = CribbagePeg.of(open)
	var said: String = (
		"%s %s for %d." % [DuelText.does(side, "play"), HeartsRuleText.card_phrase(card), _count]
	)
	var other: Duel.Seat = Duel.other(side)
	var full: bool = _count == CribbagePeg.LIMIT
	_turn = other
	if not full and not _can_play(other):
		_turn = side
	if peg.points > 0:
		said += " %s." % DuelText.capital(peg.text())
		if _score(&"peg", side, peg.points, said, peg.cards):
			return
	else:
		_tell(&"play", side, said, [card])
	var spent: bool = _hands[0].is_empty() and _hands[1].is_empty()
	if full:
		_turn = other if not _hands[other].is_empty() else side
		_start_count(spent)
	elif not _can_play(other) and not _can_play(side):
		var words: String = "one for the last card" if spent else "one for the go"
		if _score(&"go", side, 1, "Nobody can play. %s, %s." % [_whose(side), words], [card]):
			return
		_turn = other if not _hands[other].is_empty() else side
		_start_count(spent)
	elif not _can_play(other) and not _go_said and not _hands[other].is_empty():
		_go_said = true
		_tell(
			&"says_go",
			other,
			(
				"%s “go”: nothing %s fits under 31."
				% [
					DuelText.does(other, "say"),
					"you hold" if other == Duel.Seat.LEARNER else "in that hand"
				]
			)
		)


static func _whose(side: Duel.Seat) -> String:
	return "For you" if side == Duel.Seat.LEARNER else "For %s" % DuelText.OPPONENT


func _start_count(spent: bool) -> void:
	_count = 0
	_go_said = false
	_count_from = _laid.size()
	if not spent:
		_tell(&"new_count", _turn, "The count starts again from nothing.")
		return
	phase = SHOW
	_show_step = 0
	_run_show()


## Counts on until the learner has to say a number first.
func _run_show() -> void:
	while phase == SHOW:
		if rules.value(COUNTING) == YOU_COUNT and _show_side() == Duel.Seat.LEARNER:
			_turn = Duel.Seat.LEARNER
			_crib_open = _show_step == 2
			_tell(
				&"ask_count",
				Duel.Seat.LEARNER,
				"What is %s worth?" % ("your crib" if _show_step == 2 else "your hand"),
				_shown_cards()
			)
			return
		_show_one(-1)


func _show_side() -> Duel.Seat:
	return Duel.other(dealer) if _show_step == 0 else dealer


func _shown_cards() -> Array[PlayingCard]:
	if _show_step == 2:
		return _crib()
	var cards: Array[PlayingCard] = []
	cards.assign(_kept[_show_side()])
	return cards


func _show_one(claimed: int) -> void:
	var side: Duel.Seat = _show_side()
	var is_crib: bool = _show_step == 2
	_crib_open = is_crib
	var cards: Array[PlayingCard] = _shown_cards()
	var event: CribbageShow = CribbageShow.new()
	event.kind = &"show"
	event.side = side
	event.cards = cards
	event.is_crib = is_crib
	event.claimed = claimed
	event.count = CribbageCount.of(cards, _starter, is_crib)
	var whose: String = "Your" if side == Duel.Seat.LEARNER else "%s’s" % DuelText.OPPONENT
	event.text = (
		"%s %s: %s" % [whose, "crib" if is_crib else "hand", event.count.spoken().to_lower()]
	)
	event.points = event.count.total
	var ended: bool = _add_points(side, event.points)
	if with_audience:
		event.view = audience_view()
	_events.append(event)
	if ended:
		_end_match()
		return
	_show_step += 1
	if _show_step == 3:
		phase = DEAL_OVER
		_tell(&"deal_over", dealer, "The deal is counted.")
	elif claimed >= 0:
		_run_show()


func _add_points(side: Duel.Seat, points: int) -> bool:
	var target: int = rules.value(TARGET)
	var gained: int = mini(points, target - scores[side])
	scores[side] += gained
	deal_points[side] += gained
	return scores[side] >= target


## Scores and tells of it. Returns true when that ended the match.
func _score(
	kind: StringName, side: Duel.Seat, points: int, text: String, cards: Array[PlayingCard]
) -> bool:
	var ended: bool = _add_points(side, points)
	_tell(kind, side, text, cards, points)
	if ended:
		_end_match()
	return ended


func _end_match() -> void:
	phase = MATCH_OVER
	var won: Duel.Seat = winner()
	var text: String = "%s out with %d." % [DuelText.does(won, "peg"), scores[won]]
	var skunk: String = skunk_text(scores[Duel.other(won)], rules.value(TARGET))
	if not skunk.is_empty():
		text += " " + skunk
	_tell(&"match_over", won, text)


## What a wide win is called, or nothing. A skunk leaves the loser more than
## thirty behind in the full game and a double one more than sixty, or as
## much of a shorter game: a quarter and a half.
static func skunk_text(loser_score: int, target: int) -> String:
	if loser_score * 2 <= target - 1:
		return "A double skunk, won by half the board."
	if loser_score * 4 <= target * 3 - 3:
		return "A skunk, won by a quarter of the board."
	return ""
