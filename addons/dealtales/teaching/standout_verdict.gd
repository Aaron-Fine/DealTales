# SPDX-License-Identifier: MPL-2.0
class_name StandoutVerdict
extends RefCounted
## What [StandoutJudge] found about one play, with the evidence it rests
## on. Read-only.
##
## A verdict is a claim about one named objective in the current trick and
## about nothing else. [member is_standout] is true only when the chosen
## card's outcome on that objective was certain before it was played, a
## legal alternative's outcome was certain too, and the two differ by the
## threshold or more. Otherwise [member declined] says why not, and the
## fields the judge got as far as filling stay readable, so a test or a
## sampling run can tell a near miss from a play with nothing to compare.
##
## [member alternative] and [member alternatives] are cards the seat still
## holds. With hands concealed they are for the host and the learner's own
## review. Nothing an audience is given names them.

## What was compared.
## [br]- TRICK_POINTS_AVOIDED: the points already on the table. The chosen
## card certainly takes none of them and the alternative certainly takes
## all [member points] of them.
## [br]- PENALTY_POINTS_SHED: the points of the seat's own card that land
## on another seat. The chosen card cannot win the trick, and the
## alternative certainly sheds [member points] fewer.
enum Objective { NONE = 0, TRICK_POINTS_AVOIDED = 1, PENALTY_POINTS_SHED = 2 }

## The shape of the play.
## [br]- DUCK_UNDER: followed suit below the winning card while holding a
## card that would certainly have taken the trick.
## [br]- DISCARD_PENALTY: void in the suit led, discarded a penalty card.
## [br]- UNDER_HIGHER: followed suit with a penalty card below the winning
## card.
enum Case { NONE = 0, DUCK_UNDER = 1, DISCARD_PENALTY = 2, UNDER_HIGHER = 3 }

## Why a play is not a standout.
## [br]- OFF: the threshold is zero.
## [br]- FORCED: fewer than two legal cards, or a card that is not legal.
## [br]- ON_LEAD: nothing about a lead is certain when it is made.
## [br]- RISKS_TRICK: the chosen card can still win the trick.
## [br]- NO_WORSE_CHOICE: every legal card has the same certain outcome, or
## another legal card would have done more.
## [br]- UNCERTAIN: a card would have done worse only if the seats still to
## play let it.
## [br]- BELOW_THRESHOLD: the certain difference is smaller than asked for.
## [br]- MOON_OPEN: one seat could still take every penalty card, so points
## are not plainly bad.
enum Declined {
	NONE = 0,
	OFF = 1,
	FORCED = 2,
	ON_LEAD = 3,
	RISKS_TRICK = 4,
	NO_WORSE_CHOICE = 5,
	UNCERTAIN = 6,
	BELOW_THRESHOLD = 7,
	MOON_OPEN = 8,
}

const OBJECTIVE_KEYS: Dictionary[Objective, StringName] = {
	Objective.NONE: &"none",
	Objective.TRICK_POINTS_AVOIDED: &"trick_points_avoided",
	Objective.PENALTY_POINTS_SHED: &"penalty_points_shed",
}

const CASE_KEYS: Dictionary[Case, StringName] = {
	Case.NONE: &"none",
	Case.DUCK_UNDER: &"duck_under",
	Case.DISCARD_PENALTY: &"discard_penalty",
	Case.UNDER_HIGHER: &"under_higher",
}

const DECLINED_KEYS: Dictionary[Declined, StringName] = {
	Declined.NONE: &"none",
	Declined.OFF: &"off",
	Declined.FORCED: &"forced",
	Declined.ON_LEAD: &"on_lead",
	Declined.RISKS_TRICK: &"risks_trick",
	Declined.NO_WORSE_CHOICE: &"no_worse_choice",
	Declined.UNCERTAIN: &"uncertain",
	Declined.BELOW_THRESHOLD: &"below_threshold",
	Declined.MOON_OPEN: &"moon_open",
}

var is_standout: bool:
	get:
		return declined == Declined.NONE

var seat: Hearts.Seat:
	get:
		return _seat

## The card that was played.
var chosen: PlayingCard:
	get:
		return _chosen

## The least difference that counts, as the setup gave it.
var threshold: int:
	get:
		return _threshold

var declined: Declined = Declined.FORCED
var objective: Objective = Objective.NONE
var case: Case = Case.NONE
## The certain difference on the objective between the chosen card and
## [member alternative], in points under the rules in play.
var points: int = 0
## The legal card the chosen one is compared with: the one with the
## largest certain difference, the first in hand order among equals.
var alternative: PlayingCard
## Every legal card whose certain outcome is worse than the chosen one's.
var alternatives: Array[PlayingCard] = []
## The card that was winning the trick when the seat played, or null.
var winning: PlayingCard
## What the cards already on the table cost.
var table_points: int = 0
## What the chosen card itself costs.
var chosen_points: int = 0
## True when the seat played fourth, so the trick's winner was known.
var last_to_play: bool = false
## How many legal cards the seat had.
var legal_count: int = 0

var _seat: Hearts.Seat
var _chosen: PlayingCard
var _threshold: int


func _init(verdict_seat: Hearts.Seat, card: PlayingCard, least: int) -> void:
	_seat = verdict_seat
	_chosen = card
	_threshold = least


func objective_key() -> StringName:
	return OBJECTIVE_KEYS[objective]


func case_key() -> StringName:
	return CASE_KEYS[case]


func declined_key() -> StringName:
	return DECLINED_KEYS[declined]


## Every field as one line, for comparing runs.
func fingerprint() -> String:
	var compared: PackedStringArray = PackedStringArray()
	for card: PlayingCard in alternatives:
		compared.append(String(card.id))
	return (
		"%d:%s %s/%s/%s points=%d>=%d vs=%s of=[%s] under=%s table=%d own=%d last=%s legal=%d"
		% [
			_seat,
			_chosen.id if _chosen != null else &"none",
			declined_key(),
			objective_key(),
			case_key(),
			points,
			_threshold,
			alternative.id if alternative != null else &"none",
			" ".join(compared),
			winning.id if winning != null else &"none",
			table_points,
			chosen_points,
			last_to_play,
			legal_count,
		]
	)
