# SPDX-License-Identifier: MPL-2.0
class_name HandStage
extends Control
## A full hand of Hearts as a scene: a Simple Cards table, a strip of text
## and one [HandSession] between them. Three bots, a pass, thirteen tricks
## and the score, for one hand or a match.
##
## The scene only wires things up. The session owns the rules, the turn
## order and the score. The typed result arrives through
## [signal match_finished], whatever the length.
##
## Keys: R deals the current hand again, S skips to the learner's turn, F
## switches the pace, M mutes, V reduces motion and Esc asks to leave. A
## host or the menu listens to [signal exit_requested].

## The match ended. Emitted once per run of its last hand.
signal match_finished(result: MatchResult)
## The learner asked to leave the table.
signal exit_requested

const KEYS: Array[Key] = [KEY_V, KEY_M, KEY_F, KEY_S, KEY_R, KEY_ESCAPE]
const MOVING: Array[HandObservation.Phase] = [
	HandObservation.Phase.ANIMATING,
	HandObservation.Phase.COLLECTING,
	HandObservation.Phase.PASS_ANIMATING,
	HandObservation.Phase.BUSY,
]

## When false the stage waits for [method begin].
@export var autostart: bool = true

@export var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		if _board != null:
			_board.reduced_motion = value
			_hud.reduced_motion = value
			_update_help()

## The choices a new match is made from. The menu hands its own in.
var settings: PlaySettings = PlaySettings.new()

var muted: bool:
	get:
		return _board.sound.muted
	set(value):
		_board.sound.muted = value
		_update_help()

var fast: bool:
	get:
		return _board.fast
	set(value):
		_board.fast = value
		settings.fast = value
		_update_help()

var board: HandBoard:
	get:
		return _board

var hud: HandHud:
	get:
		return _hud

var lines: HandLinePresenter:
	get:
		return _lines

var session: HandSession:
	get:
		return _session

## The result of the last finished match, or null.
var result: MatchResult:
	get:
		return _result

## The setup of the match on the table, or null.
var setup: HandSetup:
	get:
		return _setup

var _board: HandBoard
var _hud: HandHud
var _table: HandTable
var _lines: HandLinePresenter
var _session: HandSession
var _setup: HandSetup
## The setup a host handed to [method begin], or null for a match made
## from [member settings].
var _host_setup: HandSetup
var _result: MatchResult
var _begins: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_table = HandTable.new(_board, _hud)
	_lines = HandLinePresenter.new(_hud)
	_session = HandSession.new(_table, _lines)
	_lines.line_shown.connect(_board.react)
	_lines.dismissed.connect(_on_dismissed)
	_hud.advance_pressed.connect(_board.sound.click)
	_hud.advance_pressed.connect(_on_advance_pressed)
	_hud.menu_pressed.connect(exit_requested.emit)
	_session.finished.connect(_on_session_finished)
	_board.fast = settings.fast
	_update_help()
	if autostart:
		begin()


func _exit_tree() -> void:
	if _session != null:
		_session.close()


## Starts a match. With no setup, one is made from [member settings]. When
## the report is not ok nothing was dealt, and a closed session starts
## nothing.
##
## The table describes the match it was given: the rules line and the facts
## are written from the setup and the rules snapshot the session accepted,
## not from [member settings]. "Play again" starts the same kind of match.
## A host's setup is played again as it is, so the same seed or deal comes
## back. A match made from the settings is made from them again: a typed
## seed deals the same hand and an empty one draws a new seed.
func begin(hand_setup: HandSetup = null) -> SetupReport:
	var chosen: HandSetup = hand_setup if hand_setup != null else settings.make_setup()
	var check: SetupReport = chosen.validate()
	if not check.is_ok():
		push_error("HandStage: the setup is not valid: %s" % str(check.issues))
		return check
	if is_closed():
		return check
	_begins += 1
	var mine: int = _begins
	_setup = chosen
	_host_setup = hand_setup
	_result = null
	# Written before the first card is shown, then again from the snapshot
	# the session itself accepted.
	_show_setup(chosen, check.rules)
	var report: SetupReport = _session.start(chosen)
	# A listener to a hook may have begun another match meanwhile.
	if mine == _begins and report.is_ok():
		_show_setup(chosen, report.rules)
	return report


## True once the session was closed. The stage then starts nothing more.
func is_closed() -> bool:
	return _session.observe().phase == HandObservation.Phase.CLOSED


## Deals the current hand again from its recorded deal.
func restart() -> void:
	_result = null
	_session.restart()


## Stops waiting: the bots' cards and the sweeps happen at once until the
## learner must act or the score is up.
func skip_to_turn() -> void:
	if MOVING.has(_session.observe().phase):
		_board.skipping = true


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if not KEYS.has(key.keycode):
		return
	# Handled first: leaving the table frees it, viewport and all.
	get_viewport().set_input_as_handled()
	match key.keycode:
		KEY_V:
			reduced_motion = not reduced_motion
		KEY_M:
			muted = not muted
		KEY_F:
			fast = not fast
		KEY_S:
			skip_to_turn()
		KEY_R:
			restart()
		KEY_ESCAPE:
			exit_requested.emit()


## A closed session leaves the table as it stood, with nothing running and
## nothing to press: no score button can start a match on it.
func _on_dismissed() -> void:
	if is_closed():
		_board.cancel_motion()
		_hud.hide_scores()


func _on_session_finished(match_result: MatchResult) -> void:
	_result = match_result
	match_finished.emit(match_result)


## The score of the last hand is answered by a new match of the same kind.
## Earlier hands are answered by the session dealing the next one.
func _on_advance_pressed() -> void:
	if _result != null and not is_closed():
		begin(_host_setup)


func _show_setup(shown: HandSetup, rules: HeartsRulesSnapshot) -> void:
	_hud.show_setup(shown, rules, PlaySettings.snapshot_line(rules, settings.catalog))


func _update_help() -> void:
	_hud.set_help(muted, reduced_motion, fast)


func _build() -> void:
	var felt: ColorRect = ColorRect.new()
	felt.color = ExampleStyle.FELT
	felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ExampleStyle.dress(felt)
	add_child(felt)
	var mat: Panel = Panel.new()
	mat.name = "TrickMat"
	mat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.0, 0.0, 0.0, 0.2)
	box.set_corner_radius_all(48)
	mat.add_theme_stylebox_override("panel", box)
	mat.position = Vector2(446.0, 134.0)
	mat.size = Vector2(388.0, 340.0)
	add_child(mat)
	_board = HandBoard.new()
	_board.name = "HandBoard"
	add_child(_board)
	_hud = HandHud.new()
	_hud.name = "HandHud"
	add_child(_hud)
	_board.reduced_motion = reduced_motion
	_hud.reduced_motion = reduced_motion
