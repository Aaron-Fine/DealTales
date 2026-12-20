# SPDX-License-Identifier: MPL-2.0
class_name PassView
extends RefCounted
## What the audience may see of a completed pass. Read-only.
##
## Every seat's pass is a count. The cards themselves are present only for
## a seat the audience may see: the learner always, the others in open
## play. A concealed seat's cards are not in this object at all.

var direction: Hearts.PassDirection = Hearts.PassDirection.LEFT:
	get:
		return _direction

## How many cards each seat passed.
var count: int:
	get:
		return _count

## The table once every seat holds its new cards.
var after: TableSnapshot:
	get:
		return _after

var _direction: Hearts.PassDirection = Hearts.PassDirection.LEFT
var _count: int = 0
var _after: TableSnapshot
var _given: Array[CardList] = []
var _received: Array[CardList] = []


func _init(
	exchange: PassExchange, visibility: Hearts.Visibility, table_after: TableSnapshot
) -> void:
	_direction = exchange.direction
	_after = table_after
	_count = exchange.given(Hearts.Seat.LEARNER).size()
	for seat: Hearts.Seat in Hearts.seats():
		var shown: bool = Hearts.is_learner(seat) or visibility == Hearts.Visibility.OPEN
		var none: Array[PlayingCard] = []
		_given.append(CardList.new(exchange.given(seat) if shown else none))
		_received.append(CardList.new(exchange.received(seat) if shown else none))


## The seat that receives what [param seat] passed.
func target(seat: Hearts.Seat) -> Hearts.Seat:
	return Hearts.pass_target(seat, _direction)


## True when the cards of this seat's pass may be shown.
func is_shown(seat: Hearts.Seat) -> bool:
	return _given[seat].size() > 0


## The cards the seat passed. Empty for a concealed seat.
func given(seat: Hearts.Seat) -> Array[PlayingCard]:
	return _given[seat].cards()


## The cards the seat received. Empty for a concealed seat.
func received(seat: Hearts.Seat) -> Array[PlayingCard]:
	return _received[seat].cards()
