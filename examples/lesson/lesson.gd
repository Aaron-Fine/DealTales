# SPDX-License-Identifier: MPL-2.0
class_name LessonStage
extends Control
## The first Hearts lesson as a scene: a Simple Cards table, a balloon and
## one [LessonSession] between them.
##
## Run it alone with `just play`, or let a host add it as a child. The scene
## only wires things up and shows the result. The session owns the rules,
## the turn order and the score.
##
## Alone, the result panel offers the other club and R restarts at any time. A
## host sets [member hosted] before adding the scene, calls [method begin]
## and waits for [signal completed], which carries the one typed result.

## A run ended. Emitted once per run, also after a restart.
signal run_finished(result: LessonResult)
## Hosted only: the learner chose to go on. The host may now free the stage.
signal completed(result: LessonResult)

const BALLOON_SCENE: PackedScene = preload("res://examples/shared/balloon/lesson_balloon.tscn")
## The goal reminder sits in the top right corner, clear of the title, the
## key hints and William's hand.
const GOAL_LEFT: float = 836.0
const GOAL_WIDTH: float = 420.0

## True when a host story runs the lesson. The stage then waits for
## [method begin], offers "Continue" instead of the other club and does not
## restart.
@export var hosted: bool = false
## When false the stage waits for [method begin] even if it is not hosted.
@export var autostart: bool = true

@export var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		if _board != null:
			_board.reduced_motion = value
			_balloon.reduced_motion = value
			_update_help()

var muted: bool:
	get:
		return _board.sound.muted
	set(value):
		_board.sound.muted = value
		_update_help()

var board: TableBoard:
	get:
		return _board

var balloon: LessonBalloon:
	get:
		return _balloon

var session: LessonSession:
	get:
		return _session

var _help: Label
var _board: TableBoard
var _balloon: LessonBalloon
var _table: SimpleCardsTable
var _lines: BalloonLinePresenter
var _session: LessonSession
var _result: LessonResult
var _start_scores: Array[int] = []
var _goal: Label
var _result_panel: PanelContainer
var _result_title: Label
var _result_body: Label
var _result_scores: Label
var _result_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_table = SimpleCardsTable.new(_board)
	_lines = BalloonLinePresenter.new(_balloon)
	_session = LessonSession.new(_table, _lines)
	_lines.line_shown.connect(_board.react)
	_lines.dismissed.connect(_on_dismissed)
	_balloon.advance_requested.connect(_board.sound.click)
	_session.finished.connect(_on_session_finished)
	if autostart and not hosted:
		begin()


func _on_dismissed() -> void:
	if _session.observe().phase == LessonObservation.Phase.CLOSED:
		_board.cancel_motion()
		_balloon.reset_transition()


func _update_help() -> void:
	_help.text = (
		("" if hosted else "R  Restart     ·     ") + ExampleStyle.controls(muted, reduced_motion)
	)


func _exit_tree() -> void:
	if _session != null:
		_session.close()


## Starts the lesson from a fixture. The default is the scenario resource
## the headless tests load, [constant HeartsFixture.LAST_CLUB_PATH].
func begin(fixture: HeartsFixture = null) -> SetupReport:
	var chosen: HeartsFixture = fixture
	if chosen == null:
		chosen = load(HeartsFixture.LAST_CLUB_PATH) as HeartsFixture
	_hide_result()
	var report: SetupReport = _session.start(chosen)
	if report.is_ok():
		_start_scores = report.initial_state.scores()
		# The goal stays in view for the whole lesson, in the rules' words
		# and with the values of the rules in play.
		_goal.text = HeartsRuleText.goal_reminder(
			report.rules.heart_points, report.rules.queen_of_spades_points
		)
	else:
		push_error("LessonStage: the fixture is not valid: %s" % str(report.errors))
	return report


## Starts again from the same position. Does nothing for a hosted lesson.
func restart() -> void:
	if hosted:
		return
	_hide_result()
	_session.restart()


## The reminder of the objective that stays on the table.
func goal_text() -> String:
	return _goal.text if _goal.visible else ""


func result_text() -> String:
	if not _result_panel.visible:
		return ""
	return "%s\n%s\n%s" % [_result_title.text, _result_body.text, _result_scores.text]


