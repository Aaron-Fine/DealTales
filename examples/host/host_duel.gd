# SPDX-License-Identifier: MPL-2.0
class_name HostDuelStory
extends Control
## A host story around a match for two: a snowed-in evening, an old
## cribbage board and what William has to say about both between the deals.
##
## It shows what a host does with a two-player table:
##
## - It starts a [DuelStage] with a setup of its own and marks it
##   [member DuelStage.hosted], so that the way on leads back to the story.
## - After every deal it takes the match away as plain data, frees the
##   table and picks its next words from the scores and the cues.
## - It goes on from the data, now or on another evening. Data that cannot
##   be read is not repaired: the story says so and a new match starts.
##
## The data holds the seed, so it stays with the host and is never shown.

## Hook for tests and tools: a line of the story is on screen.
signal line_shown(text: String)
## A table was opened, for a new match or a stored one.
signal table_opened(table: DuelStage)
## [member stored] changed. A host with a save writes it now.
signal stored_changed
## The learner is done with the story.
signal exit_requested

enum Beat {
	INTRO = 0,
	TABLE = 1,
	BETWEEN = 2,
	CHOICE = 3,
	PUT_AWAY = 4,
	ENDING = 5,
	ENDED = 6,
}

const BALLOON_SCENE: PackedScene = preload("res://examples/shared/balloon/lesson_balloon.tscn")
const STORY_PATH: String = "res://examples/host/host_duel_story.dialogue"
const TARGET: int = 61
## A loss by no more than this was a close one.
const CLOSE: int = 6
## What the story mentions, the rarest first.
const MOMENTS: Array[StringName] = [&"big_hand_learner", &"big_hand_self", &"empty_hand_self"]
const WINDOW: Rect2 = Rect2(960.0, 74.0, 176.0, 210.0)
const PANEL_AT: Vector2 = Vector2(140.0, 600.0)
const PACK_AT: Vector2 = Vector2(820.0, 420.0)

## The seed of a new match. Zero draws one at random.
@export var match_seed: int = 0
## True when another screen opened the story and is there to go back to.
@export var embedded: bool = false

## The match as plain data with how much was told of the board's story, the
## way a host would write it to its save. Empty when no match waits. Set it
## before the story enters the tree to go on with one.
var stored: Dictionary = {}
## Lessons the learner has had. A host may bring some along.
var lessons: Array[StringName] = []
var muted: bool = false
var reduced_motion: bool = false
var fast: bool = false
## What the tables of the story show to help.
var aids: TableAids = TableAids.new()

var beat: Beat = Beat.INTRO
## The table in play, or null while the story talks.
var stage: DuelStage
## The result of the match once it is over.
var result: DuelResult

var balloon: LessonBalloon:
	get:
		return _balloon
## The snow, for a capture to hold still.
var snow: SnowFall = SnowFall.new(WINDOW.grow(-9.0))

var _balloon: LessonBalloon
var _sound: TableSound = TableSound.new()
var _room: TableRoom
var _board: CribBoard = CribBoard.new()
## The same weather behind the window at the table.
var _table_snow: SnowFall
var _story: DialogueResource
var _line: DialogueLine
var _state: Dictionary = {}
var _serial: int = 0
var _told: int = 0
## How many cues the match had when the deal on the table began.
var _cues_before: int = 0
var _panel: PanelContainer
var _go_button: Button
var _stop_button: Button
var _help: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story = load(STORY_PATH) as DialogueResource
	_build()
	_apply_switches()
	_balloon.advance_requested.connect(_sound.click)
	_balloon.advance_requested.connect(_on_advance_requested)
	_begin()


## A new match of this story: William, face down, everything explained.
static func make_setup(seed_value: int) -> DuelSetup:
	var setup: DuelSetup = DuelSetup.of(Duel.GameId.CRIBBAGE, seed_value)
	setup.opponent = Duel.Character.WILLIAM
	setup.rules.choose(CribbageGame.TARGET, TARGET)
	return setup


## What the story's lines are chosen from, for a test to read.
func story_state() -> Dictionary:
	return _state.duplicate()


## The two buttons, or null while they are not offered.
func go_button() -> Button:
	return _go_button if _panel.visible else null


func stop_button() -> Button:
	return _stop_button if _panel.visible and _stop_button.visible else null


#region The story


## From the first line, or from where a stored match was left.
func _begin() -> void:
	beat = Beat.INTRO
	_panel.hide()
	if stored.is_empty():
		_told = 0
		_note([0, 0] as Array[int])
		_say("intro")
		return
	var setup: DuelSetup = _read_stored()
	if setup == null:
		_forget()
		_note([0, 0] as Array[int])
		_say("unreadable")
		return
	_note(setup.mark.scores)
	_say("resumed")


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
	_balloon.show_text(CastNames.put_in(next.character), words, "", "", true)
	line_shown.emit(words)


func _on_advance_requested() -> void:
	if _line != null and stage == null:
		_say(_line.next_id)


