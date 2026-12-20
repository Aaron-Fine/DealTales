# SPDX-License-Identifier: MPL-2.0
class_name PassRequest
extends RefCounted
## What the learner is asked to pass. Read-only.

var seat: Hearts.Seat:
	get:
		return _seat

var direction: Hearts.PassDirection = Hearts.PassDirection.LEFT:
	get:
		return _direction

## The seat that will receive the cards.
var target: Hearts.Seat:
	get:
		return Hearts.pass_target(_seat, _direction)

## How many cards to choose.
var count: int:
	get:
		return _count

## The cards to choose from: the asked seat's own hand.
var cards: Array[PlayingCard]:
	get:
		return _cards.duplicate()

var _seat: Hearts.Seat
var _direction: Hearts.PassDirection = Hearts.PassDirection.LEFT
var _count: int
var _cards: Array[PlayingCard] = []


func _init(
	asked_seat: Hearts.Seat,
	pass_direction: Hearts.PassDirection,
	pass_count: int,
	held: Array[PlayingCard]
) -> void:
	_seat = asked_seat
	_direction = pass_direction
	_count = pass_count
	_cards = held.duplicate()
