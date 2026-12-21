# SPDX-License-Identifier: MPL-2.0
class_name HandLinePresenter
extends LinePresenter
## [LinePresenter] adapter for a full hand. The table is the only speaker,
## so a line goes to the status strip of the [HandHud] and a line that waits
## for the learner wakes the score panel.
##
## Each line is one cue in a .dialogue file, resolved through Dialogue
## Manager 4 by the line key. A line nobody authored falls back to the
## session's factual rule text. A trick's result is always that text, made
## short. Nothing in the dialogue file can raise a card or name one: the
## values a cue may print all come from the line.

signal dismissed

## Hook: a line is now on screen.
signal line_shown(step_id: int, line: LessonLine)

const LINES_PATH: String = "res://examples/play/hand_lines.dialogue"

var _hud: HandHud
var _resource: DialogueResource
var _step_id: int = -1
var _serial: int = 0


func _init(hand_hud: HandHud) -> void:
	_hud = hand_hud
	_resource = load(LINES_PATH) as DialogueResource
	_hud.advance_pressed.connect(advance)


func present_line(step_id: int, line: LessonLine) -> void:
	_serial += 1
	var serial: int = _serial
	_step_id = step_id if line.awaits_advance else -1
	var text: String = _trick_text(line) if line.trick_result != null else line.rule_text
	if line.score_board == null and _resource.get_cues().has(String(line.key)):
		var authored: DialogueLine = await DialogueManager.get_next_dialogue_line(
			_resource, String(line.key), [_arguments(line)]
		)
		# A newer line or a dismissal may have arrived while this one resolved.
		if serial != _serial:
			return
		if authored != null:
			text = authored.text
	if line.awaits_advance:
		_hud.set_line("")
		_hud.ready_scores()
	else:
		_hud.set_line(text)
	line_shown.emit(step_id, line)


func dismiss() -> void:
	_serial += 1
	_step_id = -1
	_hud.set_line("")
	dismissed.emit()


## True while a line waits for the learner.
func is_waiting() -> bool:
	return _step_id >= 0


## Answers the waiting line, once. The score panel's button calls this.
func advance() -> void:
	var step_id: int = _step_id
	_step_id = -1
	if step_id >= 0:
		report_advanced(step_id)


## "James takes the trick. The king of clubs was the highest club. The
## trick costs 14 points." from the settlement the session sent.
func _trick_text(line: LessonLine) -> String:
	var trick: TrickResult = line.trick_result
	var taker: String = "You take the trick."
	if not Hearts.is_learner(trick.winner):
		taker = "%s takes the trick." % HandText.seat_name(trick.winner)
	var text: String = "%s %s" % [taker, HeartsRuleText.winner_text(trick)]
	if trick.points > 0:
		text += " It costs %s." % HeartsRuleText.points_text(trick.points)
	return text


func _arguments(line: LessonLine) -> Dictionary[String, String]:
	var led_suit: String = HeartsRuleText.suit_name(line.led_suit) if line.has_led_suit else ""
	var refused: String = ""
	if line.card != null and String(line.key).begins_with("refusal_"):
		refused = HeartsRuleText.card_name(line.card)
	return {
		"led_suit": led_suit,
		"led_suit_title": led_suit.capitalize(),
		"refused_card": refused,
		"rule_text": line.rule_text,
	}
