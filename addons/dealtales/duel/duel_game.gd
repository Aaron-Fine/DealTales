# SPDX-License-Identifier: MPL-2.0
@abstract class_name DuelGame
extends RefCounted
## One match of a two-player game: the cards, whose turn it is, what is
## legal and the score. No scene, no text balloon, no waiting.
##
## [method check] never changes anything. [method commit] makes one move
## that [method check] allows and returns what happened, in order. Between
## two deals the phase is [constant DEAL_OVER] and [method deal_next]
## goes on. Every deal comes from one [DealRandom], so a seed and the
## moves made give the same match again.

const DEAL_OVER: StringName = &"deal_over"
const MATCH_OVER: StringName = &"match_over"

## True when the events should carry a view of the table for a scene.
var with_audience: bool = false
## True when that audience sees both hands.
var face_up: bool = false

var rules: DuelRules
var phase: StringName = &""
var dealer: Duel.Seat = Duel.Seat.OPPONENT
var deal_number: int = 0
var scores: Array[int] = [0, 0]
## Points each side made in the deal in play.
var deal_points: Array[int] = [0, 0]

var _random: DealRandom
var _state_before: int = 1
var _scores_before: Array[int] = [0, 0]
var _dealer_before: Duel.Seat = Duel.Seat.LEARNER
var _turn: Duel.Seat = Duel.Seat.LEARNER
var _events: Array[DuelEvent] = []


func _init(match_rules: DuelRules, seed_value: int) -> void:
	rules = match_rules.copy()
	_random = DealRandom.from_seed(seed_value)
	# The first few states of a small seed are small too. Step past them.
	for _index: int in range(4):
		_random.next_below(2)
	dealer = _random.next_below(Duel.SIDE_COUNT) as Duel.Seat


## Deals the first hand, or the next one after a finished deal.
func deal_next() -> Array[DuelEvent]:
	if deal_number > 0 and phase != DEAL_OVER:
		return []
	_events = []
	if deal_number > 0:
		dealer = _next_dealer()
	deal_number += 1
	return _deal_from_here()


## The same cards again from the start of the deal in play, with the
## scores as they stood then. Does nothing once the match is over.
func deal_again() -> Array[DuelEvent]:
	if deal_number == 0 or phase == MATCH_OVER:
		return []
	_random = DealRandom.from_state(_state_before)
	scores = _scores_before.duplicate()
	dealer = _dealer_before
	return _deal_from_here()


func _deal_from_here() -> Array[DuelEvent]:
	_events = []
	_state_before = _random.state
	_scores_before = scores.duplicate()
	_dealer_before = dealer
	deal_points = [0, 0]
	_deal()
	return _events


## What it takes to deal the hand in play again on another day. It names
## every card of the deal, so it belongs to the host and never on screen.
func start_of_deal() -> DuelMark:
	var mark: DuelMark = DuelMark.new()
	var fresh: bool = phase == DEAL_OVER
	mark.random_state = _random.state if fresh else _state_before
	mark.scores = scores.duplicate() if fresh else _scores_before.duplicate()
	mark.dealer = _next_dealer() if fresh else _dealer_before
	mark.deal_number = deal_number + 1 if fresh else deal_number
	return mark


## Goes on from a mark in a game that has dealt nothing yet.
func go_on_from(mark: DuelMark) -> Array[DuelEvent]:
	if deal_number > 0:
		return []
	_random = DealRandom.from_state(mark.random_state)
	scores = mark.scores.duplicate()
	dealer = mark.dealer
	deal_number = mark.deal_number
	return _deal_from_here()


func to_act() -> Duel.Seat:
	return _turn


func is_deal_over() -> bool:
	return phase == DEAL_OVER or phase == MATCH_OVER


func is_match_over() -> bool:
	return phase == MATCH_OVER


## The side that won the match. Only meaningful once it is over.
func winner() -> Duel.Seat:
	return Duel.Seat.LEARNER if scores[0] > scores[1] else Duel.Seat.OPPONENT


## Whether [param side] may make this move now.
func check(side: Duel.Seat, move: DuelMove) -> DuelCheck:
	if is_deal_over():
		return DuelCheck.no(&"deal_over", "This deal is finished.")
	if side != _turn:
		return DuelCheck.no(&"not_your_turn", "It is not your turn yet.")
	if move == null:
		return DuelCheck.no(&"no_move", "Choose something first.")
	return _check(side, move)


## What a learner about to act could be told about, besides the phase
## itself: a knock that is open, a build that could be made.
func teachable() -> Array[StringName]:
	return [phase]


## Makes a move. An illegal one changes nothing and returns no events.
func commit(side: Duel.Seat, move: DuelMove) -> Array[DuelEvent]:
	if not check(side, move).allowed:
		return []
	_events = []
	_commit(side, move)
	return _events


## Every legal move of the side to act. Never empty during a deal.
@abstract func legal_moves() -> Array[DuelMove]

## What one side may know.
@abstract func view(side: Duel.Seat) -> DuelView

## All 52 cards, wherever they are, for the checks that none is lost.
@abstract func all_cards() -> Array[PlayingCard]

@abstract func _deal() -> void

@abstract func _check(side: Duel.Seat, move: DuelMove) -> DuelCheck

@abstract func _commit(side: Duel.Seat, move: DuelMove) -> void

@abstract func _cards_of(side: Duel.Seat) -> Array[PlayingCard]


func _next_dealer() -> Duel.Seat:
	return Duel.other(dealer)


## The learner's view with the other hand added at a face-up table.
func audience_view() -> DuelView:
	var seen: DuelView = view(Duel.Seat.LEARNER)
	if face_up:
		seen.shown = _cards_of(Duel.Seat.OPPONENT)
	return seen


func _tell(
	kind: StringName, side: Duel.Seat, text: String, cards: Array[PlayingCard] = [], points: int = 0
) -> void:
	var event: DuelEvent = DuelEvent.new()
	event.kind = kind
	event.side = side
	event.text = text
	event.cards = cards.duplicate()
	event.points = points
	if with_audience:
		event.view = audience_view()
	_events.append(event)


func _fill(view_to_fill: DuelView, side: Duel.Seat) -> void:
	view_to_fill.side = side
	view_to_fill.phase = phase
	view_to_fill.to_act = _turn
	view_to_fill.dealer = dealer
	view_to_fill.deal_number = deal_number
	view_to_fill.hand = _cards_of(side)
	view_to_fill.other_count = _cards_of(Duel.other(side)).size()
	view_to_fill.scores = scores.duplicate()


## Sorts by rank, then suit: the order these three games are read in.
static func by_rank(cards: Array[PlayingCard]) -> Array[PlayingCard]:
	var sorted: Array[PlayingCard] = cards.duplicate()
	sorted.sort_custom(ace_low)
	return sorted


## Aces are low in all three games.
static func ace_low(left: PlayingCard, right: PlayingCard) -> bool:
	var left_order: int = order(left)
	var right_order: int = order(right)
	if left_order != right_order:
		return left_order < right_order
	return left.suit < right.suit


## 1 for an ace up to 13 for a king.
static func order(card: PlayingCard) -> int:
	return 1 if card.rank == PlayingCard.Rank.ACE else int(card.rank)


## The same cards with one more at the end.
static func with_card(cards: Array[PlayingCard], card: PlayingCard) -> Array[PlayingCard]:
	var all: Array[PlayingCard] = cards.duplicate()
	all.append(card)
	return all


## What a card counts: an ace one, a picture card ten.
static func pips(card: PlayingCard) -> int:
	return mini(order(card), 10)