func is_result_shown() -> bool:
	return _result_panel.visible


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_V:
		reduced_motion = not reduced_motion
	elif key.keycode == KEY_M:
		muted = not muted
	elif key.keycode == KEY_R and not hosted:
		restart()
	else:
		return
	get_viewport().set_input_as_handled()


func _on_session_finished(result: LessonResult) -> void:
	_balloon.reset_transition()
	_result = result
	_show_result(result)
	run_finished.emit(result)


func _on_result_button_pressed() -> void:
	if not hosted:
		restart()
		return
	var result: LessonResult = _result
	_hide_result()
	completed.emit(result)


func _show_result(result: LessonResult) -> void:
	var trick: TrickResult = result.trick
	var taker: String = TableBoard.SEAT_NAMES[trick.winner]
	var verb: String = "take" if Hearts.is_learner(trick.winner) else "takes"
	_result_title.text = "%s %s the trick" % [taker, verb]
	if result.queen_taken:
		_result_title.text += " and the queen of spades"
	_result_body.text = HeartsRuleText.trick_summary(trick)
	var parts: PackedStringArray = PackedStringArray()
	var totals: Array[int] = []
	for seat: Hearts.Seat in Hearts.seats():
		var delta: int = result.score_delta(seat)
		parts.append("%s %s" % [TableBoard.SEAT_NAMES[seat], "+%d" % delta if delta > 0 else "0"])
		totals.append((_start_scores[seat] if seat < _start_scores.size() else 0) + delta)
	_result_scores.text = "This trick:  %s" % "   ".join(parts)
	_board.show_scores(totals)
	if not hosted:
		for play: TrickPlay in trick.plays:
			if Hearts.is_learner(play.seat):
				var other: String = "king" if play.card.id == &"5C" else "five"
				_result_button.text = "Try the %s of clubs (Enter)" % other
	_result_panel.show()
	_result_button.grab_focus()


func _hide_result() -> void:
	if _result_button.has_focus():
		_result_button.release_focus()
	_result_panel.hide()
	_result = null


func _build() -> void:
	var felt: ColorRect = ColorRect.new()
	felt.color = ExampleStyle.FELT
	felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ExampleStyle.dress(felt)
	add_child(felt)
	var title: Label = ExampleStyle.label("Hearts: one trick, every hand face up", 22, true)
	title.position = Vector2(24.0, 16.0)
	add_child(title)
	_help = ExampleStyle.label("", 16)
	_help.add_theme_color_override("font_color", ExampleStyle.TEXT_MUTED)
	_help.position = Vector2(24.0, 46.0)
	add_child(_help)
	_goal = ExampleStyle.label("", 18, true)
	_goal.name = "GoalReminder"
	_goal.add_theme_color_override("font_color", ExampleStyle.ACCENT)
	_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.position = Vector2(GOAL_LEFT, 14.0)
	_goal.size = Vector2(GOAL_WIDTH, 0.0)
	add_child(_goal)
	_board = TableBoard.new()
	_board.name = "TableBoard"
	add_child(_board)
	_balloon = BALLOON_SCENE.instantiate() as LessonBalloon
	add_child(_balloon)
	_board.reduced_motion = reduced_motion
	_balloon.reduced_motion = reduced_motion
	_update_help()
	_build_result_panel()


func _build_result_panel() -> void:
	# The result takes the balloon's place, so the whole table stays in view.
	_result_panel = PanelContainer.new()
	_result_panel.name = "ResultPanel"
	_result_panel.add_theme_stylebox_override("panel", ExampleStyle.panel_box())
	_result_panel.position = _balloon.position
	_result_panel.custom_minimum_size = _balloon.custom_minimum_size
	_result_panel.size = _balloon.custom_minimum_size
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_result_panel.add_child(row)
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	row.add_child(column)
	_result_title = ExampleStyle.label("", 24, true)
	_result_title.add_theme_color_override("font_color", ExampleStyle.ACCENT)
	column.add_child(_result_title)
	_result_body = ExampleStyle.label("", 19)
	_result_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_result_body)
	_result_scores = ExampleStyle.label("", 19, true)
	column.add_child(_result_scores)
	var button_text: String = "Continue (Enter)" if hosted else ""
	_result_button = ExampleStyle.button(button_text)
	_result_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_result_button.pressed.connect(_on_result_button_pressed)
	row.add_child(_result_button)
	_result_panel.hide()
	add_child(_result_panel)
