# SPDX-License-Identifier: MPL-2.0
class_name HostHandStory
extends Control
## A host story around a whole hand: a story beat, a hand of Hearts, a beat
## that depends on what happened in it, then the rest of the match resumed
## from stored data.
##
## It shows the three things a host does with a full hand:
##
## - It starts the table with a setup of its own, here a match of two
##   hands with the teaching bots and full commentary.
## - It listens to [signal HandSession.cues_released] while the hand is
##   played and chooses its next line from the cues. What it says follows
##   every cue of the hand. What it rewards, a biscuit here, it pays
##   once per hand: for a cue in [member CueBeat.fresh] that its own
##   record of rewards paid does not hold yet. The record is the host's
##   and outlives every table and every stored snapshot, so neither a hand
##   dealt again nor a hand left unfinished and resumed is paid twice.
## - On [signal HandSession.hand_completed] it keeps the snapshot as plain
##   data, [method HandBoundary.to_data], frees the table and tells its
##   story. "Play the next hand" reads the data back and resumes the
##   match from it on a new table. What the learner was taught travels in
##   the snapshot, so the second table does not explain the aim again.
##   Data that cannot be read or resumed opens no table: the story says
##   so, [member refusal] says why, and the way out is still offered.
##
## The snapshot holds the seed, so it stays in the host and is never shown.

## Hook for tests and tools: a host line is on screen.
signal line_shown(text: String)
## A table was added and its match is about to begin or resume.
signal hand_started(table: HandStage)
## A hand is over, its table is gone and the snapshot is stored.
signal hand_returned(stored: Dictionary)
## The learner left the table.
signal story_ended

enum Beat {
	INTRO = 0,
	HAND = 1,
	BETWEEN = 2,
	CHOICE = 3,
	RESUMED = 4,
	ENDING = 5,
	ENDED = 6,
	## The stored match could not be gone on with, and the story says so.
	REFUSED = 7,
}

const PLAY_SCENE: PackedScene = preload("res://examples/play/play.tscn")
const BALLOON_SCENE: PackedScene = preload("res://examples/shared/balloon/lesson_balloon.tscn")
const STORY_PATH: String = "res://examples/host/host_hand_story.dialogue"
const ROOM: Color = Color("2b2433")
const HANDS: int = 2

## The seed of the match. Zero draws one at random.
@export var match_seed: int = 0
@export var visibility: Hearts.Visibility = Hearts.Visibility.CONCEALED

var beat: Beat = Beat.INTRO
## The table in play, or null while the story talks.
var stage: HandStage
## The snapshot of the last completed hand as plain data, the way a host
## would write it to its save. Empty before the first hand is done.
var stored: Dictionary = {}
## Why the last [method resume_match] started nothing. Empty when it did.
var refusal: String = ""
## How many tables this story has opened.
var hands_started: int = 0
## Biscuits handed out: one for each fresh cue that earned one.
var biscuits: int = 0
## The result of the match, once its last hand is played.
var result: MatchResult
var reduced_motion: bool = false
## What the tables of the story show to help.
var aids: TableAids = TableAids.new()
var muted: bool = false

var balloon: LessonBalloon:
	get:
		return _balloon

## The window with the rain, for a capture to hold still.
var rain: RainWindow:
	get:
		return _window

var _balloon: LessonBalloon
var _sound: TableSound = TableSound.new()
var _window: RainWindow = RainWindow.new()
var _story: DialogueResource
var _line: DialogueLine
var _state: Dictionary = {}
var _serial: int = 0
var _choice_panel: PanelContainer
var _next_button: Button
var _leave_button: Button
var _ending: Label
var _help: Label
## The cues of the hand on the table, by kind, as last released.
var _cues: Dictionary[StringName, NarrativeCue] = {}
## The kinds among them that earned their reward in this run of the hand.
var _rewarded: Dictionary[StringName, bool] = {}
## Every reward of the match in play, by what it was for, a hand's public
## ID and a cue's kind, with the ID of the cue that earned it. The host's
## own record: it is no part of a snapshot and no table can change it.
var _paid: Dictionary[String, StringName] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story = load(STORY_PATH) as DialogueResource
	add_child(_sound)
	_build()
	_sound.muted = muted
	_balloon.reduced_motion = reduced_motion
	_window.set_process(not reduced_motion)
	_balloon.advance_requested.connect(_sound.click)
	_balloon.advance_requested.connect(_on_advance_requested)
	_reset_state()
	_say("intro")


## What the story's lines are chosen from, for a test to read.
func story_state() -> Dictionary:
	return _state.duplicate()


func is_choice_shown() -> bool:
	return _choice_panel.visible


## The concepts the stored snapshot says the learner has been through.
func stored_concepts() -> Array[StringName]:
	var none: Array[StringName] = []
	if stored.is_empty():
		return none
	return HandBoundary.from_data(stored).introduced_concepts


