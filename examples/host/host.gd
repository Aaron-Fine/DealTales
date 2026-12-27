# SPDX-License-Identifier: MPL-2.0
class_name HostStory
extends Control
## A host story in miniature: three lines, the Hearts lesson, then a closing
## line chosen from the lesson's typed result.
##
## This is the handshake a visual novel would do. The host owns its own
## dialogue file and its own balloon. It adds the lesson scene, waits for
## one [LessonResult], frees the scene and carries on. Nothing of the lesson
## stays in the tree, and a second lesson starts from nothing.

## Hook for tests and tools: a host line is on screen.
signal line_shown(text: String)
## A lesson stage was added and is about to begin.
signal lesson_started(lesson: LessonStage)
## The lesson handed back its result and the stage is gone.
signal lesson_returned(result: LessonResult)
## The learner chose to leave the table.
signal story_ended

enum Beat { INTRO = 0, LESSON = 1, CLOSING = 2, CHOICE = 3, ENDED = 4 }

const LESSON_SCENE: PackedScene = preload("res://examples/lesson/lesson.tscn")
const BALLOON_SCENE: PackedScene = preload("res://examples/shared/balloon/lesson_balloon.tscn")
const STORY_PATH: String = "res://examples/host/host_story.dialogue"
const ROOM: Color = Color("2b2433")

## A trick to play in every lesson instead of a random one.
@export var trick: HeartsFixture

var muted: bool:
	get:
		return _sound.muted
	set(value):
		_sound.muted = value
var reduced_motion: bool = false:
	get:
		return _balloon.reduced_motion if _balloon != null else reduced_motion
	set(value):
		reduced_motion = value
		if _balloon != null:
			_balloon.reduced_motion = value
			_window.set_process(not value)

var beat: Beat = Beat.INTRO
## The running lesson, or null between lessons.
var stage: LessonStage
## One typed result per lesson played, oldest first.
var results: Array[LessonResult] = []
## How many lessons this host has started.
var lessons_started: int = 0

var balloon: LessonBalloon:
	get:
		return _balloon

var _balloon: LessonBalloon
var _sound: TableSound = TableSound.new()
var _help: Label
var _window: RainWindow = RainWindow.new()
var _story: DialogueResource
var _line: DialogueLine
var _state: Dictionary = {
	"queen_recipient": "", "queen_name": "", "queen_points": 0, "learner_points": 0
}
var _serial: int = 0
var _choice_panel: PanelContainer
var _again_button: Button
var _leave_button: Button
var _ending: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story = load(STORY_PATH) as DialogueResource
	add_child(_sound)
	var reduced: bool = reduced_motion
	_build()
	reduced_motion = reduced
	_help.text = ExampleStyle.controls(muted, reduced)
	_balloon.advance_requested.connect(_sound.click)
	_balloon.advance_requested.connect(_on_advance_requested)
	_say("intro")


## The seat the closing branch was chosen for, as the story saw it.
func closing_recipient() -> String:
	var recipient: String = _state["queen_recipient"]
	return recipient


func is_choice_shown() -> bool:
	return _choice_panel.visible


func start_lesson() -> void:
	if stage != null:
		return
	_window.set_process(false)
	beat = Beat.LESSON
	_serial += 1
	_balloon.clear()
	_choice_panel.hide()
	lessons_started += 1
	stage = LESSON_SCENE.instantiate() as LessonStage
	stage.hosted = true
	stage.trick = trick
	stage.reduced_motion = _balloon.reduced_motion
	add_child(stage)
	stage.muted = _sound.muted
	stage.completed.connect(_on_lesson_completed, CONNECT_ONE_SHOT)
	lesson_started.emit(stage)
	stage.begin()


func leave_table() -> void:
	beat = Beat.ENDED
	_choice_panel.hide()
	_ending.show()
	story_ended.emit()


