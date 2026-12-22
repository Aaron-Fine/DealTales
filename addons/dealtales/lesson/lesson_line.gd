# SPDX-License-Identifier: MPL-2.0
class_name LessonLine
extends RefCounted
## One line for a [LinePresenter]: a speaker, a key and typed arguments.
##
## The add-on holds no character dialogue. A presenter maps [member key]
## and [member speaker] to authored text. Every argument has already passed
## the visibility check, so a presenter may show all of them.
##
## Arguments by key:
## [br]- [constant INTRO_OBJECTIVE]: [member heart_points] and
## [member queen_points] from the rules in play, [member cards] are the
## penalty cards the audience may see.
## [br]- reason lines: [member decision], [member card] (the card to be
## played), [member rule_result], [member cards] (the decision's evidence).
## [br]- [constant REMARK_VOID_HOLDS_QUEEN]: [member seat] is the seat that
## is void in the led suit and holds the queen, [member card] is the queen.
## [br]- prompts: [member cards] are the legal cards. [member led_suit] is
## set when a card has been led, so also on [constant PROMPT_VOID].
## [br]- [constant REFUSAL_MUST_FOLLOW]: [member card] is the refused card,
## [member rule_result] says why, [member cards] are the cards to play.
## [br]- praise lines: [member variant], [member standout] and
## [member cues]. [member card] is the card the learner played.
## [br]- results: [member trick_result], [member seat] is the winner. For
## [constant RESULT_QUEEN_TAKEN] the winner is the queen's recipient and
## [member card] is the queen.

## A remark is a transient aside alongside the ordinary result.
enum Kind { STANDARD, REMARK }

## The table states the objective of the game before the first turn.
## Shown once per session, for a fixture that lists
## [constant CONCEPT_OBJECTIVE].
const INTRO_OBJECTIVE: StringName = &"intro_objective"
## The concept ID a fixture lists when its lesson must state the objective.
const CONCEPT_OBJECTIVE: StringName = &"hearts.objective"
## An NPC explains a choice. The key is "reason_" plus the strategy reason.
const REASON_CREATE_VOID: StringName = &"reason_create_void"
const REASON_PRESERVE_LOW: StringName = &"reason_preserve_low"
const REASON_DISCARD_QUEEN: StringName = &"reason_discard_queen"
const REASON_FORCED_PLAY: StringName = &"reason_forced_play"
const REASON_LOWEST_LEGAL: StringName = &"reason_lowest_legal"
## A face-up remark by the leader after the plan line. Used only when the
## whole table confirms both claims in it.
const REMARK_VOID_HOLDS_QUEEN: StringName = &"remark_void_holds_queen"
## The table tells the learner what they may play. Does not wait.
const PROMPT_LEAD: StringName = &"prompt_lead"
const PROMPT_FOLLOW_SUIT: StringName = &"prompt_follow_suit"
const PROMPT_VOID: StringName = &"prompt_void"
## The table refuses an off-suit card. Does not wait.
const REFUSAL_MUST_FOLLOW: StringName = &"refusal_must_follow"
## The trick is settled.
const RESULT_QUEEN_TAKEN: StringName = &"result_queen_taken"
const RESULT_TRICK_TAKEN: StringName = &"result_trick_taken"

## A full hand, from [HandSession]. The table asks for a pass, refuses one,
## reports a scored hand and reports the end of the match. See each field.
const PROMPT_PASS: StringName = &"prompt_pass"
const PROMPT_OPENING_LEAD: StringName = &"prompt_opening_lead"
const REFUSAL_PASS: StringName = &"refusal_pass"
const REFUSAL_OPENING_LEAD: StringName = &"refusal_opening_lead"
const REFUSAL_FIRST_TRICK: StringName = &"refusal_first_trick"
const REFUSAL_HEARTS_NOT_BROKEN: StringName = &"refusal_hearts_not_broken"
const RESULT_HAND_SCORED: StringName = &"result_hand_scored"
const RESULT_MATCH_OVER: StringName = &"result_match_over"

## The table explains a rule the first time it matters, in a full hand
## with commentary on. Each waits for the learner. [member concept] names
## what it teaches and [member rule_text] holds the factual wording.
const EXPLAIN_PASSING: StringName = &"explain_passing"
## Said at the start of a hand that has no pass in a match that has them.
const NOTE_NO_PASS: StringName = &"note_no_pass"
const EXPLAIN_OPENING_LEAD: StringName = &"explain_opening_lead"
const EXPLAIN_VOID_DISCARD: StringName = &"explain_void_discard"
const EXPLAIN_HEARTS_BROKEN: StringName = &"explain_hearts_broken"
## A bot explains its pass: "reason_pass_danger" or "reason_pass_short_suit",
## with [member pass_decision]. [member cards] are the cards it passed.
const REASON_PASS_DANGER: StringName = &"reason_pass_danger"
const REASON_PASS_SHORT_SUIT: StringName = &"reason_pass_short_suit"
## One line for the cues a scored hand raised, keyed by the weightiest:
## [member cues] holds them all and [member score_board] the score.
const CUE_MOON_SHOT: StringName = &"cue_moon_shot"
const CUE_LEAD_CHANGE: StringName = &"cue_lead_change"
const CUE_TIE: StringName = &"cue_tie"
const CUE_MAJOR_REVERSAL: StringName = &"cue_major_reversal"
const CUE_COMEBACK_WIN: StringName = &"cue_comeback_win"

