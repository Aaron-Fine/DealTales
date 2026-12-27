# SPDX-License-Identifier: MPL-2.0
class_name TableTalk
extends Control
## What the others say in passing: a line in a bubble beside whoever says
## it, gone by itself. It asks nothing, stops nothing and says only what
## everybody at the table has just seen, so it is there with the hands face
## down as well.
##
## A hand has at most [constant MOST] of these, and none while the table
## says less than everything. The words are in table_talk.dialogue.

const PATH: String = "res://examples/play/table_talk.dialogue"
const MOST: int = 3
const WIDTH: float = 300.0
const HOLD: float = 2.4
const HOLD_A_LETTER: float = 0.045
## The upper corner of a bubble that is beside a seat's head.
const PLACES: Dictionary[Hearts.Seat, Vector2] = {
	Hearts.Seat.WILLIAM: Vector2(708.0, 70.0),
	Hearts.Seat.EMILY: Vector2(662.0, 158.0),
	Hearts.Seat.JAMES: Vector2(318.0, 158.0),
}
const VOICES: Dictionary[Hearts.Seat, String] = {
	Hearts.Seat.WILLIAM: "william", Hearts.Seat.EMILY: "emily", Hearts.Seat.JAMES: "james"
}

var reduced_motion: bool = false
var _resource: DialogueResource = _lines()
var _box: PanelContainer = PanelContainer.new()
var _words: Label = ExampleStyle.label("", 17)
var _left: float = 0.0
var _count: int = 0
var _ticket: int = 0
var _turn: int = 0
var _speaking: Hearts.Seat = Hearts.Seat.WILLIAM


func _init() -> void:
	name = "TableTalk"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.name = "Bubble"
	var paper: StyleBoxFlat = StyleBoxFlat.new()
	paper.bg_color = TableSkin.worn().paper
	paper.set_corner_radius_all(16)
	paper.set_content_margin_all(12)
	paper.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	paper.shadow_size = 8
	_box.add_theme_stylebox_override("panel", paper)
	_words.add_theme_font_override("font", TableSkin.worn().dialogue_font)
	_words.add_theme_color_override("font_color", Color("2a2320"))
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size = Vector2(WIDTH - 24.0, 0.0)
	_box.add_child(_words)
	_box.hide()
	add_child(_box)


static func _lines() -> DialogueResource:
	var own: DialogueResource = TableSkin.worn().table_talk
	return own if own != null else load(PATH) as DialogueResource


## A new hand: everybody may speak again.
func start_hand() -> void:
	_count = 0
	hush()


func hush() -> void:
	_ticket += 1
	_left = 0.0
	_box.hide()


## [param speaker] now says something in the balloon, so their own bubble
## makes room: nobody speaks in two places.
func give_way_to(speaker: Hearts.Speaker) -> void:
	if _box.visible and speaker == Hearts.speaker_for(_speaking):
		hush()


func text() -> String:
	return _words.text if _box.visible else ""


## Something everybody saw. [param beat] comes from the session.
func hear(beat: CueBeat) -> void:
	if _count >= MOST or beat.fresh.is_empty():
		return
	for cue: NarrativeCue in beat.cues:
		if cue.audience == NarrativeCue.Audience.PUBLIC and _hear_cue(cue):
			return


func _hear_cue(cue: NarrativeCue) -> bool:
	match cue.kind:
		NarrativeCue.QUEEN_TAKEN, NarrativeCue.MOON_SHOT:
			var yours: bool = cue.subject == Hearts.Seat.LEARNER
			var speaker: Hearts.Seat = _next_voice() if yours else cue.subject
			_speak("%s_%s" % [cue.kind, "learner" if yours else "self"], speaker)
			return true
		NarrativeCue.HEARTS_BROKEN:
			_speak("hearts_broken", _next_voice(cue.subject))
			return true
	return false


## The bots take turns, and nobody comments on their own play here.
func _next_voice(but_not: Hearts.Seat = Hearts.Seat.LEARNER) -> Hearts.Seat:
	var bots: Array[Hearts.Seat] = VOICES.keys()
	_turn += 1
	if bots[_turn % bots.size()] == but_not:
		_turn += 1
	return bots[_turn % bots.size()]


func _speak(stem: String, seat: Hearts.Seat) -> void:
	_count += 1
	_ticket += 1
	_speaking = seat
	var ticket: int = _ticket
	var cue: String = "%s_%s_%d" % [stem, VOICES[seat], 1 + _turn % 2]
	if not _resource.get_cues().has(cue):
		cue = "%s_%s_1" % [stem, VOICES[seat]]
	var line: DialogueLine = await DialogueManager.get_next_dialogue_line(_resource, cue)
	if line == null or ticket != _ticket or not is_inside_tree():
		return
	_words.text = CastNames.put_in(line.text)
	_box.show()
	_box.reset_size()
	_box.position = PLACES[seat]
	_box.modulate.a = 1.0
	_left = HOLD + line.text.length() * HOLD_A_LETTER


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if not reduced_motion:
		_box.modulate.a = clampf(_left / 0.25, 0.0, 1.0)
	if _left <= 0.0:
		_box.hide()