## Opens a table for a new match of two hands. Nothing of a match played
## before is kept: not its snapshot, its result, its rewards or what the
## story knew of it.
func start_match() -> void:
	if stage != null:
		return
	stored = {}
	result = null
	refusal = ""
	biscuits = 0
	_paid.clear()
	_next_button.disabled = false
	_reset_state()
	var chosen: int = match_seed if match_seed > 0 else randi_range(1, PlaySettings.MAX_SEED)
	_open_table(make_setup(chosen, visibility))


## The match this story plays: two hands under the shipped rules, the
## teaching bots at the table and everything explained.
static func make_setup(seed_value: int, shown: Hearts.Visibility) -> HandSetup:
	var setup: HandSetup = HandSetup.seeded(
		HeartsSettings.default_ruleset(), seed_value, shown, MatchLength.fixed_hands(HANDS)
	)
	setup.profiles = ProfileAssignment.teaching()
	setup.commentary = Commentary.Level.FULL
	return setup


## Reads the stored snapshot back and goes on with the match it describes.
## A snapshot that cannot be read or resumed starts nothing and opens no
## table: [member refusal] says why, as a host would tell its own save
## system.
func resume_match() -> void:
	if stage != null:
		return
	var setup: HandSetup = _read_stored()
	if setup != null:
		_open_table(setup)


## The setup that goes on from the stored snapshot, or null with
## [member refusal] saying why there is none.
func _read_stored() -> HandSetup:
	refusal = ""
	if stored.is_empty():
		refusal = "there is no stored match"
		return null
	var mark: HandBoundary = HandBoundary.from_data(stored)
	if not mark.problems.is_empty():
		refusal = "the stored match cannot be read"
		return null
	if mark.match_over:
		refusal = "the stored match is over"
		return null
	var setup: HandSetup = HandSetup.resuming(mark)
	if not setup.validate().is_ok():
		refusal = "the stored match cannot be resumed"
		return null
	return setup


func leave_table() -> void:
	beat = Beat.ENDED
	_serial += 1
	_balloon.clear()
	_choice_panel.hide()
	_ending.show()
	story_ended.emit()


## Opens a table and starts the setup on it. A setup the rules refuse
## opens nothing: no table is made, counted or announced.
func _open_table(setup: HandSetup) -> void:
	if not setup.validate().is_ok():
		refusal = "the match cannot be set up"
		return
	_window.set_process(false)
	beat = Beat.HAND
	_serial += 1
	_line = null
	_balloon.clear()
	_choice_panel.hide()
	_cues.clear()
	_rewarded.clear()
	hands_started += 1
	stage = PLAY_SCENE.instantiate() as HandStage
	stage.autostart = false
	stage.hosted = true
	stage.aids = aids
	stage.reduced_motion = reduced_motion
	add_child(stage)
	stage.muted = muted
	stage.session.cues_released.connect(_on_cues_released)
	stage.session.hand_completed.connect(_on_hand_completed)
	stage.board.table_rebuilt.connect(_on_table_rebuilt)
	stage.match_finished.connect(_on_match_finished)
	stage.continue_requested.connect(_on_continue_requested)
	stage.exit_requested.connect(_on_exit_requested)
	stage.leave_note = "If you leave, the story goes on without the rest of this match."
	hand_started.emit(stage)
	if stage == null:
		return
	# The table's own answer is the last word on whether a match began.
	if not stage.begin(setup).is_ok():
		hands_started -= 1
		refusal = "the table did not take the match"
		_close_table()


## A hand dealt anew is a hand nothing has happened in yet. What the host
## has paid for stays paid, so a second run earns nothing twice.
func _on_table_rebuilt() -> void:
	_cues.clear()
	_rewarded.clear()


## The one place the host hears what happened at the table.
##
## A reward needs two things. The session calls the cue fresh: it has not
## handed this cue out before in the match as the snapshot knows it. And
## the host has not paid for this hand's queen before, by its own record.
## The second covers what the first cannot: a table opened again from an
## older snapshot, whose ledger has forgotten the hand left unfinished.
func _on_cues_released(released: CueBeat) -> void:
	for cue: NarrativeCue in released.cues:
		_cues[cue.kind] = cue
	for cue: NarrativeCue in released.fresh:
		if cue.kind != NarrativeCue.QUEEN_TAKEN or Hearts.is_learner(cue.recipient):
			continue
		var owed: String = "%s %s" % [stage.session.observe().hand_id, cue.kind]
		if _paid.has(owed):
			continue
		_paid[owed] = cue.id
		_rewarded[cue.kind] = true
		biscuits += 1


## The hand is added to the match. The snapshot goes into the host's own
## keeping as plain data. Between two hands the table is cleared away at
## once, from inside the signal, which the session allows. After the last
## hand the score stays up until the learner answers it.
func _on_hand_completed(mark: HandBoundary) -> void:
	stored = mark.to_data()
	_note_hand(mark)
	if mark.match_over:
		return
	_close_table()
	beat = Beat.BETWEEN
	hand_returned.emit(stored)
	if beat == Beat.BETWEEN and stage == null:
		_say("between")


