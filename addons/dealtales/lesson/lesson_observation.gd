# SPDX-License-Identifier: MPL-2.0
class_name LessonObservation
extends RefCounted
## A typed, read-only picture of a running lesson for tests and tools.
##
## Each call to [method LessonSession.observe] builds a new one. Changing it
## changes nothing in the session. In v0.1 every hand is face up, so the
## observation shows what the audience sees. A concealed mode must filter
## hands and options here exactly as it filters the table.

enum Phase {
	IDLE = 0,
	NPC_LINE = 1,
	LEARNER_INPUT = 2,
	ANIMATING = 3,
	RESULT_LINE = 4,
	FINISHED = 5,
	CLOSED = 6,
	## Between steps. The session is calling its ports and accepts no callback.
	## Seen only by code that runs inside a port call.
	BUSY = 7,
	## A table line that belongs to no seat's turn is waiting for advance.
	## In v0.1 that is the objective, before the first turn.
	INTRO_LINE = 8,
}

const PHASE_KEYS: Dictionary[Phase, StringName] = {
	Phase.IDLE: &"idle",
	Phase.NPC_LINE: &"npc_line",
	Phase.LEARNER_INPUT: &"learner_input",
	Phase.ANIMATING: &"animating",
	Phase.RESULT_LINE: &"result_line",
	Phase.FINISHED: &"finished",
	Phase.CLOSED: &"closed",
	Phase.BUSY: &"busy",
	Phase.INTRO_LINE: &"intro_line",
}

var fixture_id: StringName = &""
var ruleset_id: StringName = &""
var rules_revision: int = 0
var heart_points: int = 0
var queen_of_spades_points: int = 0
var step_id: int = 0
var phase: Phase = Phase.IDLE
## The seat deciding or playing. Valid when [member has_active_seat].
var active_seat: Hearts.Seat = Hearts.Seat.WILLIAM
var has_active_seat: bool = false
## The cards on the table, in play order. Stays until the trick is cleared.
var trick: Array[TrickPlay] = []
## One result per card of the active seat while it decides.
var options: Array[RuleResult] = []
var legal_cards: Array[PlayingCard] = []
## The line on screen. Valid when [member has_line].
var speaker: Hearts.Speaker = Hearts.Speaker.TABLE
var line_key: StringName = &""
var has_line: bool = false
var highlights: Array[PlayingCard] = []
var input_enabled: bool = false
var scores: Array[int] = []
var cue_ids: Array[StringName] = []
var cards_in_hands: int = 0
var cards_captured: int = 0
## Refused learner picks in this run.
var refusal_count: int = 0
## [method HeartsState.fingerprint] of the position, empty before start.
var state_fingerprint: String = ""

## The rejected options, in hand order.
var restrictions: Array[RuleResult]:
	get:
		var rejected: Array[RuleResult] = []
		for option: RuleResult in options:
			if not option.allowed:
				rejected.append(option)
		return rejected

var _hands: Array[CardList] = []


func set_hands(hands: Array[CardList]) -> void:
	_hands = hands.duplicate()


func hand(seat: Hearts.Seat) -> Array[PlayingCard]:
	if seat >= _hands.size():
		var none: Array[PlayingCard] = []
		return none
	return _hands[seat].cards()


func restricted_cards() -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	for option: RuleResult in restrictions:
		cards.append(option.card)
	return cards


## The stable reason key of each restriction, in hand order.
func restriction_keys() -> Array[StringName]:
	var keys: Array[StringName] = []
	for option: RuleResult in restrictions:
		keys.append(Hearts.rule_reason_key(option.reason))
	return keys


## Plain data for a tool that needs JSON. Strings and numbers only.
func to_dictionary() -> Dictionary:
	var restriction_data: Dictionary = {}
	for option: RuleResult in restrictions:
		restriction_data[String(option.card.id)] = String(Hearts.rule_reason_key(option.reason))
	var hands_data: Dictionary = {}
	for seat: Hearts.Seat in Hearts.seats():
		if seat < _hands.size():
			hands_data[String(Hearts.seat_key(seat))] = _card_ids(_hands[seat].cards())
	var trick_data: Array[String] = []
	for play: TrickPlay in trick:
		trick_data.append(str(play))
	var cue_data: Array[String] = []
	for cue_id: StringName in cue_ids:
		cue_data.append(String(cue_id))
	return {
		"fixture_id": String(fixture_id),
		"ruleset_id": String(ruleset_id),
		"rules_revision": rules_revision,
		"heart_points": heart_points,
		"queen_of_spades_points": queen_of_spades_points,
		"step_id": step_id,
		"phase": String(PHASE_KEYS[phase]),
		"active_seat": String(Hearts.seat_key(active_seat)) if has_active_seat else "",
		"trick": trick_data,
		"hands": hands_data,
		"legal_cards": _card_ids(legal_cards),
		"restrictions": restriction_data,
		"speaker": String(Hearts.speaker_key(speaker)) if has_line else "",
		"line_key": String(line_key),
		"highlights": _card_ids(highlights),
		"input_enabled": input_enabled,
		"scores": scores.duplicate(),
		"cue_ids": cue_data,
		"cards_in_hands": cards_in_hands,
		"cards_captured": cards_captured,
		"refusal_count": refusal_count,
	}


func _card_ids(cards: Array[PlayingCard]) -> Array[String]:
	var ids: Array[String] = []
	for card: PlayingCard in cards:
		ids.append(String(card.id))
	return ids
