# SPDX-License-Identifier: MPL-2.0
class_name MainMenu
extends Control
## The front door of the example project: play a hand under the chosen
## rules, read those rules, run the teaching trick or one of the two host
## stories, or change the settings.
##
## A hand is offered twice. "Play a normal hand" is the ordinary game with
## the other hands face down, and "Play with hands face up" shows every
## hand so the table can explain each play. The entry decides what is
## shown. Everything else comes from the settings and is the same for both.
##
## The menu owns one [PlaySettings] for the run and hands it to the table
## and to the chooser. A scene it opens is its child. Esc, or the scene's
## own request, frees that child and brings the menu back, so nothing of a
## table outlives its visit.

## A scene was opened as a child of the menu.
signal opened(scene: Node)
## The open scene was freed and the menu is back.
signal returned
## The learner wants to go back to where the menu was opened from. Only
## when it is [member embedded].
signal leave_requested
## [member stored_match] changed: a hand of a longer match was completed or
## its last one was played.
signal match_kept
signal match_finished(result: MatchResult)

const PLAY_SCENE: PackedScene = preload("res://examples/play/play.tscn")
const LESSON_SCENE: PackedScene = preload("res://examples/lesson/lesson.tscn")
const HOST_SCENE: PackedScene = preload("res://examples/host/host.tscn")
const HOST_HAND_SCENE: PackedScene = preload("res://examples/host/host_hand.tscn")
const FAN: Array[String] = ["TH", "JH", "QS", "KH", "AH"]
const NORMAL_HINT: String = "The other hands are face down, as at a real table."
const OPEN_HINT: String = "Every hand is shown, so each play is explained."
## The entries that start a hand. Both are refused while the rules cannot
## be played.
const HINT_HEIGHT: float = 20.0
const PLAY_KEYS: Array[StringName] = [&"play", &"play_open"]

## What the pause at a table says about leaving it.
const KEPT_NOTE: String = "If you leave, the hands you have finished are kept. You go on from there."
const LOST_NOTE: String = "If you leave, this hand is not kept."

var settings: PlaySettings = PlaySettings.new()
## True when the front door opened this menu: the last entry and Esc go
## back there. On its own the last entry quits.
var embedded: bool = false
## The sound and motion switches, taken along to whatever is opened. Set
## before the menu enters the tree and read back when it closes.
var muted: bool = false
var reduced_motion: bool = false
## What every table opened from here shows to help.
var aids: TableAids = TableAids.new()
## A match to go on with, or null. Whoever opens the menu keeps it between
## visits.
var stored_match: HandBoundary
## The scene that is open, or null while the menu itself is up.
var current: Node

var _panel: Control
var _buttons: Dictionary[StringName, Button] = {}
var _hints: Dictionary[StringName, Label] = {}
var _summary: Label
var _column: VBoxContainer
var _hint: Label
## Behind the entries, so they read on any part of the room.
var _shade: Panel
## The match of the open table whose end was reported.
var _counted: int = 0
var _edge: EdgeLight = EdgeLight.new()
var _sound: TableSound = TableSound.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_sound.muted = muted
	add_child(_sound)
	_edge.z_index = 10
	add_child(_edge)
	get_viewport().gui_focus_changed.connect(_on_focus)
	_refresh()
	_focus_first()


#region Opening and closing


## The ordinary game: the other hands are face down.
func open_normal_hand() -> void:
	open_play(Hearts.Visibility.CONCEALED)


## Every hand face up, so the table can explain each play.
func open_face_up_hand() -> void:
	open_play(Hearts.Visibility.OPEN)


## Starts a hand under the chosen settings with the other hands shown as
## asked. What is shown is the entry's choice, so it is set here each time
## and nothing of the last table decides it.
func open_play(visibility: Hearts.Visibility) -> void:
	if current != null or not settings.issue_texts().is_empty():
		return
	settings.visibility = visibility
	var stage: HandStage = PLAY_SCENE.instantiate() as HandStage
	stage.settings = settings
	stage.aids = aids
	stage.reduced_motion = reduced_motion
	stage.autostart = false
	stage.exit_requested.connect(close_current)
	_open(stage)


