# SPDX-License-Identifier: MPL-2.0
class_name HeartsPolicies
extends RefCounted
## The named policies of one convention. Read-only.
##
## Every enum starts at UNSET, so a ruleset that leaves a policy out is
## caught by validation and never plays under a default. docs/rules.md, "The
## complete convention", gives the source and the wording of each value.
## [HeartsSettings] lists the same policies for a chooser.

enum OpeningLead { UNSET = 0, TWO_OF_CLUBS = 1 }
enum FirstTrick { UNSET = 0, NO_PENALTY_CARDS = 1, ANY_CARD = 2 }
enum HeartsBreaking {
	UNSET = 0, HEART_PLAYED = 1, HEART_OR_QUEEN_PLAYED = 2, ANY_TIME = 3, QUEEN_SPARED = 4
}
enum Moon { UNSET = 0, ADD_TO_OTHERS = 1, SUBTRACT_FROM_SHOOTER = 2 }
enum PassCycle {
	UNSET = 0, LEFT_RIGHT_ACROSS_HOLD = 1, ALWAYS_LEFT = 2, NONE = 3, LEFT_RIGHT_ACROSS = 4
}
enum Ties { UNSET = 0, SHARED = 1, PLAY_ON = 2 }

## The pass size of every cycle that passes. A cycle of NONE passes zero.
const PASS_COUNT: int = 3
const MAX_POINTS: int = 100
const MIN_TARGET: int = 1
const MAX_TARGET: int = 1000

var opening_lead: OpeningLead = OpeningLead.UNSET:
	get:
		return _opening_lead

var first_trick: FirstTrick = FirstTrick.UNSET:
	get:
		return _first_trick

var hearts_breaking: HeartsBreaking = HeartsBreaking.UNSET:
	get:
		return _hearts_breaking

var moon: Moon = Moon.UNSET:
	get:
		return _moon

var pass_cycle: PassCycle = PassCycle.UNSET:
	get:
		return _pass_cycle

## How many cards each seat passes. It follows from the cycle and is not
## a setting of its own: three with a cycle that passes, nothing otherwise.
var pass_count: int:
	get:
		return PASS_COUNT if passes_cards() else 0

var ties: Ties = Ties.UNSET:
	get:
		return _ties

## The total that ends a match played to a target. Zero when unset.
var target_score: int:
	get:
		return _target_score

var _opening_lead: OpeningLead = OpeningLead.UNSET
var _first_trick: FirstTrick = FirstTrick.UNSET
var _hearts_breaking: HeartsBreaking = HeartsBreaking.UNSET
var _moon: Moon = Moon.UNSET
var _pass_cycle: PassCycle = PassCycle.UNSET
var _ties: Ties = Ties.UNSET
var _target_score: int = 0


## Copies the policy fields of a ruleset. Validate the ruleset first.
static func from_ruleset(ruleset: HeartsRuleset) -> HeartsPolicies:
	var policies: HeartsPolicies = HeartsPolicies.new()
	policies._opening_lead = ruleset.opening_lead
	policies._first_trick = ruleset.first_trick
	policies._hearts_breaking = ruleset.hearts_breaking
	policies._moon = ruleset.moon
	policies._pass_cycle = ruleset.pass_cycle
	policies._ties = ruleset.ties
	policies._target_score = ruleset.target_score
	return policies


## True when no policy names a value, as in the one-trick lesson ruleset.
func is_empty() -> bool:
	for value: int in _values():
		if value != 0:
			return false
	return true


## True when at least one seat passes on some hand.
func passes_cards() -> bool:
	return _pass_cycle != PassCycle.UNSET and _pass_cycle != PassCycle.NONE


## True when these totals end a match played to the target. Under PLAY_ON
## one seat must also be alone on the lowest total.
func ends_match(totals: Array[int]) -> bool:
	var highest: int = totals.max()
	if highest < _target_score:
		return false
	return _ties != Ties.PLAY_ON or totals.count(totals.min()) == 1


func fingerprint() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for value: int in _values():
		parts.append(str(value))
	return "policies=%s" % "/".join(parts)


func _values() -> Array[int]:
	var values: Array[int] = [
		_opening_lead,
		_first_trick,
		_hearts_breaking,
		_moon,
		_pass_cycle,
		_ties,
		_target_score,
	]
	return values