func _on_match_finished(match_result: MatchResult) -> void:
	result = match_result
	var winners: Array[Hearts.Seat] = match_result.winners
	var learner_won: bool = winners.has(Hearts.Seat.LEARNER)
	_state["result"] = "lost"
	if learner_won:
		_state["result"] = "tied" if winners.size() > 1 else "won"
	_state["winner_name"] = HandText.seat_name(winners[0])


func _on_continue_requested() -> void:
	if stage == null or result == null:
		return
	_close_table()
	beat = Beat.ENDING
	hand_returned.emit(stored)
	if beat == Beat.ENDING and stage == null:
		_say("ending")


## Esc at the table: the story goes on without the rest of the match.
func _on_exit_requested() -> void:
	if stage == null:
		return
	_close_table()
	leave_table()


func _close_table() -> void:
	muted = stage.muted
	reduced_motion = stage.reduced_motion
	_sound.muted = muted
	_balloon.reduced_motion = reduced_motion
	_window.set_process(not reduced_motion)
	_help.text = ExampleStyle.controls(muted, reduced_motion)
	stage.hide()
	remove_child(stage)
	stage.queue_free()
	stage = null


## Fills the story's state from the cues of the hand and the snapshot.
func _note_hand(mark: HandBoundary) -> void:
	_state["queen_taker"] = ""
	_state["queen_name"] = ""
	# True when the queen cue the story tells of is the one just paid for.
	_state["queen_fresh"] = _rewarded.has(NarrativeCue.QUEEN_TAKEN)
	_state["moon_shooter"] = ""
	_state["moon_name"] = ""
	if _cues.has(NarrativeCue.QUEEN_TAKEN):
		var queen: NarrativeCue = _cues[NarrativeCue.QUEEN_TAKEN]
		_state["queen_taker"] = String(Hearts.seat_key(queen.recipient))
		_state["queen_name"] = HandText.seat_name(queen.recipient)
	if _cues.has(NarrativeCue.MOON_SHOT):
		var moon: NarrativeCue = _cues[NarrativeCue.MOON_SHOT]
		_state["moon_shooter"] = String(Hearts.seat_key(moon.recipient))
		_state["moon_name"] = HandText.seat_name(moon.recipient)
	_state["learner_total"] = HeartsRuleText.points_text(mark.totals[Hearts.Seat.LEARNER])
	_state["biscuits"] = biscuits


func _reset_state() -> void:
	_state = {
		"queen_taker": "",
		"queen_name": "",
		"queen_fresh": false,
		"moon_shooter": "",
		"moon_name": "",
		"learner_total": "",
		"biscuits": 0,
		"result": "",
		"winner_name": "",
	}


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
	if _line != null and stage == null:
		_say(_line.next_id)


func _on_cue_ended() -> void:
	match beat:
		Beat.INTRO:
			start_match()
		Beat.RESUMED:
			resume_match()
			# The data may have gone bad while the line was up.
			if stage == null:
				_refuse()
		Beat.BETWEEN:
			beat = Beat.CHOICE
			_choice_panel.show()
			_next_button.grab_focus()
		Beat.REFUSED:
			# The match cannot go on. Leaving is the one choice left.
			beat = Beat.CHOICE
			_next_button.disabled = true
			_choice_panel.show()
			_leave_button.grab_focus()
		Beat.ENDING:
			leave_table()


func _on_next_pressed() -> void:
	if beat != Beat.CHOICE:
		return
	_choice_panel.hide()
	# Read before anything is promised: the host does not say the sheet is
	# as it was left and then find it cannot read it.
	if _read_stored() == null:
		_refuse()
		return
	beat = Beat.RESUMED
	_say("resumed")


## The stored match cannot be gone on with. The story says so and then
## offers the way out, so nobody is left with no table and no choice.
func _refuse() -> void:
	beat = Beat.REFUSED
	_say("unreadable")


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if stage != null or key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_V:
		reduced_motion = not reduced_motion
		_balloon.reduced_motion = reduced_motion
	elif key.keycode == KEY_M:
		muted = not muted
		_sound.muted = muted
	else:
		return
	_window.set_process(not reduced_motion)
	_help.text = ExampleStyle.controls(muted, reduced_motion)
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
	_help = ExampleStyle.label(ExampleStyle.controls(muted, reduced_motion), 16)
	_help.position = Vector2(140, 232)
	_help.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	add_child(_help)
	var title: Label = ExampleStyle.label("A long wet afternoon", 30, true)
	title.position = Vector2(140.0, 150.0)
	add_child(title)
	var note: Label = ExampleStyle.label(
		"A host story around a match of two hands. It keeps the score sheet between them.", 19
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
	_next_button = ExampleStyle.button("Play the next hand")
	_next_button.name = "NextHand"
	_next_button.pressed.connect(_sound.click)
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	_leave_button = ExampleStyle.button("Leave the table")
	_leave_button.name = "LeaveTable"
	_leave_button.pressed.connect(_sound.click)
	_leave_button.pressed.connect(leave_table)
	row.add_child(_leave_button)
	_choice_panel.hide()
	add_child(_choice_panel)
