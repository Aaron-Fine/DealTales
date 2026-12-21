# SPDX-License-Identifier: MPL-2.0
class_name TeachingConcept
extends RefCounted
## The stable IDs of what a session can teach. A concept is explained once
## per session and remembered in [TeachingMemory]. The hand-boundary
## snapshot carries the list, so a resumed match does not explain it again.
##
## [code]hearts.*[/code] concepts are rules. [code]tactic.*[/code] concepts
## are preferences a bot may state. Every [ReasonEntry] names one.

const OBJECTIVE: StringName = &"hearts.objective"
const PASSING: StringName = &"hearts.passing"
const OPENING_LEAD: StringName = &"hearts.opening_lead"
const FOLLOW_SUIT: StringName = &"hearts.follow_suit"
const VOID_DISCARD: StringName = &"hearts.void_discard"
const FIRST_TRICK: StringName = &"hearts.first_trick"
const BREAKING_HEARTS: StringName = &"hearts.breaking_hearts"
const TRICK_WINNER: StringName = &"hearts.trick_winner"
const PENALTIES: StringName = &"hearts.penalties"
const MOON: StringName = &"hearts.shooting_the_moon"
const TURN_ORDER: StringName = &"hearts.turn_order"
const FORCED_PLAY: StringName = &"tactic.forced_play"
const DUCKING: StringName = &"tactic.ducking"
const VOID_PLAN: StringName = &"tactic.void_plan"
const PRESERVE_LOW: StringName = &"tactic.preserve_low"
const QUEEN_PROTECTION: StringName = &"tactic.queen_protection"
const SAFE_TRICK: StringName = &"tactic.safe_trick"
const PASS_DANGER: StringName = &"tactic.pass_danger"
const CARD_TRACKING: StringName = &"tactic.card_tracking"


static func all() -> Array[StringName]:
	return [
		OBJECTIVE,
		PASSING,
		OPENING_LEAD,
		FOLLOW_SUIT,
		VOID_DISCARD,
		FIRST_TRICK,
		BREAKING_HEARTS,
		TRICK_WINNER,
		PENALTIES,
		MOON,
		TURN_ORDER,
		FORCED_PLAY,
		DUCKING,
		VOID_PLAN,
		PRESERVE_LOW,
		QUEEN_PROTECTION,
		SAFE_TRICK,
		PASS_DANGER,
		CARD_TRACKING,
	]


static func is_known(concept: StringName) -> bool:
	return all().has(concept)
