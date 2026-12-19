# SPDX-License-Identifier: MPL-2.0
class_name TableSnapshot
extends RefCounted
## The permitted view of the table that a [TableView] is asked to show.
## Read-only. It holds only what the audience may see.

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

var leader: Hearts.Seat:
	get:
		return _leader

var scores: Array[int]:
	get:
		return _scores.duplicate()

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


## Every hand face up, as the v0.1 lesson plays.
static func open_view(state: HeartsState) -> TableSnapshot:
	var seat_views: Array[TableSeatView] = []
	for seat: Hearts.Seat in Hearts.seats():
		seat_views.append(TableSeatView.new(seat, true, state.hand(seat)))
	return TableSnapshot.new(
		state.fixture_id, seat_views, state.trick(), state.leader, state.scores()
	)
