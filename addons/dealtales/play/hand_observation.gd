# SPDX-License-Identifier: MPL-2.0
class_name HandObservation
extends RefCounted
## A typed, read-only picture of a running hand for tests and tools.
##
## It is filtered exactly as the table is. In a concealed match it holds
## the learner's cards, the public trick and counts for the other seats,
## and nothing else about them. Nothing in it is derived from a hidden
## card. [method HandSession.state_digest] is the private way to tell
## whether anything changed.

enum Phase {
	IDLE = 0,
	## Between steps. The session is calling its ports.
	BUSY = 1,
	PASS_INPUT = 2,
	PASS_ANIMATING = 3,
	LEARNER_INPUT = 4,
	ANIMATING = 5,
	COLLECTING = 6,
	HAND_RESULT_LINE = 7,
	FINISHED = 8,
	CLOSED = 9,
	## A line that teaches is up and waits for the learner to advance.
	TEACHING_LINE = 10,
}

const PHASE_KEYS: Dictionary[Phase, StringName] = {
	Phase.IDLE: &"idle",
	Phase.BUSY: &"busy",
	Phase.PASS_INPUT: &"pass_input",
	Phase.PASS_ANIMATING: &"pass_animating",
	Phase.LEARNER_INPUT: &"learner_input",
	Phase.ANIMATING: &"animating",
	Phase.COLLECTING: &"collecting",
	Phase.HAND_RESULT_LINE: &"hand_result_line",
	Phase.FINISHED: &"finished",
	Phase.CLOSED: &"closed",
	Phase.TEACHING_LINE: &"teaching_line",
}

var phase: Phase = Phase.IDLE
var step_id: int = 0
var hand_id: StringName = &""
var hand_number: int = 0
var visibility: Hearts.Visibility = Hearts.Visibility.CONCEALED
## The table as the audience may see it. Null before start.
var table: TableSnapshot
## The seat to act. Valid when [member has_active_seat].
var active_seat: Hearts.Seat = Hearts.Seat.WILLIAM
var has_active_seat: bool = false
## The cards on the table, in play order, until the trick is collected.
var trick: Array[TrickPlay] = []
## One result per learner card while the learner chooses a play.
var options: Array[RuleResult] = []
var legal_cards: Array[PlayingCard] = []
## The line on screen. Valid when [member has_line].
var speaker: Hearts.Speaker = Hearts.Speaker.TABLE
var line_key: StringName = &""
var has_line: bool = false
var highlights: Array[PlayingCard] = []
var input_enabled: bool = false
var tricks_settled: int = 0
## Points taken in this hand and match totals before it.
var points_taken: Array[int] = []
var totals: Array[int] = []
var cue_ids: Array[StringName] = []
## How much the table says now.
var commentary: Commentary.Level = Commentary.Level.OFF
## The concepts the learner has been through, in order.
var introduced_concepts: Array[StringName] = []
## Refused learner picks in this hand.
var refusal_count: int = 0


func phase_key() -> StringName:
	return PHASE_KEYS[phase]
