# SPDX-License-Identifier: MPL-2.0
class_name DealRandom
extends RefCounted
## The project's own random sequence for dealing.
##
## A Lehmer generator, state * 48271 mod (2^31 - 1). The whole state is one
## integer between 1 and 2^31 - 2, so a deal records it, a hand restarts
## from it and a later snapshot can carry it. It does not depend on the
## engine's generator, whose sequence the engine may change. It is meant for
## shuffling cards, not for anything that must resist prediction.

const MODULUS: int = 2147483647
const MULTIPLIER: int = 48271

## The state the next draw starts from.
var state: int:
	get:
		return _state

var _state: int = 1


## Any integer is a valid seed. Seeds that differ by a multiple of
## 2^31 - 2 give the same sequence.
static func from_seed(seed_value: int) -> DealRandom:
	var random: DealRandom = DealRandom.new()
	random._state = posmod(seed_value, MODULUS - 1) + 1
	return random


## Continues a sequence from a recorded state. Returns null for a number
## that is not a state.
static func from_state(recorded_state: int) -> DealRandom:
	if not is_state(recorded_state):
		return null
	var random: DealRandom = DealRandom.new()
	random._state = recorded_state
	return random


static func is_state(value: int) -> bool:
	return value >= 1 and value < MODULUS


## The next number from 0 up to, not including, [param limit].
func next_below(limit: int) -> int:
	_state = (_state * MULTIPLIER) % MODULUS
	return _state % limit


## All 52 cards in a new order.
func shuffled_deck() -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = PlayingCard.deck()
	for index: int in range(cards.size() - 1, 0, -1):
		var other: int = next_below(index + 1)
		var held: PlayingCard = cards[index]
		cards[index] = cards[other]
		cards[other] = held
	return cards
