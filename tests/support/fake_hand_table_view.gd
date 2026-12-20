# SPDX-License-Identifier: MPL-2.0
class_name FakeHandTableView
extends HandTableView
## A full-hand table with no scene. Records everything the session sends
## and lets a test answer by hand.

var calls: Array[String] = []
var shown: Array[TableSnapshot] = []
var highlights: Array[PlayingCard] = []
var input_enabled: bool = false
var input_step_id: int = -1
var options: Array[RuleResult] = []
var enable_count: int = 0
var animations: Array[TrickPlay] = []
var animation_step_id: int = -1
var pass_request: PassRequest
var pass_step_id: int = -1
var pass_views: Array[PassView] = []
var pass_animation_step_id: int = -1
var collected: Array[TrickResult] = []
var collect_step_id: int = -1
var boards: Array[ScoreBoard] = []
## When true, every animation reports completion before the call returns.
var answers_at_once: bool = false
## One-shot callbacks keyed by method name. Each runs inside that method the
## next time the session calls it, then is removed.
var hooks: Dictionary[String, Callable] = {}
## Every card the session sent, with the number of plays animated before
## it. A leak test reads this.
## Set by the harness: every call and its whole payload is written here.
var audience_log: AudienceLog
var sent_cards: Array[PlayingCard] = []
var sent_after_plays: Array[int] = []
var sent_by: Array[String] = []


func show_table(view: TableSnapshot) -> void:
	_log("show_table", [view])
	shown.append(view)
	highlights.clear()
	_note_view("show_table", view)
	_call("show_table")


func raise_highlights(cards: Array[PlayingCard]) -> void:
	_log("raise_highlights", [cards])
	highlights = cards.duplicate()
	_note("raise_highlights", cards)
	_call("raise_highlights")


func clear_highlights() -> void:
	_log("clear_highlights", [])
	highlights.clear()
	_call("clear_highlights")


func enable_input(step_id: int, card_options: Array[RuleResult]) -> void:
	_log("enable_input", [step_id, card_options])
	input_enabled = true
	input_step_id = step_id
	options = card_options.duplicate()
	enable_count += 1
	for option: RuleResult in card_options:
		var mentioned: Array[PlayingCard] = [option.card]
		mentioned.append_array(option.relevant_cards)
		_note("enable_input", mentioned)
	_call("enable_input")


func lock_input() -> void:
	_log("lock_input", [])
	input_enabled = false
	_call("lock_input")


func animate_play(step_id: int, play: TrickPlay) -> void:
	_log("animate_play", [step_id, play])
	animations.append(play)
	animation_step_id = step_id
	_call("animate_play")
	if answers_at_once:
		report_play_animated(step_id)


func clear_trick() -> void:
	_log("clear_trick", [])
	_call("clear_trick")


func enable_pass_input(step_id: int, request: PassRequest) -> void:
	_log("enable_pass_input", [step_id, request])
	input_enabled = true
	pass_step_id = step_id
	pass_request = request
	_note("enable_pass_input", request.cards)
	_call("enable_pass_input")


func animate_pass(step_id: int, view: PassView) -> void:
	_log("animate_pass", [step_id, view])
	pass_views.append(view)
	pass_animation_step_id = step_id
	for seat: Hearts.Seat in Hearts.seats():
		_note("animate_pass", view.given(seat))
		_note("animate_pass", view.received(seat))
	_note_view("animate_pass", view.after)
	_call("animate_pass")
	if answers_at_once:
		report_pass_animated(step_id)


func collect_trick(step_id: int, trick: TrickResult, view: TableSnapshot) -> void:
	_log("collect_trick", [step_id, trick, view])
	collected.append(trick)
	collect_step_id = step_id
	_note_view("collect_trick", view)
	_call("collect_trick")
	if answers_at_once:
		report_trick_collected(step_id)


func show_scores(board: ScoreBoard) -> void:
	_log("show_scores", [board])
	boards.append(board)
	_call("show_scores")


## The learner picks a card. Uses the step the table was last enabled for.
func choose(card_id: String) -> void:
	report_card_chosen(input_step_id, StringName(card_id))


## The learner offers a pass, as space-separated card IDs.
func choose_pass(card_ids: String) -> void:
	var ids: Array[StringName] = []
	for card_id: String in card_ids.split(" ", false):
		ids.append(StringName(card_id))
	report_pass_chosen(pass_step_id, ids)


func finish_animation() -> void:
	report_play_animated(animation_step_id)


func finish_pass() -> void:
	report_pass_animated(pass_animation_step_id)


func finish_collect() -> void:
	report_trick_collected(collect_step_id)


func legal_ids() -> Array[String]:
	var found: Array[String] = []
	for option: RuleResult in options:
		if option.allowed:
			found.append(String(option.card.id))
	return found


func count(method_name: String) -> int:
	return calls.count(method_name)


func _log(method_name: String, payload: Array[Variant]) -> void:
	if audience_log != null:
		audience_log.note("table." + method_name, payload)


func _call(method_name: String) -> void:
	calls.append(method_name)
	if hooks.has(method_name):
		var hook: Callable = hooks[method_name]
		hooks.erase(method_name)
		hook.call()


func _note(source: String, cards: Array[PlayingCard]) -> void:
	for card: PlayingCard in cards:
		sent_cards.append(card)
		sent_after_plays.append(animations.size())
		sent_by.append(source)


func _note_view(source: String, view: TableSnapshot) -> void:
	for seat_view: TableSeatView in view.seats:
		_note(source, seat_view.cards)
	var trick_cards: Array[PlayingCard] = []
	for play: TrickPlay in view.trick:
		trick_cards.append(play.card)
	_note(source, trick_cards)