## A bot praises a play the judge found particularly good. The key is
## "praise_standout_" and the variation, from 1: see [method praise_key].
## [member variant] holds the number and [member standout] the judgment.
## The words are generic and name no card. [member rule_text] says what
## the play did, with no adjective.
const PRAISE_STANDOUT: StringName = &"praise_standout"

const REFUSAL_KEYS: Dictionary[Hearts.RuleReason, StringName] = {
	Hearts.RuleReason.MUST_FOLLOW: REFUSAL_MUST_FOLLOW,
	Hearts.RuleReason.MUST_LEAD_TWO_OF_CLUBS: REFUSAL_OPENING_LEAD,
	Hearts.RuleReason.NO_PENALTY_ON_FIRST_TRICK: REFUSAL_FIRST_TRICK,
	Hearts.RuleReason.HEARTS_NOT_BROKEN: REFUSAL_HEARTS_NOT_BROKEN,
	Hearts.RuleReason.HEARTS_OR_QUEEN_NOT_PLAYED: REFUSAL_HEARTS_NOT_BROKEN,
}

var kind: Kind = Kind.STANDARD
var key: StringName:
	get:
		return _key

var speaker: Hearts.Speaker:
	get:
		return _speaker

## True when the session waits for [signal LinePresenter.advanced].
var awaits_advance: bool:
	get:
		return _awaits_advance

## The cards the session raises while this line is up.
var cards: Array[PlayingCard]:
	get:
		return _cards.duplicate()

## The one card the line is about, or null.
var card: PlayingCard

## The seat the line is about. Valid when [member has_seat] is true.
var seat: Hearts.Seat = Hearts.Seat.WILLIAM
var has_seat: bool = false
## The suit that was led. Valid when [member has_led_suit] is true. Set on
## prompts and refusals once a card has been led.
var led_suit: PlayingCard.Suit = PlayingCard.Suit.CLUBS
var has_led_suit: bool = false
## What a heart and the queen of spades cost under the rules in play.
## Valid when [member has_points] is true.
var heart_points: int = 0
var queen_points: int = 0
var has_points: bool = false
var decision: PlayDecision
## Set on a bot's pass reason line.
var pass_decision: PassDecision
## The [TeachingConcept] this line introduces, or empty.
var concept: StringName = &""
var rule_result: RuleResult
var trick_result: TrickResult
## Set on [constant PROMPT_PASS]: who passes how many cards to whom.
var pass_request: PassRequest
## Set on [constant REFUSAL_PASS]: why the pass was refused.
var pass_result: PassResult
## Set on [constant RESULT_HAND_SCORED] and [constant RESULT_MATCH_OVER].
var score_board: ScoreBoard
## Set on a cue line: every cue of the beat, the weightiest first.
var cues: Array[NarrativeCue] = []
## Set on a praise line: which variation of the speaker's praise this is,
## counted from 1. Zero on every other line.
var variant: int = 0
## Set on a praise line: the judgment, with its evidence. With every hand
## face up it names the cards the play was compared with, which the
## learner still holds. With hands concealed it names none of them, and
## neither do the judgments in [member cues].
var standout: StandoutVerdict
## Factual text from [HeartsRuleText] that fits this line. A presenter may
## show it beside the authored text, or alone when no line is authored.
var rule_text: String = ""

var _key: StringName
var _speaker: Hearts.Speaker
var _awaits_advance: bool
var _cards: Array[PlayingCard] = []


func _init(
	line_key: StringName,
	line_speaker: Hearts.Speaker,
	line_awaits_advance: bool,
	line_cards: Array[PlayingCard]
) -> void:
	_key = line_key
	_speaker = line_speaker
	_awaits_advance = line_awaits_advance
	_cards = line_cards.duplicate()


func with_led_suit(suit: PlayingCard.Suit) -> LessonLine:
	led_suit = suit
	has_led_suit = true
	return self


func with_points(heart: int, queen: int) -> LessonLine:
	heart_points = heart
	queen_points = queen
	has_points = true
	return self


func about_seat(line_seat: Hearts.Seat) -> LessonLine:
	seat = line_seat
	has_seat = true
	return self


## The key of the line for a beat whose weightiest cue has this kind.
static func cue_key(cue_kind: StringName) -> StringName:
	return StringName("cue_%s" % cue_kind)


## The key of one variation of the generic praise line, from 1:
## "praise_standout_2". A presenter that looks a line up by key and
## speaker finds "praise_standout_2_emily" with no further rule.
static func praise_key(variation: int) -> StringName:
	return StringName("%s_%d" % [PRAISE_STANDOUT, variation])


func is_praise() -> bool:
	return variant > 0 and _key == praise_key(variant)


static func reason_key(reason: Hearts.StrategyReason) -> StringName:
	return StringName("reason_%s" % Hearts.strategy_reason_key(reason))


## The refusal line for a rejected card, or empty when the reason has none,
## as for a card the seat does not hold.
static func refusal_key(reason: Hearts.RuleReason) -> StringName:
	return REFUSAL_KEYS[reason] if REFUSAL_KEYS.has(reason) else &""