## Goes on with the stored match at its next hand, with its own rules.
func open_stored_match() -> void:
	if current != null or stored_match == null:
		return
	var stage: HandStage = PLAY_SCENE.instantiate() as HandStage
	stage.settings = settings
	stage.aids = aids
	stage.reduced_motion = reduced_motion
	stage.autostart = false
	stage.exit_requested.connect(close_current)
	_open(stage, stored_match)


## A completed hand of a match that goes on is kept. The last hand of the
## kept match takes it away, and a single hand beside it does not.
func _keep(mark: HandBoundary) -> void:
	if not mark.match_over:
		stored_match = mark
	elif stored_match != null and stored_match.seed_value == mark.seed_value:
		stored_match = null
	if current is HandStage:
		(current as HandStage).leave_note = LOST_NOTE if mark.match_over else KEPT_NOTE
	match_kept.emit()


## Dealing the last hand again ends the match a second time. It is one match
## all the same, so it is reported once.
func _on_match_finished(result: MatchResult, table: HandStage) -> void:
	if table.match_number == _counted:
		return
	_counted = table.match_number
	match_finished.emit(result)


func open_lesson() -> void:
	var stage: LessonStage = LESSON_SCENE.instantiate() as LessonStage
	stage.reduced_motion = reduced_motion
	stage.autostart = false
	_open(stage)


func open_host() -> void:
	var story: HostStory = HOST_SCENE.instantiate() as HostStory
	story.reduced_motion = reduced_motion
	story.muted = muted
	_open(story)


## The second host story: a whole hand between two story beats.
func open_host_hand() -> void:
	var story: HostHandStory = HOST_HAND_SCENE.instantiate() as HostHandStory
	story.reduced_motion = reduced_motion
	story.muted = muted
	story.aids = aids
	_open(story)


## The rules as the chosen settings make them, each with its example.
func open_rules() -> void:
	var screen: RulesScreen = RulesScreen.new()
	screen.name = "Rules"
	screen.entries = settings.rules_reference()
	screen.subtitle = "The rules as chosen in the settings. Up and Down choose a rule."
	screen.back_requested.connect(close_current)
	_open(screen)


func open_settings() -> void:
	var screen: SettingsScreen = SettingsScreen.new()
	screen.name = "Settings"
	screen.settings = settings
	screen.back_requested.connect(close_current)
	screen.start_requested.connect(_on_start_requested)
	_open(screen)


## Frees the open scene and shows the menu again.
func close_current() -> void:
	if current == null:
		return
	var stage: HandStage = current as HandStage
	var lesson: LessonStage = current as LessonStage
	if stage != null:
		muted = stage.muted
		reduced_motion = stage.reduced_motion
	elif lesson != null:
		muted = lesson.muted
		reduced_motion = lesson.reduced_motion
	elif current is HostStory:
		var host: HostStory = current as HostStory
		muted = host.stage.muted if host.stage != null else host.muted
		reduced_motion = host.stage.reduced_motion if host.stage != null else host.reduced_motion
	elif current is HostHandStory:
		var story: HostHandStory = current as HostHandStory
		muted = story.stage.muted if story.stage != null else story.muted
		reduced_motion = story.stage.reduced_motion if story.stage != null else story.reduced_motion
	_sound.muted = muted
	_edge.clear()
	remove_child(current)
	current.queue_free()
	current = null
	_counted = 0
	_hint.hide()
	_panel.show()
	_refresh()
	_focus_first()
	returned.emit()


#endregion


func button(key: StringName) -> Button:
	return _buttons.get(key)


## The line under an entry that says what it starts, or nothing.
func hint_text(key: StringName) -> String:
	var hint: Label = _hints.get(key)
	return hint.text if hint != null else ""


func hint_label(key: StringName) -> Label:
	return _hints.get(key)


func summary_text() -> String:
	return _summary.text