func _say(cue: String) -> void:
	_serial += 1
	var serial: int = _serial
	var next: DialogueLine = await DialogueManager.get_next_dialogue_line(_story, cue, [_state])
	if serial != _serial:
		return
	_line = next
	if next == null:
		_balloon.clear()
		_on_cue_ended()
		return
	var words: String = CastNames.put_in(next.text)
	_balloon.show_text(next.character, words, "", "", true)
	line_shown.emit(words)


func _on_advance_requested() -> void:
	if _line != null:
		_say(_line.next_id)


func _on_cue_ended() -> void:
	match beat:
		Beat.INTRO:
			start_lesson()
		Beat.CLOSING:
			beat = Beat.CHOICE
			_choice_panel.show()
			_again_button.grab_focus()


## The one place the host reads the lesson's result.
func _on_lesson_completed(result: LessonResult) -> void:
	results.append(result)
	_state["queen_recipient"] = (
		String(Hearts.seat_key(result.queen_recipient)) if result.queen_taken else ""
	)
	_state["queen_name"] = HandText.seat_name(result.queen_recipient) if result.queen_taken else ""
	_state["learner_points"] = result.score_delta(Hearts.Seat.LEARNER)
	_state["queen_points"] = result.score_delta(result.queen_recipient)
	_sound.muted = stage.muted
	_balloon.reduced_motion = stage.reduced_motion
	_window.set_process(not _balloon.reduced_motion)
	_help.text = ExampleStyle.controls(_sound.muted, _balloon.reduced_motion)
	_sound.click()
	stage.hide()
	stage.queue_free()
	stage = null
	beat = Beat.CLOSING
	var serial: int = _serial
	lesson_returned.emit(result)
	# A subscriber may have started the next lesson or left the table from
	# inside the signal. Then the closing line belongs to nobody.
	if beat != Beat.CLOSING or stage != null or serial != _serial:
		return
	_say("closing")


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if stage != null or key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_V:
		_balloon.reduced_motion = not _balloon.reduced_motion
	elif key.keycode == KEY_M:
		_sound.muted = not _sound.muted
	else:
		return
	_window.set_process(not _balloon.reduced_motion)
	_help.text = ExampleStyle.controls(_sound.muted, _balloon.reduced_motion)
	get_viewport().set_input_as_handled()


func _build() -> void:
	var room: ColorRect = ColorRect.new()
	room.color = ROOM
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ExampleStyle.dress(room)
	add_child(room)
	_window.position = Vector2(997, 236)
	add_child(_window)
	_help = ExampleStyle.label(ExampleStyle.controls(false, false), 16)
	_help.position = Vector2(140, 232)
	_help.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	add_child(_help)
	var title: Label = ExampleStyle.label("A rainy afternoon", 30, true)
	title.position = Vector2(140.0, 150.0)
	add_child(title)
	var note: Label = ExampleStyle.label(
		"A host story in three lines. The card table is a lesson it starts and hears back from.", 19
	)
	note.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	note.position = Vector2(140.0, 196.0)
	add_child(note)
	_ending = ExampleStyle.label("You leave the table. The story goes on from here.", 24)
	_ending.position = Vector2(140.0, 300.0)
	_ending.hide()
	add_child(_ending)
	_balloon = BALLOON_SCENE.instantiate() as LessonBalloon
	add_child(_balloon)
	_choice_panel = PanelContainer.new()
	_choice_panel.name = "ChoicePanel"
	_choice_panel.add_theme_stylebox_override("panel", ExampleStyle.panel_box())
	_choice_panel.position = Vector2(140.0, 300.0)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_choice_panel.add_child(row)
	_again_button = ExampleStyle.button("Play another trick")
	_again_button.pressed.connect(_sound.click)
	_again_button.pressed.connect(start_lesson)
	row.add_child(_again_button)
	_leave_button = ExampleStyle.button("Leave the table")
	_leave_button.pressed.connect(_sound.click)
	_leave_button.pressed.connect(leave_table)
	row.add_child(_leave_button)
	_choice_panel.hide()
	add_child(_choice_panel)
