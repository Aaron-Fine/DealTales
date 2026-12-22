# SPDX-License-Identifier: MPL-2.0
class_name FakeLinePresenter
extends LinePresenter
## A presenter with no balloon. Records lines and advances on request.

var calls: Array[String] = []
var lines: Array[LessonLine] = []
var step_ids: Array[int] = []
var current: LessonLine
var current_step_id: int = -1
var dismiss_count: int = 0
## When true, every line is advanced before present_line returns, even a
## prompt that does not wait.
var answers_at_once: bool = false
## One-shot callbacks keyed by method name, run inside that method.
var hooks: Dictionary[String, Callable] = {}
## Set by a full-hand harness. Then [member plays_before] records how many
## plays the table had animated when each line arrived.
var play_clock: FakeHandTableView
var plays_before: Array[int] = []
## Set by a full-hand harness: every line and its whole payload goes here.
var audience_log: AudienceLog


func present_line(step_id: int, line: LessonLine) -> void:
	if audience_log != null:
		audience_log.note("lines.present_line", [step_id, line])
	lines.append(line)
	plays_before.append(play_clock.animations.size() if play_clock != null else 0)
	step_ids.append(step_id)
	if line.kind != LessonLine.Kind.REMARK:
		current = line
		current_step_id = step_id
	calls.append("line %s %s" % [Hearts.speaker_key(line.speaker), line.key])
	if answers_at_once:
		report_advanced(step_id)
	_fire("present_line")


func clear_remark() -> void:
	if audience_log != null:
		audience_log.note("lines.clear_remark", [])


func dismiss_result() -> void:
	if audience_log != null:
		audience_log.note("lines.dismiss_result", [])
	dismiss()


func dismiss() -> void:
	current = null
	dismiss_count += 1
	calls.append("dismiss")
	_fire("dismiss")


func advance() -> void:
	report_advanced(current_step_id)


func keys() -> Array[String]:
	var found: Array[String] = []
	for line: LessonLine in lines:
		found.append(String(line.key))
	return found


func find(key: StringName) -> LessonLine:
	for line: LessonLine in lines:
		if line.key == key:
			return line
	return null


func count(key: StringName) -> int:
	var total: int = 0
	for line: LessonLine in lines:
		if line.key == key:
			total += 1
	return total


func _fire(method_name: String) -> void:
	if hooks.has(method_name):
		var hook: Callable = hooks[method_name]
		hooks.erase(method_name)
		hook.call()
