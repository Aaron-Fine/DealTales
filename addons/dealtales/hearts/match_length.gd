# SPDX-License-Identifier: MPL-2.0
class_name MatchLength
extends RefCounted
## How long a match runs. The host chooses it before the deal. Read-only.
##
## One hand is the default and the unit everything else is built from. A
## match played to a target reads the target from the ruleset in play.

enum Kind { ONE_HAND = 1, FIXED_HANDS = 2, TO_TARGET = 3 }

const KIND_KEYS: Dictionary[Kind, StringName] = {
	Kind.ONE_HAND: &"one_hand",
	Kind.FIXED_HANDS: &"fixed_hands",
	Kind.TO_TARGET: &"to_target",
}

var kind: Kind = Kind.ONE_HAND:
	get:
		return _kind

## The number of hands of a ONE_HAND or FIXED_HANDS match. Zero for a match
## played to a target.
var hand_count: int:
	get:
		return _hand_count

var _kind: Kind = Kind.ONE_HAND
var _hand_count: int = 1


static func one_hand() -> MatchLength:
	return MatchLength.new()


static func fixed_hands(count: int) -> MatchLength:
	var length: MatchLength = MatchLength.new()
	length._kind = Kind.FIXED_HANDS
	length._hand_count = count
	return length


## Play until a seat has reached the ruleset's target at the end of a hand.
static func to_target() -> MatchLength:
	var length: MatchLength = MatchLength.new()
	length._kind = Kind.TO_TARGET
	length._hand_count = 0
	return length


func is_valid() -> bool:
	return _kind == Kind.TO_TARGET or _hand_count >= 1


func key() -> StringName:
	return KIND_KEYS[_kind]