func _on_cue_ended() -> void:
	match beat:
		Beat.INTRO:
			_open_table()
		Beat.BETWEEN:
			beat = Beat.CHOICE
			_offer("Play the next deal", "Put the board away")
		Beat.PUT_AWAY:
			beat = Beat.ENDED
			_offer("Take the board out again", "Leave" if embedded else "")
		Beat.ENDING:
			beat = Beat.ENDED
			_offer("Play for it again", "Leave" if embedded else "")


func _offer(go_on: String, stop: String) -> void:
	_go_button.text = go_on
	_stop_button.text = stop
	_stop_button.visible = not stop.is_empty()
	_panel.reset_size()
	_panel.show()
	_go_button.grab_focus()


func _on_go() -> void:
	if beat == Beat.CHOICE:
		_open_table()
	elif beat == Beat.ENDED:
		result = null
		_begin()


func _on_stop() -> void:
	if beat == Beat.CHOICE:
		_put_away()
	elif beat == Beat.ENDED:
		exit_requested.emit()


func _put_away() -> void:
	beat = Beat.PUT_AWAY
	_panel.hide()
	_say("put_away")


## The words need plain numbers and one moment, not the whole match.
func _note(scores: Array[int]) -> void:
	var mine: int = scores[Duel.Seat.LEARNER]
	var theirs: int = scores[Duel.Seat.OPPONENT]
	_state = {
		"target": str(TARGET),
		"learner_total": str(mine),
		"other_total": str(theirs),
		"lead": mine - theirs,
		"told": _told,
		"moment": "",
		"learner_deals": false,
		"result": "",
		"skunk": false,
		"close": absi(mine - theirs) <= CLOSE,
	}
	_board.show_scores(scores, 0.0)
	_feel(CharacterArt.Mood.CALM)


func _feel(mood: CharacterArt.Mood) -> void:
	_room.set_mood(CastNames.of(&"william"), mood)


#endregion

#region The table


func _open_table() -> void:
	var setup: DuelSetup = null
	if not stored.is_empty():
		setup = _read_stored()
		if setup == null:
			# It could be read a moment ago. Say so and start afresh.
			_begin()
			return
	else:
		setup = make_setup(match_seed if match_seed > 0 else randi_range(1, 999999999))
	for had: StringName in lessons:
		if not setup.introduced.has(had):
			setup.introduced.append(had)
	beat = Beat.TABLE
	_serial += 1
	_line = null
	_balloon.clear()
	_panel.hide()
	_sound.click()
	stage = DuelTables.make(setup)
	stage.hosted = true
	stage.aids = aids
	stage.muted = muted
	stage.reduced_motion = reduced_motion
	stage.fast = fast
	stage.deal_started.connect(_on_deal_started)
	stage.deal_counted.connect(_keep)
	stage.continue_requested.connect(_on_continue_requested)
	stage.exit_requested.connect(_on_exit_requested)
	stage.leave_note = DuelTables.kept_note.bind(stage)
	_show_room(false)
	add_child(stage)
	_let_it_snow_at_the_table()
	table_opened.emit(stage)


## The cues told so far belong to earlier deals, or to a run of this deal
## that was dealt again.
func _on_deal_started() -> void:
	_cues_before = stage.session.cues.size()
	_keep()


## The match goes into the host's own keeping as plain data.
func _keep() -> void:
	var later: DuelSetup = stage.session.to_resume()
	if later == null:
		return
	stored = {"match": later.to_data(), "told": _told}
	stored_changed.emit()


func _forget() -> void:
	stored = {}
	_told = 0
	stored_changed.emit()


## The learner has seen the count: back to the story, with a word on it.
func _on_continue_requested() -> void:
	if stage == null:
		return
	if stage.session.is_match_over():
		_end_match()
		return
	var later: DuelSetup = stage.session.to_resume()
	var moment: StringName = _moment()
	_told += 1
	_keep()
	_close_table()
	beat = Beat.BETWEEN
	_note(later.mark.scores)
	_state["moment"] = String(moment)
	if moment == &"big_hand_self":
		_feel(CharacterArt.Mood.PLEASED)
	elif moment != &"":
		_feel(CharacterArt.Mood.RUEFUL)
	_state["learner_deals"] = later.mark.dealer == Duel.Seat.LEARNER
	_say("between")


## Leaving in the middle of a deal: the match waits at the start of it. A
## match whose last point is made is over all the same.
func _on_exit_requested() -> void:
	if stage == null:
		return
	if stage.session.result() != null:
		_end_match()
		return
	_keep()
	_close_table()
	var kept: DuelSetup = _read_stored()
	_note(kept.mark.scores if kept != null else [0, 0] as Array[int])
	_put_away()


func _end_match() -> void:
	result = stage.session.result()
	_forget()
	_close_table()
	beat = Beat.ENDING
	_note(result.scores)
	var loser: int = result.scores[Duel.other(result.winner)]
	_state["result"] = "won" if result.learner_won() else "lost"
	_state["skunk"] = not CribbageGame.skunk_text(loser, TARGET).is_empty()
	_feel(CharacterArt.Mood.RUEFUL if result.learner_won() else CharacterArt.Mood.PLEASED)
	_say("ending")


