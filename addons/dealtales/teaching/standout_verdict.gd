# SPDX-License-Identifier: MPL-2.0
class_name StandoutVerdict
extends RefCounted
## What [StandoutJudge] found about one play, with the evidence it rests
## on. Read-only: the judge fills a verdict and closes it before it hands
## it out, and a closed verdict ignores every write. Its lists are handed
## out as copies. So a host that is given one, in a cue or in a line, cannot
## change what the match records or what is said next.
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
## review. Nothing an audience is given names them: a line carries the
## copy made by [method without_held_cards].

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

var declined: Declined = Declined.FORCED:
	set(value):
		if not _closed:
			declined = value

var objective: Objective = Objective.NONE:
	set(value):
		if not _closed:
			objective = value

var case: Case = Case.NONE:
	set(value):
		if not _closed:
			case = value

## The certain difference on the objective between the chosen card and
## [member alternative], in points under the rules in play.
var points: int = 0:
	set(value):
		if not _closed:
			points = value

## The legal card the chosen one is compared with: the one with the
## largest certain difference, the first in hand order among equals. Null
## in a copy made by [method without_held_cards].
var alternative: PlayingCard:
	set(value):
		if not _closed:
			alternative = value

## Every legal card the chosen one is compared with: its certain outcome
## is worse, and no moon is left with either. Empty in a copy made by
## [method without_held_cards].
var alternatives: Array[PlayingCard]:
	get:
		return _alternatives.duplicate()
	set(value):
		if not _closed:
			_alternatives = value.duplicate()
			_compared_count = _alternatives.size()

## How many cards the chosen one is compared with. Kept in a copy that
## names none of them.
var compared_count: int:
	get:
		return _compared_count

## The card that was winning the trick when the seat played, or null.
var winning: PlayingCard:
	set(value):
		if not _closed:
			winning = value

## What the cards already on the table cost.
var table_points: int = 0:
	set(value):
		if not _closed:
			table_points = value

## What the chosen card itself costs.
var chosen_points: int = 0:
	set(value):
		if not _closed:
			chosen_points = value

## True when the seat played fourth, so the trick's winner was known.
var last_to_play: bool = false:
	set(value):
		if not _closed:
			last_to_play = value

## How many legal cards the seat had.
var legal_count: int = 0:
	set(value):
		if not _closed:
			legal_count = value

var _seat: Hearts.Seat
var _chosen: PlayingCard
var _threshold: int
var _alternatives: Array[PlayingCard] = []
var _compared_count: int = 0
var _closed: bool = false


func _init(verdict_seat: Hearts.Seat, card: PlayingCard, least: int) -> void:
	_seat = verdict_seat
	_chosen = card
	_threshold = least


## Ends the filling in. Every later write is ignored.
func close() -> StandoutVerdict:
	_closed = true
	return self


## A closed copy that names no card the seat still holds: the same
## judgment with [member alternative] null and [member alternatives]
## empty. [member compared_count] is kept. This is what an audience that
## may not see the seat's hand is given.
func without_held_cards() -> StandoutVerdict:
	var copy: StandoutVerdict = StandoutVerdict.new(_seat, _chosen, _threshold)
	copy.declined = declined
	copy.objective = objective
	copy.case = case
	copy.points = points
	copy.winning = winning
	copy.table_points = table_points
	copy.chosen_points = chosen_points
	copy.last_to_play = last_to_play
	copy.legal_count = legal_count
	copy._compared_count = _compared_count
	return copy.close()


func objective_key() -> StringName:
	return OBJECTIVE_KEYS[objective]


func case_key() -> StringName:
	return CASE_KEYS[case]


func declined_key() -> StringName:
	return DECLINED_KEYS[declined]


## Every field as one line, for comparing runs.
func fingerprint() -> String:
	var compared: PackedStringArray = PackedStringArray()
	for card: PlayingCard in _alternatives:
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
