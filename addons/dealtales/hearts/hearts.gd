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

enum RuleId {
	FOLLOW_SUIT = 1,
	TRICK_WINNER = 2,
	PENALTIES = 3,
	TURN_ORDER = 4,
	OPENING_LEAD = 5,
	FIRST_TRICK = 6,
	BREAKING_HEARTS = 7,
	PASSING = 8,
	SHOOTING_THE_MOON = 9,
	MATCH_END = 10,
	DEAL = 11,
	TIES = 12,
}

enum RuleReason {
	OPEN_LEAD = 1,
	FOLLOWS_SUIT = 2,
	MUST_FOLLOW = 3,
	VOID_IN_LED_SUIT = 4,
	HIGHEST_LED = 5,
	PENALTY_TOTAL = 6,
	NOT_YOUR_TURN = 7,
	NOT_IN_HAND = 8,
	MUST_LEAD_TWO_OF_CLUBS = 9,
	LEADS_TWO_OF_CLUBS = 10,
	NO_PENALTY_ON_FIRST_TRICK = 11,
	ONLY_PENALTY_CARDS = 12,
	HEARTS_NOT_BROKEN = 13,
	ONLY_HEARTS_TO_LEAD = 14,
	PASS_ACCEPTED = 15,
	PASS_WRONG_COUNT = 16,
	PASS_REPEATS_CARD = 17,
	PASS_NOT_OPEN = 18,
	OPEN_LEAD_NOT_HEARTS = 19,
	HEARTS_OR_QUEEN_NOT_PLAYED = 20,
}

enum StrategyReason {
	FORCED_PLAY = 1,
	CREATE_VOID = 2,
	PRESERVE_LOW = 3,
	DISCARD_QUEEN = 4,
	LOWEST_LEGAL = 5,
	DISCARD_HEART = 6,
	DISCARD_HIGH = 7,
	DUCK_UNDER = 8,
	TAKE_SAFE_TRICK = 9,
	KEEP_QUEEN = 10,
	PASS_DANGER = 11,
	PASS_SHORT_SUIT = 12,
	UNLOAD_QUEEN = 13,
	SHORTEN_SUIT = 14,
	FLUSH_QUEEN = 15,
	SHED_HIGH_SPADE = 16,
	AVOID_SHOWN_VOID = 17,
	SAFE_LOW_LEAD = 18,
	OPENING_CLUB = 19,
	COSTLY_WIN = 20,
	AVOID_HIGH_SPADE = 21,
	BLOCK_MOON = 22,
	PAY_TO_STOP = 24,
	KEEP_STOPPER = 25,
	TRY_MOON = 26,
	KEEP_CONTROL = 27,
	ABANDON_MOON = 28,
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
	POLICY_UNSET = 14,
	POLICY_UNKNOWN = 15,
	POLICY_NOT_ALLOWED = 16,
	## 17 was INVALID_PASS_COUNT. The pass size now follows from the cycle.
	INCOMPLETE_RULESET = 18,
	INVALID_LENGTH = 19,
	ENDLESS_MATCH = 20,
	MISSING_SETUP = 21,
	INVALID_DEAL = 22,
	SCENARIO_NEEDS_ONE_HAND = 23,
	INVALID_VISIBILITY = 24,
	INVALID_HAND_NUMBER = 25,
	SETTING_OUT_OF_RANGE = 26,
	RULESET_MISMATCH = 27,
	MISSING_MATCH_ID = 28,
	INVALID_PROFILE = 29,
	INVALID_COMMENTARY = 30,
	INVALID_THRESHOLD = 31,
	SNAPSHOT_UNKNOWN_SCHEMA = 32,
	SNAPSHOT_INVALID = 33,
	SNAPSHOT_MATCH_OVER = 34,
	SNAPSHOT_NOT_RESUMABLE = 35,
	INVALID_PRAISE = 36,
}

## Where a seat's pass goes. LEFT is the next seat clockwise.
enum PassDirection { LEFT = 1, RIGHT = 2, ACROSS = 3, HOLD = 4 }

## What the audience may see. Chosen at setup, never changed during play.
enum Visibility { OPEN = 1, CONCEALED = 2 }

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
	RuleId.OPENING_LEAD: &"hearts.opening_lead",
	RuleId.FIRST_TRICK: &"hearts.first_trick",
	RuleId.BREAKING_HEARTS: &"hearts.breaking_hearts",
	RuleId.PASSING: &"hearts.passing",
	RuleId.SHOOTING_THE_MOON: &"hearts.shooting_the_moon",
	RuleId.MATCH_END: &"hearts.match_end",
	RuleId.DEAL: &"hearts.deal",
	RuleId.TIES: &"hearts.ties",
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
	RuleReason.MUST_LEAD_TWO_OF_CLUBS: &"must_lead_two_of_clubs",
	RuleReason.LEADS_TWO_OF_CLUBS: &"leads_two_of_clubs",
	RuleReason.NO_PENALTY_ON_FIRST_TRICK: &"no_penalty_on_first_trick",
	RuleReason.ONLY_PENALTY_CARDS: &"only_penalty_cards",
	RuleReason.HEARTS_NOT_BROKEN: &"hearts_not_broken",
	RuleReason.ONLY_HEARTS_TO_LEAD: &"only_hearts_to_lead",
	RuleReason.PASS_ACCEPTED: &"pass_accepted",
	RuleReason.PASS_WRONG_COUNT: &"pass_wrong_count",
	RuleReason.PASS_REPEATS_CARD: &"pass_repeats_card",
	RuleReason.PASS_NOT_OPEN: &"pass_not_open",
	RuleReason.OPEN_LEAD_NOT_HEARTS: &"open_lead_not_hearts",
	RuleReason.HEARTS_OR_QUEEN_NOT_PLAYED: &"hearts_or_queen_not_played",
}

