# SPDX-License-Identifier: MPL-2.0
class_name PassExchange
extends RefCounted
## The completed pass of one hand: what every seat gave and received.
## Read-only. It holds every seat's cards, so only the session and a
## finished hand's record may hold it. An audience gets a [PassView].

var direction: Hearts.PassDirection = Hearts.PassDirection.LEFT:
	get:
		return _direction

var _direction: Hearts.PassDirection = Hearts.PassDirection.LEFT
var _given: Array[CardList] = []


func _init(pass_direction: Hearts.PassDirection, given_by_seat: Array[CardList]) -> void:
	_direction = pass_direction
	for pile: CardList in given_by_seat:
		_given.append(pile.copy())


func given(seat: Hearts.Seat) -> Array[PlayingCard]:
	return _given[seat].cards()


func target(seat: Hearts.Seat) -> Hearts.Seat:
	return Hearts.pass_target(seat, _direction)


## The seat whose cards [param seat] receives.
func source(seat: Hearts.Seat) -> Hearts.Seat:
	for other: Hearts.Seat in Hearts.seats():
		if target(other) == seat:
			return other
	return seat


func received(seat: Hearts.Seat) -> Array[PlayingCard]:
	return _given[source(seat)].cards()
