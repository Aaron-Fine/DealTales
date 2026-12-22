# SPDX-License-Identifier: MPL-2.0
class_name TableSnapshot
extends RefCounted
## The permitted view of the table that a [TableView] is asked to show.
## Read-only. It holds only what the audience may see.
##
## [member fixture_id] is the public name of the hand: a scenario's ID, or
## the match ID and hand number of a dealt hand. It is never a deal's
## private ID, which with a seed would rebuild every hand.

var fixture_id: StringName:
	get:
		return _fixture_id

## One entry per seat, in [enum Hearts.Seat] order.
var seats: Array[TableSeatView]:
	get:
		return _seats.duplicate()

var trick: Array[TrickPlay]:
	get:
		return _trick.duplicate()

## The seat that leads the trick. Meaningful only when [member has_leader].
var leader: Hearts.Seat:
	get:
		return _leader

## False while a full hand is still passing. Who leads depends on who will
## hold the two of clubs, which no seat may know before the exchange.
var has_leader: bool:
	get:
		return _has_leader

var scores: Array[int]:
	get:
		return _scores.duplicate()

## The number of the hand on the table, from 1. Zero in the lesson.
var hand_number: int:
	get:
		return _hand_number

## Match totals before this hand, indexed by [enum Hearts.Seat]. Empty in
## the lesson. [member scores] holds the points taken in this hand.
var totals: Array[int]:
	get:
		return _totals.duplicate()

var hearts_broken: bool:
	get:
		return _hearts_broken

var tricks_settled: int:
	get:
		return _tricks_settled

var _tricks_settled: int = 0
var _hand_number: int = 0
var _totals: Array[int] = []
var _hearts_broken: bool = false
var _has_leader: bool = true
var _fixture_id: StringName
var _seats: Array[TableSeatView] = []
var _trick: Array[TrickPlay] = []
var _leader: Hearts.Seat
var _scores: Array[int] = []


func _init(
	view_fixture_id: StringName,
	view_seats: Array[TableSeatView],
	view_trick: Array[TrickPlay],
	view_leader: Hearts.Seat,
	view_scores: Array[int]
) -> void:
	_fixture_id = view_fixture_id
	_seats = view_seats.duplicate()
	_trick = view_trick.duplicate()
	_leader = view_leader
	_scores = view_scores.duplicate()


## The cards in view that cost points under the given rules, in seat order
## and then hand order. A concealed hand contributes nothing, because its
## cards are not in this view at all.
func penalty_cards(rules: HeartsRulesSnapshot) -> Array[PlayingCard]:
	var found: Array[PlayingCard] = []
	for seat_view: TableSeatView in _seats:
		for card: PlayingCard in seat_view.cards:
			if rules.penalty_for(card) > 0:
				found.append(card)
	for play: TrickPlay in _trick:
		if rules.penalty_for(play.card) > 0:
			found.append(play.card)
	return found


## Every hand face up, as the v0.1 lesson plays.
static func open_view(state: HeartsState) -> TableSnapshot:
	var seat_views: Array[TableSeatView] = []
	for seat: Hearts.Seat in Hearts.seats():
		seat_views.append(TableSeatView.new(seat, true, state.hand(seat)))
	return TableSnapshot.new(
		state.fixture_id, seat_views, state.trick(), state.leader, state.scores()
	)


## What the audience may see of a hand. The learner's cards are always face
## up. Every other seat is face up only in open play. A concealed seat is a
## count of card backs and carries no card.
## [param leader_known] is false while a full hand is passing.
static func audience_view(
	state: HeartsState,
	visibility: Hearts.Visibility,
	number: int,
	match_totals: Array[int],
	leader_known: bool = true
) -> TableSnapshot:
	var seat_views: Array[TableSeatView] = []
	for seat: Hearts.Seat in Hearts.seats():
		var face_up: bool = Hearts.is_learner(seat) or visibility == Hearts.Visibility.OPEN
		seat_views.append(TableSeatView.new(seat, face_up, state.hand(seat)))
	# An unknown leader is never copied in, whatever the position holds.
	var leader_shown: Hearts.Seat = state.leader if leader_known else Hearts.Seat.WILLIAM
	var view: TableSnapshot = TableSnapshot.new(
		state.fixture_id, seat_views, state.trick(), leader_shown, state.scores()
	)
	view._tricks_settled = state.tricks_settled
	view._hand_number = number
	view._totals = match_totals.duplicate()
	view._hearts_broken = state.hearts_broken
	view._has_leader = leader_known
	return view
