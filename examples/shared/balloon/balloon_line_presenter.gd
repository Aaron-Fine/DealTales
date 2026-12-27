# SPDX-License-Identifier: MPL-2.0
class_name BalloonLinePresenter
extends LinePresenter
## [LinePresenter] adapter: resolves a line key to authored text through
## Dialogue Manager 4 and shows it in a [LessonBalloon].
##
## Each line is one cue in a .dialogue file. Dialogue Manager is asked for
## that one line and keeps no state, so a host story can run its own
## dialogue beside a lesson. Cue lookup goes from the most specific name to
## the least: key, speaker and subject seat, then key and speaker, then the
## key alone. A line nobody authored falls back to the session's factual
## rule text in the table's voice, or to silence when there is none.
##
## Highlights come from the session. Nothing in the dialogue file can raise
## a card.

signal dismissed

## Hook: a line is now on screen. A polish pass can react to the key here,
## for example to [constant LessonLine.RESULT_QUEEN_TAKEN].
signal line_shown(step_id: int, line: LessonLine)

const LINES_PATH: String = "res://examples/shared/balloon/lesson_lines.dialogue"
## The one trick whose lines in [constant LINES_PATH] name its cards.
const WRITTEN_FOR: StringName = &"hearts.last_club"
## What the others say at a trick nobody wrote lines for, with slots for its
## cards. What it lacks is looked up among the lines of the full hand.
const TRICK_LINES_PATH: String = "res://examples/shared/balloon/trick_lines.dialogue"
const INPUT_HINT: String = "Your turn. Left and Right choose a card, Enter plays it. Or click one."

## True for a trick dealt at random. The authored lines name the cards of
## the one arranged trick, so another trick must not use them.
var any_trick: bool = false

var balloon: LessonBalloon:
	get:
		return _balloon

var _balloon: LessonBalloon
var _resource: DialogueResource
var _step_id: int = -1
var _serial: int = 0
var _trick_lines: DialogueResource = TableSkin.worn().trick_lines
var _trick_voices: CharacterLines
var _hand_voices: CharacterLines = CharacterLines.new()


func _init(lesson_balloon: LessonBalloon, lines: DialogueResource = null) -> void:
	_balloon = lesson_balloon
	_resource = lines if lines != null else load(LINES_PATH) as DialogueResource
	if _trick_lines == null:
		_trick_lines = load(TRICK_LINES_PATH) as DialogueResource
	_trick_voices = CharacterLines.new(_trick_lines)
	_balloon.advance_requested.connect(_on_advance_requested)


## The name over a line, "Table" for the table's own.
static func speaker_name(speaker: Hearts.Speaker) -> String:
	match speaker:
		Hearts.Speaker.TABLE:
			return "Table"
		Hearts.Speaker.LEARNER:
			return "You"
	return CastNames.of(Hearts.speaker_key(speaker))


func present_line(step_id: int, line: LessonLine) -> void:
	_serial += 1
	var serial: int = _serial
	_step_id = step_id if line.awaits_advance else -1
	var speaker: String = speaker_name(Hearts.Speaker.TABLE)
	var text: String = line.rule_text
	var said: String = await _said_of_any_trick(line)
	if serial != _serial:
		return
	var cue: String = find_cue(line) if said.is_empty() else ""
	if not said.is_empty():
		speaker = speaker_name(line.speaker)
		text = said
	elif not cue.is_empty():
		var authored: DialogueLine = await DialogueManager.get_next_dialogue_line(
			_resource, cue, [_arguments(line)]
		)
		# A newer line or a dismissal may have arrived while this one resolved.
		if serial != _serial:
			return
		if authored != null:
			speaker = CastNames.put_in(authored.character)
			text = CastNames.put_in(authored.text)
	if text.is_empty():
		_balloon.clear()
		return
	var hint: String = "" if line.awaits_advance else INPUT_HINT
	_balloon.show_text(speaker, text, _footer(line), hint, line.awaits_advance)
	line_shown.emit(step_id, line)


func dismiss() -> void:
	_serial += 1
	_step_id = -1
	_balloon.clear()
	dismissed.emit()


## The most specific cue that exists for this line, or an empty string.
func find_cue(line: LessonLine) -> String:
	var speaker: String = String(Hearts.speaker_key(line.speaker))
	var candidates: Array[String] = []
	if any_trick and line.speaker != Hearts.Speaker.TABLE:
		return ""
	if line.has_seat:
		candidates.append("%s_%s_to_%s" % [line.key, speaker, Hearts.seat_key(line.seat)])
	candidates.append("%s_%s" % [line.key, speaker])
	candidates.append(String(line.key))
	var cues: PackedStringArray = _resource.get_cues()
	for candidate: String in candidates:
		if cues.has(candidate):
			return candidate
	return ""


## A character's words at a random trick, or nothing for the table to say it
## instead.
func _said_of_any_trick(line: LessonLine) -> String:
	if not any_trick or line.speaker == Hearts.Speaker.TABLE:
		return ""
	if line.key == LessonLine.RESULT_QUEEN_TAKEN:
		return await _said_of_the_queen(line)
	var words: String = await _trick_voices.resolve(line)
	return words if not words.is_empty() else await _hand_voices.resolve(line)


## The leader's word on where the queen went: to the leader, to the learner
## or to somebody else.
func _said_of_the_queen(line: LessonLine) -> String:
	var whom: String = "other"
	if Hearts.speaker_for(line.seat) == line.speaker:
		whom = "self"
	elif Hearts.is_learner(line.seat):
		whom = "learner"
	var cue: String = "%s_%s_to_%s" % [line.key, Hearts.speaker_key(line.speaker), whom]
	var taker: String = HandText.seat_name(line.seat)
	var authored: DialogueLine = await DialogueManager.get_next_dialogue_line(
		_trick_lines, cue, [{"taker": taker}]
	)
	return CastNames.put_in(authored.text) if authored != null else ""


func _on_advance_requested() -> void:
	var step_id: int = _step_id
	_step_id = -1
	if step_id >= 0:
		report_advanced(step_id)


## The values a cue may print. All of them come from the line, which the
## session has already checked against what the audience may see.
func _arguments(line: LessonLine) -> Dictionary:
	# The session supplies the led suit as a typed argument on prompts,
	# refusals and results. Nothing here guesses it from the cards.
	var led_suit: String = ""
	if line.has_led_suit:
		led_suit = HeartsRuleText.suit_name(line.led_suit)
	elif line.rule_result != null and line.rule_result.has_led_suit:
		led_suit = HeartsRuleText.suit_name(line.rule_result.led_suit)
	var refused: String = ""
	if line.key == LessonLine.REFUSAL_MUST_FOLLOW and line.card != null:
		refused = "The %s" % HeartsRuleText.card_phrase(line.card).trim_prefix("the ")
	return {
		"led_suit": led_suit,
		"led_suit_title": led_suit.capitalize(),
		"refused_card": refused,
		"rule_text": line.rule_text,
		"points": line.trick_result.points if line.trick_result != null else 0,
		"heart": line.heart_points,
		"queen": line.queen_points,
	}


## Under a result line, say who took the trick and why, in the rules' words.
func _footer(line: LessonLine) -> String:
	if line.trick_result == null:
		return ""
	var taker: String = "You take the trick."
	if not Hearts.is_learner(line.trick_result.winner):
		taker = "%s takes the trick." % HandText.seat_name(line.trick_result.winner)
	return "%s %s" % [taker, line.rule_text]