func _on_focus(control: Control) -> void:
	if current != null and not (current is RulesScreen or current is SettingsScreen):
		return
	if reduced_motion or settings.fast or not is_ancestor_of(control):
		return
	var box: Rect2 = control.get_global_rect().grow(-4.0)
	_edge.flash([box], 0.21, TableSkin.worn().focus)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if current == null or current is RulesScreen or current is SettingsScreen:
		if key.keycode == KEY_M:
			muted = not muted
			_sound.muted = muted
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_V:
			reduced_motion = not reduced_motion
			_edge.clear()
			get_viewport().set_input_as_handled()
	if current != null and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close_current()
	elif embedded and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		leave_requested.emit()


func _open(scene: Node, mark: HandBoundary = null) -> void:
	if current != null:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	_edge.clear()
	_panel.hide()
	current = scene
	add_child(scene)
	# Apply mute before the first deal and have the hand ready for opened.
	if scene is HandStage:
		var table: HandStage = scene as HandStage
		table.muted = muted
		table.session.hand_completed.connect(_keep)
		table.leave_note = KEPT_NOTE if mark != null else LOST_NOTE
		table.match_finished.connect(_on_match_finished.bind(table))
		if mark != null:
			table.resume(mark)
		else:
			table.begin()
	elif scene is LessonStage:
		var lesson: LessonStage = scene as LessonStage
		lesson.muted = muted
		lesson.begin()
	if scene is RulesScreen or scene is SettingsScreen:
		_sound.click()
		if not reduced_motion and not settings.fast:
			_edge.flash([Rect2(32, 0, 1216, 54)], 0.25)
	else:
		_sound.stop()
	# The lesson and the host story are shown as they are. The way back is
	# written in a corner they leave empty.
	_hint.visible = scene is LessonStage or scene is HostStory or scene is HostHandStory
	move_child(_hint, -1)
	opened.emit(scene)


func _on_start_requested(visibility: Hearts.Visibility) -> void:
	close_current()
	open_play(visibility)


func _focus_first() -> void:
	_buttons[&"continue" if stored_match != null else &"play"].grab_focus()


func _refresh() -> void:
	var waiting: Button = _buttons[&"continue"]
	waiting.visible = stored_match != null
	# The extra entry takes the room of the line under the title.
	_column.position.y = 120.0 if stored_match != null else 158.0
	_shade.position = Vector2(100.0, _column.position.y - 12.0)
	_shade.size = Vector2(420.0, 600.0 - _shade.position.y)
	if stored_match != null:
		waiting.text = (
			"Continue with hand %d, on %s"
			% [
				stored_match.next_hand_number,
				HeartsRuleText.points_text(stored_match.totals[Hearts.Seat.LEARNER])
			]
		)
	var problems: PackedStringArray = settings.issue_texts()
	for key: StringName in PLAY_KEYS:
		_buttons[key].disabled = not problems.is_empty()
	if problems.is_empty():
		_summary.text = "%s\n%s" % [settings.rules_line(), settings.session_line()]
	else:
		_summary.text = "Cannot play these rules:\n%s" % "\n".join(problems)


