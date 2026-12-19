# SPDX-License-Identifier: MPL-2.0
class_name FakeTableView
extends TableView
## A table with no scene. Records what the session asked for and lets a
## test answer by hand.

var calls: Array[String] = []
var shown: Array[TableSnapshot] = []
var highlights: Array[PlayingCard] = []
var input_enabled: bool = false
var input_step_id: int = -1
var options: Array[RuleResult] = []
var enable_count: int = 0
var animations: Array[TrickPlay] = []
var animation_step_id: int = -1
var clear_trick_count: int = 0
var trick_cards: Array[PlayingCard] = []
## When true, every animation reports completion before animate_play returns.
var answers_at_once: bool = false
## The array exactly as the session passed it, not a copy.
var received_options: Array[RuleResult] = []
## One-shot callbacks keyed by method name. Each runs inside that method the
## next time the session calls it, then is removed.
var hooks: Dictionary[String, Callable] = {}


func show_table(view: TableSnapshot) -> void:
	shown.append(view)
	trick_cards.clear()
	highlights.clear()
	calls.append("show_table")
	_fire("show_table")


func raise_highlights(cards: Array[PlayingCard]) -> void:
	highlights = cards.duplicate()
	calls.append("raise %s" % " ".join(LessonTestSupport.ids(cards)))
	_fire("raise_highlights")


func clear_highlights() -> void:
	highlights.clear()
	calls.append("clear_highlights")
	_fire("clear_highlights")


func enable_input(step_id: int, card_options: Array[RuleResult]) -> void:
	input_enabled = true
	input_step_id = step_id
	options = card_options.duplicate()
	received_options = card_options
	enable_count += 1
	calls.append("enable_input")
	_fire("enable_input")


func lock_input() -> void:
	input_enabled = false
	calls.append("lock_input")
	_fire("lock_input")


func animate_play(step_id: int, play: TrickPlay) -> void:
	animations.append(play)
	animation_step_id = step_id
	trick_cards.append(play.card)
	calls.append("animate %s" % play)
	if answers_at_once:
		report_play_animated(step_id)
	_fire("animate_play")


func clear_trick() -> void:
	clear_trick_count += 1
	trick_cards.clear()
	calls.append("clear_trick")
	_fire("clear_trick")


## The learner picks a card. Uses the step the table was last enabled for.
func choose(card_id: String) -> void:
	report_card_chosen(input_step_id, StringName(card_id))


func finish_animation() -> void:
	report_play_animated(animation_step_id)


func _fire(method_name: String) -> void:
	if hooks.has(method_name):
		var hook: Callable = hooks[method_name]
		hooks.erase(method_name)
		hook.call()
