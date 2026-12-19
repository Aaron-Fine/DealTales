# SPDX-License-Identifier: MPL-2.0
class_name Hearts
extends RefCounted
## Named enums and stable external keys for the Hearts lesson.
##
## Enum members have explicit values because results and cues leave the
## add-on. String keys exist only for resource, translation and adapter
## boundaries. Domain code passes the enums.

enum Seat { WILLIAM = 0, EMILY = 1, LEARNER = 2, JAMES = 3 }

## Who voices a line. TABLE is the neutral rules voice.
enum Speaker { TABLE = 0, WILLIAM = 1, EMILY = 2, LEARNER = 3, JAMES = 4 }

enum RuleId { FOLLOW_SUIT = 1, TRICK_WINNER = 2, PENALTIES = 3, TURN_ORDER = 4 }

enum RuleReason {
	OPEN_LEAD = 1,
	FOLLOWS_SUIT = 2,
	MUST_FOLLOW = 3,
	VOID_IN_LED_SUIT = 4,
	HIGHEST_LED = 5,
	PENALTY_TOTAL = 6,
	NOT_YOUR_TURN = 7,
	NOT_IN_HAND = 8,
}

enum StrategyReason {
	FORCED_PLAY = 1,
	CREATE_VOID = 2,
	PRESERVE_LOW = 3,
	DISCARD_QUEEN = 4,
	LOWEST_LEGAL = 5,
}

enum SetupError {
	MISSING_FIXTURE = 1,
	MISSING_FIXTURE_ID = 2,
	MISSING_RULESET = 3,
	UNKNOWN_RULESET_ID = 4,
	UNKNOWN_REVISION = 5,
	NEGATIVE_POINTS = 6,
	WRONG_SEAT_COUNT = 7,
	EMPTY_HAND = 8,
	UNEVEN_HANDS = 9,
	UNKNOWN_CARD_ID = 10,
	DUPLICATE_CARD = 11,
	INVALID_LEADER = 12,
	UNSUPPORTED_POSITION = 13,
}

const SEAT_COUNT: int = 4

const SEAT_KEYS: Dictionary[Seat, StringName] = {
	Seat.WILLIAM: &"william",
	Seat.EMILY: &"emily",
	Seat.LEARNER: &"learner",
	Seat.JAMES: &"james",
}

const SPEAKER_KEYS: Dictionary[Speaker, StringName] = {
	Speaker.TABLE: &"table",
	Speaker.WILLIAM: &"william",
	Speaker.EMILY: &"emily",
	Speaker.LEARNER: &"learner",
	Speaker.JAMES: &"james",
}

## The stable keys of docs/rules.md, "Traceability".
const RULE_KEYS: Dictionary[RuleId, StringName] = {
	RuleId.FOLLOW_SUIT: &"hearts.follow_suit",
	RuleId.TRICK_WINNER: &"hearts.trick_winner",
	RuleId.PENALTIES: &"hearts.penalties",
	RuleId.TURN_ORDER: &"hearts.turn_order",
}

const RULE_REASON_KEYS: Dictionary[RuleReason, StringName] = {
	RuleReason.OPEN_LEAD: &"open_lead",
	RuleReason.FOLLOWS_SUIT: &"follows_suit",
	RuleReason.MUST_FOLLOW: &"must_follow",
	RuleReason.VOID_IN_LED_SUIT: &"void_in_led_suit",
	RuleReason.HIGHEST_LED: &"highest_led",
	RuleReason.PENALTY_TOTAL: &"penalty_total",
	RuleReason.NOT_YOUR_TURN: &"not_your_turn",
	RuleReason.NOT_IN_HAND: &"not_in_hand",
}

const STRATEGY_REASON_KEYS: Dictionary[StrategyReason, StringName] = {
	StrategyReason.FORCED_PLAY: &"forced_play",
	StrategyReason.CREATE_VOID: &"create_void",
	StrategyReason.PRESERVE_LOW: &"preserve_low",
	StrategyReason.DISCARD_QUEEN: &"discard_queen",
	StrategyReason.LOWEST_LEGAL: &"lowest_legal",
}


static func seats() -> Array[Seat]:
	return [Seat.WILLIAM, Seat.EMILY, Seat.LEARNER, Seat.JAMES]


static func is_seat(value: int) -> bool:
	return value >= 0 and value < SEAT_COUNT


static func next_seat(seat: Seat) -> Seat:
	return ((seat + 1) % SEAT_COUNT) as Seat


static func is_learner(seat: Seat) -> bool:
	return seat == Seat.LEARNER


static func speaker_for(seat: Seat) -> Speaker:
	return (seat + 1) as Speaker


static func seat_key(seat: Seat) -> StringName:
	return SEAT_KEYS[seat]


static func speaker_key(speaker: Speaker) -> StringName:
	return SPEAKER_KEYS[speaker]


static func rule_key(rule: RuleId) -> StringName:
	return RULE_KEYS[rule]


static func rule_reason_key(reason: RuleReason) -> StringName:
	return RULE_REASON_KEYS[reason]


static func strategy_reason_key(reason: StrategyReason) -> StringName:
	return STRATEGY_REASON_KEYS[reason]