## The best thing to mention of the deal just counted.
func _moment() -> StringName:
	var had: Array[StringName] = stage.session.cues.slice(_cues_before)
	for key: StringName in MOMENTS:
		if had.has(key):
			return key
	return &""


## The setup that goes on from the stored match, or null.
func _read_stored() -> DuelSetup:
	var kept: Variant = stored.get("match")
	var told: Variant = stored.get("told", 0)
	if not kept is Dictionary or not (told is int or told is float):
		return null
	var data: Dictionary = kept
	var setup: DuelSetup = DuelSetup.from_data(data)
	if setup == null or setup.mark == null or not _is_ours(setup):
		return null
	_told = maxi(0, int(str(told)))
	return setup


## A match somebody else stored is not this story's, however sound it is.
static func _is_ours(setup: DuelSetup) -> bool:
	return (
		setup.rules.game == Duel.GameId.CRIBBAGE
		and setup.rules.value(CribbageGame.TARGET) == TARGET
		and setup.opponent == Duel.Character.WILLIAM
	)


func _close_table() -> void:
	lessons = stage.session.introduced.duplicate()
	muted = stage.muted
	reduced_motion = stage.reduced_motion
	fast = stage.fast
	_apply_switches()
	remove_child(stage)
	stage.queue_free()
	stage = null
	_table_snow = null
	_show_room(true)


#endregion


func _process(_delta: float) -> void:
	if stage != null and _table_snow != null:
		_table_snow.set_process(not stage.reduced_motion)


func _let_it_snow_at_the_table() -> void:
	_table_snow = null
	if not snow.visible:
		return
	_table_snow = SnowFall.new(stage.room.window_at.grow(-9.0))
	_table_snow.held_at = snow.held_at
	stage.room.add_child(_table_snow)


func _show_room(value: bool) -> void:
	for each: Node in get_children():
		var item: CanvasItem = each as CanvasItem
		if item != null and item != _balloon and item != _panel:
			item.visible = value
	snow.set_process(value and not reduced_motion)


func _apply_switches() -> void:
	_sound.muted = muted
	_balloon.reduced_motion = reduced_motion
	_room.set_still(reduced_motion)
	snow.set_process(not reduced_motion)
	_help.text = ExampleStyle.controls(muted, reduced_motion)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if stage != null or key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_V:
			reduced_motion = not reduced_motion
		KEY_M:
			muted = not muted
		KEY_ESCAPE:
			if embedded:
				get_viewport().set_input_as_handled()
				exit_requested.emit()
			return
		_:
			return
	_apply_switches()
	get_viewport().set_input_as_handled()


func _build() -> void:
	_room = TableRoom.new(&"cribbage")
	_room.middle = Vector2(640.0, 700.0)
	_room.reach = Vector2(1000.0, 380.0)
	_room.lamp = Vector2(640.0, 460.0)
	_room.window_at = WINDOW
	_room.seat(CastNames.of(&"william"), Vector2(690.0, 214.0), 2.0)
	add_child(_room)
	add_child(_sound)
	var skin: TableSkin = TableSkin.worn()
	# Another look may bring a room without this window.
	snow.visible = skin.backdrop == null and not skin.open_room
	_room.add_child(snow)
	var title: Label = ExampleStyle.title("The last train", 44)
	title.position = Vector2(60.0, 32.0)
	add_child(title)
	var note: Label = ExampleStyle.label("A snowed-in evening and an old cribbage board.", 19)
	note.position = Vector2(62.0, 92.0)
	add_child(note)
	_help = ExampleStyle.label("", 16)
	_help.position = Vector2(62.0, 122.0)
	_help.add_theme_color_override("font_color", skin.text_muted)
	add_child(_help)
	_board.target = TARGET
	_board.position = Vector2(150.0, 178.0)
	_board.size = Vector2(230.0, 376.0)
	add_child(_board)
	add_child(_pack())
	_panel = PanelContainer.new()
	_panel.name = "Choice"
	_panel.add_theme_stylebox_override("panel", ExampleStyle.panel_box())
	_panel.position = PANEL_AT
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_panel.add_child(row)
	_go_button = _add_button(row, "GoOn", _on_go)
	_stop_button = _add_button(row, "Stop", _on_stop)
	_panel.hide()
	add_child(_panel)
	_balloon = BALLOON_SCENE.instantiate() as LessonBalloon
	add_child(_balloon)


## The cards, squared up beside the board. Backs only.
func _pack() -> DuelField:
	var pack: DuelField = DuelField.new()
	pack.still = true
	var spots: Array[DuelSpot] = []
	for index: int in range(4):
		var lies: DuelSpot = DuelSpot.back(
			"pack %d" % index, PACK_AT + Vector2(-2.0, -2.0) * index, 0.9
		)
		lies.note = "the pack"
		lies.turn = 0.12
		spots.append(lies)
	pack.ready.connect(pack.arrange.bind(spots, 0.0))
	return pack


func _add_button(row: HBoxContainer, key: String, action: Callable) -> Button:
	var made: Button = ExampleStyle.button("")
	made.name = key
	made.pressed.connect(_sound.click)
	made.pressed.connect(action)
	row.add_child(made)
	return made
