# SPDX-License-Identifier: MPL-2.0
class_name HandLinePresenter
extends LinePresenter
## [LinePresenter] adapter for a full hand.
##
## A remark goes beside its speaker and expires independently.
## Prompts, refusals and short trick results go to the status strip of the
## [HandHud]. The score of a hand wakes the score panel. Every other line
## that waits for the learner is commentary and goes to the balloon over
## the table with its speaker named: a rule explained, a bot's reason, a
## reaction to the score or praise.
##
## A character's words are one cue of character_lines.dialogue, found by
## [CharacterLines] for the line's key and speaker. A line no character
## has is the table's: a cue of hand_lines.dialogue when one is written
## for the key, else the session's factual rule text. So a bot's reason
## nobody authored is said by the table, in the third person it is worded
## in. Nothing in a dialogue file can raise a card or name one: every
## value a cue may print comes from the line.

signal dismissed

## Hook: a line is now on screen.
signal line_shown(step_id: int, line: LessonLine)

const RemarkBubble = preload("res://examples/play/remark_bubble.gd")
const LINES_PATH: String = "res://examples/play/hand_lines.dialogue"
const TABLE: String = "Table"
const SCORE_KEYS: Array[StringName] = [LessonLine.RESULT_HAND_SCORED, LessonLine.RESULT_MATCH_OVER]

## Who said the line on screen, as the balloon names them. Empty when the
## balloon is down.
var speaker_shown: String:
	get:
		return _balloon.speaker_text()

## The words of the line in the balloon. Empty when it is down.
var text_shown: String:
	get:
		return _balloon.line_text()

var characters: CharacterLines:
	get:
		return _characters

var _hud: HandHud
var _balloon: LessonBalloon
var _resource: DialogueResource
var _characters: CharacterLines = CharacterLines.new()
var _step_id: int = -1
var _bubble: RemarkBubble = RemarkBubble.new()
var _remark_serial: int = 0
var _serial: int = 0


func _init(hand_hud: HandHud, talk: LessonBalloon) -> void:
	_hud = hand_hud
	_hud.add_child(_bubble)
	_balloon = talk
	_resource = load(LINES_PATH) as DialogueResource
	_hud.advance_pressed.connect(_on_score_pressed)
	_balloon.advance_requested.connect(advance)


func clear_remark() -> void:
	_remark_serial += 1
	_bubble.clear()


func present_line(step_id: int, line: LessonLine) -> void:
	if line.kind == LessonLine.Kind.REMARK:
		clear_remark()
		var ticket: int = _remark_serial
		var words: String = await _characters.resolve(line)
		if ticket == _remark_serial:
			var voice: String = BalloonLinePresenter.SPEAKER_NAMES[line.speaker]
			_bubble.say(voice, line.rule_text if words.is_empty() else words)
			line_shown.emit(step_id, line)
		return
	_serial += 1
	var serial: int = _serial
	if line.awaits_advance:
		# Keep the session's order. Only the reason balloon waits, and
		# dismiss invalidates this continuation before clearing the bubble.
		if line.decision != null and _bubble.visible:
			await _bubble.cleared
			if serial != _serial:
				return
		clear_remark()
	_step_id = step_id if line.awaits_advance else -1
	if line.awaits_advance:
		_hud.show_turn(line.seat if line.decision != null else -1)
	if SCORE_KEYS.has(line.key):
		_balloon.clear()
		_hud.set_line("")
		_hud.ready_scores()
		line_shown.emit(step_id, line)
		return
	var speaker: String = TABLE
	var text: String = await _characters.resolve(line)
	# A newer line or a dismissal may have arrived while this one resolved.
	if serial != _serial:
		return
	if not text.is_empty():
		speaker = BalloonLinePresenter.SPEAKER_NAMES[line.speaker]
	else:
		text = await _table_text(line)
		if serial != _serial:
			return
	if line.awaits_advance:
		_hud.set_line("")
		var footer: String = line.rule_text if line.is_praise() else ""
		if line.pass_decision != null and speaker != TABLE:
			footer = line.rule_text.get_slice(".", 0) + "."
		_hud.show_turn(line.seat if line.decision != null else -1, speaker)
		_balloon.show_text(speaker, text, footer, "", true)
	else:
		_balloon.clear()
		_hud.set_line(text)
	line_shown.emit(step_id, line)


func dismiss() -> void:
	_serial += 1
	clear_remark()
	dismiss_result()


func dismiss_result() -> void:
	_hud.show_turn(-1)
	_serial += 1
	_step_id = -1
	_hud.set_line("")
	_balloon.clear()
	dismissed.emit()


## True while a line waits for the learner.
func is_waiting() -> bool:
	return _step_id >= 0


## Answers the waiting line, once: the balloon's press and the score
## panel's button both end here.
func advance() -> void:
	var step_id: int = _step_id
	_step_id = -1
	if step_id >= 0:
		report_advanced(step_id)


## The score panel's button answers the score, never a line in the balloon.
func _on_score_pressed() -> void:
	if not _balloon.is_waiting():
		advance()


## What the table says: its own cue for the key, the short form of a
## trick's result, or the session's factual text.
func _table_text(line: LessonLine) -> String:
	if line.trick_result != null:
		return _trick_text(line)
	if line.speaker == Hearts.Speaker.TABLE and _resource.get_cues().has(String(line.key)):
		var authored: DialogueLine = await DialogueManager.get_next_dialogue_line(
			_resource, String(line.key), [_arguments(line)]
		)
		if authored != null:
			return authored.text
	return line.rule_text


## "James takes the trick. The king of clubs was the highest club. It
## costs 14 points." from the settlement the session sent. A result the
## learner is asked to read also says who bears the points.
func _trick_text(line: LessonLine) -> String:
	var trick: TrickResult = line.trick_result
	var taker: String = "You take the trick."
	if not Hearts.is_learner(trick.winner):
		taker = "%s takes the trick." % HandText.seat_name(trick.winner)
	var text: String = "%s %s" % [taker, HeartsRuleText.winner_text(trick)]
	if trick.points > 0:
		text += " It costs %s." % HeartsRuleText.points_text(trick.points)
		if line.awaits_advance:
			text += " %s" % HeartsRuleText.POINTS_COUNT_AGAINST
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
