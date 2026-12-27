# SPDX-License-Identifier: MPL-2.0
class_name StoryTable
extends Control
## Mount under a novel's UI. The novel owns the text, branches and save slot.
## Each call plays one hand or deal. All return signals run after detaching the table.

signal moment(key: StringName)
signal checkpoint(data: Dictionary)
signal between(scores: Array[int], data: Dictionary)
signal ended(outcome: Outcome, scores: Array[int])
signal left(data: Dictionary)

enum Outcome { WON, LOST, TIED }
const PLAY: PackedScene = preload("res://examples/play/play.tscn")

const DESIGN_SIZE: Vector2 = Vector2(1280, 720)

var aids: TableAids = TableAids.new()
var fast: bool = false
var muted: bool = false
var reduced_motion: bool = false
var table: Control
var _surface: Control = Control.new()
var _prior_focus: Control
var _id: StringName
var _saved: Dictionary = {}
var _hearts: HandStage
var _duel: DuelStage


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	_surface.size = DESIGN_SIZE
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_surface)
	resized.connect(_fit)
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()
	_fit()


func _fit() -> void:
	var ratio: Vector2 = size / DESIGN_SIZE
	_surface.scale = Vector2.ONE * maxf(0.001, minf(ratio.x, ratio.y))
	_surface.position = (size - DESIGN_SIZE * _surface.scale) * 0.5


func _sync_visibility() -> void:
	_surface.process_mode = PROCESS_MODE_INHERIT if is_visible_in_tree() else PROCESS_MODE_DISABLED


func _mount() -> void:
	_prior_focus = get_viewport().gui_get_focus_owner()
	if _prior_focus != null:
		_prior_focus.release_focus()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_surface.add_child(table)


func start_hearts(story: StringName, setup: HandSetup) -> bool:
	if not _available(story) or setup == null or not setup.validate().is_ok():
		return false
	_id = story
	_saved = {}
	if setup.resume_from != null:
		_pack(&"hearts", setup.resume_from.to_data())
	_hearts = PLAY.instantiate() as HandStage
	_hearts.autostart = false
	_hearts.hosted = true
	_hearts.aids = aids
	_hearts.reduced_motion = reduced_motion
	_hearts.exit_requested.connect(_leave)
	_hearts.continue_requested.connect(_complete_hearts)
	_hearts.leave_note = "Leaving returns to the story. Only completed hands are kept."
	table = _hearts
	_mount()
	_hearts.muted = muted
	_hearts.settings.fast = fast
	_hearts.session.hand_completed.connect(_hand)
	_hearts.session.cues_released.connect(_cues)
	if not _hearts.begin(setup).is_ok():
		_detach()
		return false
	return true


func start_duel(story: StringName, setup: DuelSetup) -> bool:
	if not _available(story) or setup == null or setup.rules == null:
		return false
	var copy: DuelSetup = DuelSetup.from_data(setup.to_data())
	if copy == null:
		return false
	copy.opponent_profile = setup.opponent_profile
	_id = story
	_pack(Duel.GAME_KEYS[copy.rules.game], copy.to_data())
	_duel = DuelTables.make(copy)
	_duel.hosted = true
	_duel.aids = aids
	_duel.muted = muted
	_duel.fast = fast
	_duel.reduced_motion = reduced_motion
	_duel.deal_started.connect(_save_deal)
	_duel.deal_counted.connect(_save_deal)
	_duel.public_moment.connect(moment.emit)
	_duel.continue_requested.connect(_next)
	_duel.exit_requested.connect(_leave)
	_duel.leave_note = DuelTables.kept_note.bind(_duel)
	table = _duel
	_mount()
	return true


## Pass a separate id for each encounter. A custom character profile is host code.
func resume(story: StringName, data: Dictionary, profile: DuelProfile = null) -> bool:
	if data.get("version") != 1 or data.get("story") != String(story):
		return false
	var raw: Variant = WholeNumbers.unpack(data.get("match"))
	if not raw is Dictionary:
		return false
	var values: Dictionary = raw
	if data.get("game") == "hearts":
		var mark: HandBoundary = HandBoundary.from_data(values)
		if not mark.problems.is_empty() or mark.match_over:
			return false
		return start_hearts(story, HandSetup.resuming(mark))
	var setup: DuelSetup = DuelSetup.from_data(values)
	if (
		setup == null
		or data.get("game") != String(Duel.GAME_KEYS[setup.rules.game])
		or (profile != null and profile.game != setup.rules.game)
	):
		return false
	setup.opponent_profile = profile
	return start_duel(story, setup)


func _available(story: StringName) -> bool:
	return is_inside_tree() and table == null and story != &""


func _pack(game: StringName, data: Dictionary) -> void:
	_saved = {
		"version": 1, "story": String(_id), "game": String(game), "match": WholeNumbers.pack(data)
	}


func _cues(beat: CueBeat) -> void:
	for cue: NarrativeCue in beat.fresh:
		moment.emit(cue.kind)


func _hand(mark: HandBoundary) -> void:
	if mark.match_over:
		return
	_pack(&"hearts", mark.to_data())
	_detach()
	between.emit(mark.totals.duplicate(), _saved.duplicate(true))


func _save_deal() -> void:
	var later: DuelSetup = _duel.session.to_resume()
	if later != null:
		_pack(Duel.GAME_KEYS[later.rules.game], later.to_data())
		checkpoint.emit(_saved.duplicate(true))


func _next() -> void:
	var result: DuelResult = _duel.session.result()
	if result == null:
		var scores: Array[int] = _duel.session.scores().duplicate()
		_detach()
		between.emit(scores, _saved.duplicate(true))
		return
	_detach()
	ended.emit(Outcome.WON if result.learner_won() else Outcome.LOST, result.scores.duplicate())


func _complete_hearts() -> void:
	var result: MatchResult = _hearts.result
	if result == null:
		return
	var outcome: Outcome = Outcome.LOST
	if result.winners.has(Hearts.Seat.LEARNER):
		outcome = Outcome.TIED if result.is_tie else Outcome.WON
	_detach()
	ended.emit(outcome, result.totals.duplicate())


func _leave() -> void:
	if _duel != null:
		if _duel.session.result() != null:
			_next()
			return
		_save_deal()
	elif _hearts.result != null:
		_complete_hearts()
		return
	_detach()
	left.emit(_saved.duplicate(true))


func _detach() -> void:
	if _duel != null:
		muted = _duel.muted
		fast = _duel.fast
		reduced_motion = _duel.reduced_motion
	else:
		muted = _hearts.muted
		fast = _hearts.fast
		reduced_motion = _hearts.reduced_motion
	table.hide()
	_surface.remove_child(table)
	table.queue_free()
	table = null
	_duel = null
	_hearts = null
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var prior: Control = _prior_focus if is_instance_valid(_prior_focus) else null
	_prior_focus = null
	if is_instance_valid(prior) and prior.is_visible_in_tree() and prior.focus_mode != FOCUS_NONE:
		prior.grab_focus()
