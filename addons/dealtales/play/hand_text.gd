# SPDX-License-Identifier: MPL-2.0
class_name HandText
extends RefCounted
## Factual table text for a full hand: the pass, the score and the end of
## the match. Like [HeartsRuleText] it is shared by adapters and tests and
## holds no character dialogue.

const SEAT_NAMES: Dictionary[Hearts.Seat, String] = {
	Hearts.Seat.WILLIAM: "William",
	Hearts.Seat.EMILY: "Emily",
	Hearts.Seat.LEARNER: "You",
	Hearts.Seat.JAMES: "James",
}

const DIRECTION_TEXTS: Dictionary[Hearts.PassDirection, String] = {
	Hearts.PassDirection.LEFT: "to the left",
	Hearts.PassDirection.RIGHT: "to the right",
	Hearts.PassDirection.ACROSS: "across the table",
	Hearts.PassDirection.HOLD: "to nobody",
}

const PASS_REFUSALS: Dictionary[Hearts.RuleReason, String] = {
	Hearts.RuleReason.PASS_WRONG_COUNT: "Choose exactly %d cards to pass.",
	Hearts.RuleReason.PASS_REPEATS_CARD: "Choose %d different cards to pass.",
	Hearts.RuleReason.NOT_IN_HAND: "Choose %d cards from your own hand.",
	Hearts.RuleReason.PASS_NOT_OPEN: "No pass is due now.",
}

## A seat has reached the target and the lowest seats are level.
const PLAYS_ON: String = "The lowest seats are level, so another hand is played."


static func seat_name(seat: Hearts.Seat) -> String:
	return SEAT_NAMES[seat]


## "Choose 3 cards to pass to the left, to James."
static func pass_prompt(request: PassRequest) -> String:
	return (
		"Choose %d cards to pass %s, to %s."
		% [request.count, DIRECTION_TEXTS[request.direction], _object_name(request.target)]
	)


## Why a pass was refused. Empty for an accepted pass.
static func pass_refusal(result: PassResult) -> String:
	if result.allowed or not PASS_REFUSALS.has(result.reason):
		return ""
	var template: String = PASS_REFUSALS[result.reason]
	return template % result.required_count if template.contains("%d") else template


## "Hand 2. William 0, Emily 4, You 22, James 0." with the moon and the
## totals when they add anything.
static func hand_score(board: ScoreBoard) -> String:
	var text: String = "Hand %d. %s." % [board.hand_number, _by_seat(board.taken)]
	if board.has_shooter:
		text += (
			" %s took every heart and the queen of spades. The hand scores %s."
			% [seat_name(board.shooter), _by_seat(board.points)]
		)
	if board.totals_after != board.points:
		text += " Totals: %s." % _by_seat(board.totals_after)
	return text


## "Emily wins with 38." or "William and James share the lowest score, 40."
static func match_result(board: ScoreBoard) -> String:
	var names: PackedStringArray = PackedStringArray()
	for seat: Hearts.Seat in board.leaders:
		names.append(seat_name(seat))
	var lowest: int = board.totals_after[board.leaders[0]]
	if board.is_tie:
		return "%s share the lowest score, %d." % [" and ".join(names), lowest]
	var verb: String = "win" if board.leaders[0] == Hearts.Seat.LEARNER else "wins"
	return "%s %s with %d. Lowest score wins." % [names[0], verb, lowest]


static func _by_seat(values: Array[int]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for seat: Hearts.Seat in Hearts.seats():
		parts.append("%s %d" % [seat_name(seat), values[seat]])
	return ", ".join(parts)


static func _object_name(seat: Hearts.Seat) -> String:
	return "yourself" if seat == Hearts.Seat.LEARNER else seat_name(seat)


## The prompt follows the reasons the evaluation gave, never a count.
static func prompt_key(options: Array[RuleResult]) -> StringName:
	for option: RuleResult in options:
		match option.reason:
			Hearts.RuleReason.LEADS_TWO_OF_CLUBS:
				return LessonLine.PROMPT_OPENING_LEAD
			Hearts.RuleReason.OPEN_LEAD, Hearts.RuleReason.ONLY_HEARTS_TO_LEAD:
				return LessonLine.PROMPT_LEAD
			Hearts.RuleReason.ONLY_HEARTS_OR_QUEEN_TO_LEAD, Hearts.RuleReason.QUEEN_MAY_LEAD:
				return LessonLine.PROMPT_LEAD
			Hearts.RuleReason.OPEN_LEAD_NOT_HEARTS:
				return LessonLine.PROMPT_LEAD
			Hearts.RuleReason.VOID_IN_LED_SUIT, Hearts.RuleReason.ONLY_PENALTY_CARDS:
				return LessonLine.PROMPT_VOID
	return LessonLine.PROMPT_FOLLOW_SUIT