func _build() -> void:
	_panel = Control.new()
	_panel.name = "MenuPanel"
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	var room: TableRoom = TableRoom.new(&"hearts")
	room.middle = Vector2(700.0, 760.0)
	room.reach = Vector2(980.0, 540.0)
	room.lamp = Vector2(890.0, 380.0)
	room.window_at = Rect2(560.0, 40.0, 132.0, 118.0)
	room.seat(CastNames.of(&"james"), Vector2(790.0, 164.0), 2.0)
	room.seat(CastNames.of(&"william"), Vector2(950.0, 176.0), 2.0)
	room.seat(CastNames.of(&"emily"), Vector2(1110.0, 200.0), 2.0)
	room.set_still(true)
	_panel.add_child(room)
	var title: Label = ExampleStyle.title("Hearts" if embedded else "DealTales", 60)
	title.position = Vector2(118.0, 36.0)
	_panel.add_child(title)
	var about: Label = ExampleStyle.label("Hearts, taught at the table. An example project.", 20)
	about.visible = not embedded
	about.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	about.position = Vector2(122.0, 110.0)
	_panel.add_child(about)
	var column: VBoxContainer = VBoxContainer.new()
	column.position = Vector2(120.0, 158.0)
	column.custom_minimum_size = Vector2(380.0, 0.0)
	column.add_theme_constant_override("separation", 6)
	_shade = Panel.new()
	var shade: Panel = _shade
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink: StyleBoxFlat = StyleBoxFlat.new()
	ink.bg_color = Color(TableSkin.worn().ink_panel, 0.72)
	ink.set_corner_radius_all(18)
	shade.add_theme_stylebox_override("panel", ink)
	_panel.add_child(shade)
	_panel.add_child(column)
	_column = column
	_add_button(column, &"continue", "", open_stored_match)
	_add_button(column, &"play", "Play a normal hand", open_normal_hand)
	_add_hint(column, &"play", NORMAL_HINT)
	_add_button(column, &"play_open", "Play with hands face up", open_face_up_hand)
	_add_hint(column, &"play_open", OPEN_HINT)
	_add_button(column, &"lesson", "Learn with one trick (two minutes)", open_lesson)
	_add_button(column, &"host", "Story: one trick", open_host)
	_add_button(column, &"host_hand", "Story: two hands", open_host_hand)
	_add_button(column, &"rules", "How to play", open_rules)
	_add_button(
		# The first screen has settings of its own for all the games.
		column,
		&"settings",
		"Hearts settings" if embedded else "Settings",
		open_settings
	)
	_add_button(column, &"quit", "All games" if embedded else "Quit", _quit)
	_summary = ExampleStyle.label("", 17)
	_summary.name = "Summary"
	_summary.position = Vector2(120.0, 596.0)
	_summary.size = Vector2(1040.0, 84.0)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_summary)
	var keys: Label = ExampleStyle.label(
		"Up and Down choose. Enter opens. Esc returns to this menu.", 15
	)
	keys.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	keys.position = Vector2(120.0, 686.0)
	_panel.add_child(keys)
	_build_fan()
	_hint = ExampleStyle.label("Esc  Menu", 15)
	_hint.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	_hint.position = Vector2(14.0, 694.0)
	_hint.hide()
	add_child(_hint)


func _add_button(column: VBoxContainer, key: StringName, text: String, action: Callable) -> void:
	var made: Button = ExampleStyle.button(text, 20)
	made.name = "Menu_%s" % key
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state: String in ["normal", "hover", "pressed"]:
		var box: StyleBoxFlat = made.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		box.content_margin_top = 7
		box.content_margin_bottom = 7
		made.add_theme_stylebox_override(state, box)
	made.pressed.connect(action)
	column.add_child(made)
	_buttons[key] = made


## One line under an entry saying what it starts. It is read out with the
## entry too. The holder keeps a long line from widening the column.
func _add_hint(column: VBoxContainer, key: StringName, text: String) -> void:
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(0.0, HINT_HEIGHT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint: Label = ExampleStyle.label(text, 15)
	hint.name = "Hint_%s" % key
	hint.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	hint.position = Vector2(6.0, -3.0)
	holder.add_child(hint)
	column.add_child(holder)
	_hints[key] = hint
	_buttons[key].accessibility_description = text


## Five face-up cards fanned beside the buttons. Decoration only.
func _build_fan() -> void:
	for index: int in range(FAN.size()):
		var face: LessonCardFace = LessonCardFace.new()
		face.card_resource = LessonCardData.new().show_card(
			PlayingCard.from_id(StringName(FAN[index]))
		)
		face.card_size = Vector2i(96, 134)
		face.still = true
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.pivot_offset = Vector2(48.0, 300.0)
		face.scale = Vector2.ONE * 1.25
		face.position = Vector2(866.0, 330.0)
		face.rotation = deg_to_rad(-28.0 + 14.0 * index)
		_panel.add_child(face)


func _quit() -> void:
	if embedded:
		leave_requested.emit()
	else:
		get_tree().quit()
