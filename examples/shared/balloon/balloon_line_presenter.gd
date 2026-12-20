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
const INPUT_HINT: String = "Your turn. Left and Right choose a card, Enter plays it. Or click one."
const SPEAKER_NAMES: Dictionary[Hearts.Speaker, String] = {
	Hearts.Speaker.TABLE: "Table",
	Hearts.Speaker.WILLIAM: "William",
	Hearts.Speaker.EMILY: "Emily",
	Hearts.Speaker.LEARNER: "You",
	Hearts.Speaker.JAMES: "James",
}

var balloon: LessonBalloon:
	get:
		return _balloon

var _balloon: LessonBalloon
var _resource: DialogueResource
var _step_id: int = -1
var _serial: int = 0


func _init(lesson_balloon: LessonBalloon, lines: DialogueResource = null) -> void:
	_balloon = lesson_balloon
	_resource = lines if lines != null else load(LINES_PATH) as DialogueResource
	_balloon.advance_requested.connect(_on_advance_requested)


func present_line(step_id: int, line: LessonLine) -> void:
	_serial += 1
	var serial: int = _serial
	_step_id = step_id if line.awaits_advance else -1
	var speaker: String = SPEAKER_NAMES[Hearts.Speaker.TABLE]
	var text: String = line.rule_text
	var cue: String = find_cue(line)
	if not cue.is_empty():
		var authored: DialogueLine = await DialogueManager.get_next_dialogue_line(
			_resource, cue, [_arguments(line)]
		)
		# A newer line or a dismissal may have arrived while this one resolved.
		if serial != _serial:
			return
		if authored != null:
			speaker = authored.character
			text = authored.text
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
	if line.has_seat:
		candidates.append("%s_%s_to_%s" % [line.key, speaker, Hearts.seat_key(line.seat)])
	candidates.append("%s_%s" % [line.key, speaker])
	candidates.append(String(line.key))
	var cues: PackedStringArray = _resource.get_cues()
	for candidate: String in candidates:
		if cues.has(candidate):
			return candidate
	return ""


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
		taker = "%s takes the trick." % TableBoard.SEAT_NAMES[line.trick_result.winner]
	return "%s %s" % [taker, line.rule_text]