## The rule each reason belongs to.
const REASON_RULES: Dictionary[RuleReason, RuleId] = {
	RuleReason.OPEN_LEAD: RuleId.FOLLOW_SUIT,
	RuleReason.FOLLOWS_SUIT: RuleId.FOLLOW_SUIT,
	RuleReason.MUST_FOLLOW: RuleId.FOLLOW_SUIT,
	RuleReason.VOID_IN_LED_SUIT: RuleId.FOLLOW_SUIT,
	RuleReason.HIGHEST_LED: RuleId.TRICK_WINNER,
	RuleReason.PENALTY_TOTAL: RuleId.PENALTIES,
	RuleReason.NOT_YOUR_TURN: RuleId.TURN_ORDER,
	RuleReason.NOT_IN_HAND: RuleId.TURN_ORDER,
	RuleReason.MUST_LEAD_TWO_OF_CLUBS: RuleId.OPENING_LEAD,
	RuleReason.LEADS_TWO_OF_CLUBS: RuleId.OPENING_LEAD,
	RuleReason.NO_PENALTY_ON_FIRST_TRICK: RuleId.FIRST_TRICK,
	RuleReason.ONLY_PENALTY_CARDS: RuleId.FIRST_TRICK,
	RuleReason.HEARTS_NOT_BROKEN: RuleId.BREAKING_HEARTS,
	RuleReason.ONLY_HEARTS_TO_LEAD: RuleId.BREAKING_HEARTS,
	RuleReason.PASS_ACCEPTED: RuleId.PASSING,
	RuleReason.PASS_WRONG_COUNT: RuleId.PASSING,
	RuleReason.PASS_REPEATS_CARD: RuleId.PASSING,
	RuleReason.PASS_NOT_OPEN: RuleId.PASSING,
	RuleReason.OPEN_LEAD_NOT_HEARTS: RuleId.BREAKING_HEARTS,
	RuleReason.HEARTS_OR_QUEEN_NOT_PLAYED: RuleId.BREAKING_HEARTS,
}

const PASS_DIRECTION_KEYS: Dictionary[PassDirection, StringName] = {
	PassDirection.LEFT: &"left",
	PassDirection.RIGHT: &"right",
	PassDirection.ACROSS: &"across",
	PassDirection.HOLD: &"hold",
}

const VISIBILITY_KEYS: Dictionary[Visibility, StringName] = {
	Visibility.OPEN: &"open",
	Visibility.CONCEALED: &"concealed",
}

const STRATEGY_REASON_KEYS: Dictionary[StrategyReason, StringName] = {
	StrategyReason.FORCED_PLAY: &"forced_play",
	StrategyReason.CREATE_VOID: &"create_void",
	StrategyReason.PRESERVE_LOW: &"preserve_low",
	StrategyReason.DISCARD_QUEEN: &"discard_queen",
	StrategyReason.LOWEST_LEGAL: &"lowest_legal",
	StrategyReason.DISCARD_HEART: &"discard_heart",
	StrategyReason.DISCARD_HIGH: &"discard_high",
	StrategyReason.DUCK_UNDER: &"duck_under",
	StrategyReason.TAKE_SAFE_TRICK: &"take_safe_trick",
	StrategyReason.KEEP_QUEEN: &"keep_queen",
	StrategyReason.PASS_DANGER: &"pass_danger",
	StrategyReason.PASS_SHORT_SUIT: &"pass_short_suit",
	StrategyReason.UNLOAD_QUEEN: &"unload_queen",
	StrategyReason.SHORTEN_SUIT: &"shorten_suit",
	StrategyReason.FLUSH_QUEEN: &"flush_queen",
	StrategyReason.SHED_HIGH_SPADE: &"shed_high_spade",
	StrategyReason.AVOID_SHOWN_VOID: &"avoid_shown_void",
	StrategyReason.SAFE_LOW_LEAD: &"safe_low_lead",
	StrategyReason.OPENING_CLUB: &"opening_club",
	StrategyReason.COSTLY_WIN: &"costly_win",
	StrategyReason.AVOID_HIGH_SPADE: &"avoid_high_spade",
	StrategyReason.BLOCK_MOON: &"block_moon",
	StrategyReason.PAY_TO_STOP: &"pay_to_stop",
	StrategyReason.KEEP_STOPPER: &"keep_stopper",
	StrategyReason.TRY_MOON: &"try_moon",
	StrategyReason.KEEP_CONTROL: &"keep_control",
	StrategyReason.ABANDON_MOON: &"abandon_moon",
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


static func rule_for_reason(reason: RuleReason) -> RuleId:
	return REASON_RULES[reason]


static func pass_direction_key(direction: PassDirection) -> StringName:
	return PASS_DIRECTION_KEYS[direction]


static func visibility_key(visibility: Visibility) -> StringName:
	return VISIBILITY_KEYS[visibility]


## The seat a pass from [param seat] reaches. The same seat for HOLD.
static func pass_target(seat: Seat, direction: PassDirection) -> Seat:
	match direction:
		PassDirection.LEFT:
			return ((seat + 1) % SEAT_COUNT) as Seat
		PassDirection.RIGHT:
			return ((seat + 3) % SEAT_COUNT) as Seat
		PassDirection.ACROSS:
			return ((seat + 2) % SEAT_COUNT) as Seat
	return seat
