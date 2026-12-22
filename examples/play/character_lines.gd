# SPDX-License-Identifier: MPL-2.0
class_name CharacterLines
extends RefCounted
## Finds what a character says for a [LessonLine] of a full hand: one cue
## of character_lines.dialogue, resolved through Dialogue Manager 4 with
## its slots filled from the typed line.
##
## A cue is named for the line's key and its speaker,
## [code]reason_duck_under_james[/code]. A line with no cue for its
## speaker is said by the table in the session's factual words: a bot's
## unauthored reason is worded in the third person, so it is the table's
## to say. The same holds when a cue asks for a slot the line does not
## carry. A slot is never left open on screen.
##
## Every slot comes from the line the session sent, which has already
## passed the visibility check. Nothing here reads a hand.

const PATH: String = "res://examples/play/character_lines.dialogue"
const BOTS: Array[Hearts.Speaker] = [
	Hearts.Speaker.WILLIAM, Hearts.Speaker.EMILY, Hearts.Speaker.JAMES
]
const COUNT_WORDS: Array[String] = [
	"no",
	"one",
	"two",
	"three",
	"four",
	"five",
	"six",
	"seven",
	"eight",
	"nine",
	"ten",
	"eleven",
	"twelve",
	"thirteen"
]
## Reasons whose first supporting card is the card now winning the trick.
const UNDER_A_WINNER: Array[Hearts.StrategyReason] = [
	Hearts.StrategyReason.DUCK_UNDER,
	Hearts.StrategyReason.PRESERVE_LOW,
	Hearts.StrategyReason.UNLOAD_QUEEN,
]

var _resource: DialogueResource
var _slot_pattern: RegEx = RegEx.create_from_string("\\{\\{\\s*(\\w+)\\s*\\}\\}")
var _slots_used: Dictionary[String, PackedStringArray] = {}


func _init(lines: DialogueResource = null) -> void:
	_resource = lines if lines != null else load(PATH) as DialogueResource
	for cue: String in _resource.get_cues():
		_slots_used[cue] = _find_slots(cue)


## Every cue of the file, as written: "reason_create_void_william".
func cues() -> PackedStringArray:
	return _resource.get_cues()


## The slots a cue asks for, in the order they appear.
func slots_used(cue: String) -> PackedStringArray:
	return _slots_used.get(cue, PackedStringArray())


## The cue name a line of this key and speaker would have.
static func cue_name(key: StringName, speaker: Hearts.Speaker) -> String:
	return "%s_%s" % [key, Hearts.speaker_key(speaker)]


## The authored cue for a line, or nothing: when the speaker is not a bot,
## when nobody wrote the line, or when the line lacks a slot the cue uses.
func cue_for(line: LessonLine) -> String:
	if not BOTS.has(line.speaker):
		return ""
	var cue: String = cue_name(line.key, line.speaker)
	if not _slots_used.has(cue):
		return ""
	var given: Dictionary[String, String] = slots(line)
	for slot: String in _slots_used[cue]:
		if not given.has(slot) or given[slot].is_empty():
			return ""
	return cue


## The authored words of a line, or nothing when [method cue_for] finds
## no cue. Asks Dialogue Manager for the one line and keeps no state.
func resolve(line: LessonLine) -> String:
	var cue: String = cue_for(line)
	if cue.is_empty():
		return ""
	var authored: DialogueLine = await DialogueManager.get_next_dialogue_line(
		_resource, cue, [slots(line)]
	)
	return authored.text if authored != null else ""


## The values a cue may print, each from the typed line. A slot the line
## cannot fill is left out, and a cue that needs it is not used.
static func slots(line: LessonLine) -> Dictionary[String, String]:
	var given: Dictionary[String, String] = {}
	if line.kind == LessonLine.Kind.REMARK and line.has_seat:
		given["Seat"] = HandText.seat_name(line.seat)
		given["seat"] = "you" if Hearts.is_learner(line.seat) else given["Seat"]
		given["Has"] = "You have" if Hearts.is_learner(line.seat) else given["Seat"] + " has"
	if line.card != null:
		_put_card(given, "card", line.card)
	if line.has_led_suit:
		given["led"] = HeartsRuleText.suit_name(line.led_suit)
	var decision: PlayDecision = line.decision
	if decision != null:
		_put_suit(given, decision.subject_suit if decision.has_subject_suit else decision.card.suit)
		var support: Array[PlayingCard] = decision.supporting_cards
		if UNDER_A_WINNER.has(decision.reason) and not support.is_empty():
			_put_card(given, "winning", support[0])
		if decision.reason == Hearts.StrategyReason.SHORTEN_SUIT:
			# A suit of one is a singleton and has a reason of its own, so
			# the plural in "two clubs" always holds.
			if support.size() >= 2 and support.size() < COUNT_WORDS.size():
				given["count"] = COUNT_WORDS[support.size()]
		var shows_void: bool = decision.reason == Hearts.StrategyReason.AVOID_SHOWN_VOID
		if shows_void and decision.has_subject_seat and not support.is_empty():
			var seat: Hearts.Seat = decision.subject_seat
			var you: bool = Hearts.is_learner(seat)
			given["seat"] = "you" if you else HandText.seat_name(seat)
			given["Seat"] = HandText.seat_name(seat)
			given["seat_has"] = "you have" if you else "%s has" % HandText.seat_name(seat)
			given["shown"] = HeartsRuleText.card_phrase(support[0])
	var passed: PassDecision = line.pass_decision
	if passed != null and passed.has_subject_suit:
		_put_suit(given, passed.subject_suit)
	if line.standout != null and line.standout.winning != null:
		_put_card(given, "winning", line.standout.winning)
	if not line.cues.is_empty() and line.cues[0].has_margins and line.cues[0].margin_after > 0:
		given["margin"] = HeartsRuleText.points_text(line.cues[0].margin_after)
	return given


static func _put_card(given: Dictionary[String, String], slot: String, card: PlayingCard) -> void:
	var phrase: String = HeartsRuleText.card_phrase(card)
	given[slot] = phrase
	given[slot.capitalize()] = phrase.left(1).to_upper() + phrase.substr(1)


static func _put_suit(given: Dictionary[String, String], suit: PlayingCard.Suit) -> void:
	given["suit"] = HeartsRuleText.suit_name(suit)
	given["a_suit"] = HeartsRuleText.SUIT_SINGULAR[suit]


## The slots in the words of a cue: every {{name}} of the first line of
## dialogue the cue leads to.
func _find_slots(cue: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var id: String = str(_resource.cues.get(cue, ""))
	var hops: int = 0
	while _resource.lines.has(id) and hops < 4:
		hops += 1
		var data: Dictionary = _resource.lines[id]
		var text: String = str(data.get(&"text", data.get("text", "")))
		if not text.is_empty():
			for hit: RegExMatch in _slot_pattern.search_all(text):
				if not found.has(hit.get_string(1)):
					found.append(hit.get_string(1))
			break
		id = str(data.get(&"next_id", data.get("next_id", "")))
	return found
