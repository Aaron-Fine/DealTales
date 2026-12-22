# SPDX-License-Identifier: MPL-2.0
class_name LessonBalloon
extends PanelContainer
## A text box for one line: speaker, text, an optional factual footer and a
## hint. It knows nothing about cards, sessions or dialogue files.
##
## Typing and skipping, decided for v0.1: a line appears whole. Nothing types
## out, so there is no "skip" press and one press always means "advance".
## While a line waits, Enter, Space or a left click anywhere advances it
## once. The press is consumed here, so it cannot also activate a card or a
## button. A press that arrives within [member min_read_seconds] of the line
## appearing is swallowed, so a double press or double click cannot skip a
## line nobody saw. A line that does not wait leaves all input alone.
##
## The balloon never takes keyboard focus and ignores the mouse, because
## Simple Cards moves focus on hover.
##
## The speaker's name carries the mark and the colour of [SpeakerStyle].
## With [member compact] set before the balloon enters the tree it is a
## low strip, the name to the left of the words, for a table with thirteen
## cards under it. A click on a control in [member exempt] is left to that
## control, and while [member paused] is true no press advances the line:
## a panel shown over the table takes the input then.

## The learner pressed advance on a waiting line. Emitted once per line.
signal advance_requested

const CONTINUE_HINT: String = "Enter, Space or click to continue"
const COMPACT_HINT: String = "Enter or click"
const COMPACT_SIZE: int = 20
const COMPACT_SMALL_SIZE: int = 17
const SIDE_WIDTH: float = 126.0
const SIDE_GAP: int = 14
## A line taller than the balloon's set height may use this much room under
## it before the balloon starts to grow upward.
const FLOOR_SLACK: float = 6.0

## Presses this soon after a line appears are swallowed.
@export var min_read_seconds: float = 0.25
## A low strip with the name beside the words. Set before entering the tree.
@export var compact: bool = false

## Controls whose clicks are theirs: a click inside one never advances.
var exempt: Array[Control] = []
## True while something else on screen takes the input.
var paused: bool = false
var fast: bool = false:
	set(value):
		fast = value
		if value and is_node_ready():
			reset_transition()

var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		if value and is_node_ready():
			reset_transition()
var _link: EdgeLight
var _speaker: Label
var _badge: SpeakerBadge = SpeakerBadge.new()
var _text: RichTextLabel
var _footer: Label
var _hint: Label
var _active: bool = false
var _transition: Tween
var _home: Vector2
## The balloon's lower edge. A tall line grows upward from here, so nothing
## runs off the bottom of the screen.
var _floor: float = 0.0
## How far the balloon sits below its place during a transition.
var _slide: float = 0.0:
	set(value):
		_slide = value
		position.y = _home.y + value
var _waiting: bool = false
var _shown_seconds: float = 0.0


func _ready() -> void:
	_home = position
	_floor = position.y + size.y + FLOOR_SLACK
	resized.connect(_keep_floor)
	minimum_size_changed.connect(_fit_height)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	var box: StyleBoxFlat = ExampleStyle.panel_box()
	if compact:
		box.set_content_margin_all(5)
		box.content_margin_left = 14
		box.content_margin_right = 14
	add_theme_stylebox_override("panel", box)
	_speaker = ExampleStyle.label("", 18 if compact else 21, true)
	_speaker.add_theme_color_override("font_color", ExampleStyle.ACCENT)
	var plate: HBoxContainer = HBoxContainer.new()
	plate.name = "NamePlate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_constant_override("separation", 8)
	plate.add_child(_badge)
	plate.add_child(_speaker)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.focus_mode = Control.FOCUS_NONE
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_override("normal_font", ExampleStyle.DIALOGUE_FONT)
	_text.add_theme_font_size_override("normal_font_size", COMPACT_SIZE if compact else 25)
	_text.add_theme_color_override("default_color", ExampleStyle.TEXT)
	_footer = ExampleStyle.label("", 18)
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint = ExampleStyle.label("", 13 if compact else 16)
	_hint.add_theme_color_override("font_color", ExampleStyle.TEXT_MUTED)
	if compact:
		_build_compact(plate)
		_link = EdgeLight.new()
		add_child(_link)
	else:
		_build_tall(plate)
	hide()


## Moves the balloon: [param box] is where it stands when it holds one
## line. Its lower edge stays there and a longer line grows upward.
func place(box: Rect2) -> void:
	custom_minimum_size = box.size
	_home = box.position
	_floor = box.end.y
	size = box.size
	position = _home + Vector2(0.0, _slide)
	_fit_height()


## Shows one line, replacing the one on screen. With [param wait] the
## balloon emits [signal advance_requested] on the next advance press.
func show_text(speaker: String, text: String, footer: String, hint: String, wait: bool) -> void:
	var changed: bool = speaker != _speaker.text
	reset_transition()
	_active = true
	if compact and not reduced_motion and not fast:
		_enter(speaker)
	elif not compact and not reduced_motion:
		modulate.a = 0.55
		_slide = 9.0
		_transition = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(
			Tween.EASE_OUT
		)
		_transition.tween_property(self, "modulate:a", 1.0, 0.15)
		_transition.tween_property(self, "_slide", 0.0, 0.17)
		if changed:
			_speaker.modulate = Color(1.0, 1.35, 2.0)
			_transition.tween_property(_speaker, "modulate", Color.WHITE, 0.35)
	_speaker.text = speaker
	queue_redraw()
	_speaker.add_theme_color_override("font_color", SpeakerStyle.color(speaker))
	_badge.shape = SpeakerStyle.shape(speaker)
	_badge.color = SpeakerStyle.color(speaker)
	# The words are measured at the width they will have. A label that has
	# not been laid out yet would measure them a letter to the line, and
	# the balloon would stand a frame at many times its height.
	_text.custom_minimum_size.x = _text_width()
	_text.size.x = _text_width()
	_text.add_theme_font_size_override("normal_font_size", COMPACT_SIZE if compact else 25)
	_text.text = text
	# A low balloon has room for two lines between the trick and the
	# learner's cards. Words that need a third are set smaller.
	if compact and _text.get_line_count() > 2:
		_text.add_theme_font_size_override("normal_font_size", COMPACT_SMALL_SIZE)
	_footer.text = footer
	_footer.visible = not footer.is_empty()
	var keep_on: String = COMPACT_HINT if compact else CONTINUE_HINT
	_hint.text = keep_on if wait and hint.is_empty() else hint
	_hint.visible = not _hint.text.is_empty()
	_waiting = wait
	_shown_seconds = 0.0
	show()


## Reveal the whole line together. Only the mark moves, from the
## speaker's side of the table. The glint starts on the matching edge.
func _enter(speaker: String) -> void:
	var from: Vector2 = Vector2.ZERO
	var anchor: float = 0.5
	match speaker:
		"William":
			from = Vector2.UP
			anchor = 0.34
		"Emily":
			from = Vector2.RIGHT
			anchor = 0.92
		"James":
			from = Vector2.LEFT
			anchor = 0.08
	_link.flash([Rect2(size.x * anchor - 64, 1, 128, 0)], 0.29, SpeakerStyle.color(speaker))
	_badge.pivot_offset = _badge.custom_minimum_size * 0.5
	_badge.scale = Vector2.ONE * 0.65
	_badge.rotation = from.x * 0.5
	_badge.arrival = from * 8.0
	_text.modulate.a = 0.76
	_hint.modulate = SpeakerStyle.color(speaker)
	_transition = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_transition.tween_property(_badge, "arrival", Vector2.ZERO, 0.19)
	_transition.tween_property(_badge, "scale", Vector2.ONE, 0.19)
	_transition.tween_property(_badge, "rotation", 0.0, 0.19)
	_transition.tween_property(_text, "modulate:a", 1.0, 0.12)
	_transition.tween_property(_hint, "modulate", Color.WHITE, 0.23)


func clear() -> void:
	_waiting = false
	reset_transition()
	_active = false
	if compact or not visible or not is_inside_tree() or reduced_motion:
		hide()
		return
	_transition = create_tween().set_parallel()
	_transition.tween_property(self, "_slide", 7.0, 0.1)
	_transition.tween_property(self, "modulate:a", 0.0, 0.1)
	_transition.chain().tween_callback(hide)


func reset_transition() -> void:
	if _transition != null:
		_transition.kill()
		_transition = null
	_slide = 0.0
	modulate = Color.WHITE
	_speaker.modulate = Color.WHITE
	if compact:
		_link.clear()
		_badge.arrival = Vector2.ZERO
		_badge.scale = Vector2.ONE
		_badge.rotation = 0.0
		_text.modulate = Color.WHITE
		_hint.modulate = Color.WHITE
	if not _active:
		hide()


## Keeps the panel exactly as tall as its line needs. A panel on its own
## grows with its content and never shrinks back.
## How wide the words are: the balloon less its margins, and in a low
## balloon less the name beside them.
func _text_width() -> float:
	var box: StyleBox = get_theme_stylebox("panel")
	var room: float = maxf(size.x, custom_minimum_size.x) - box.get_minimum_size().x
	if compact:
		room -= SIDE_WIDTH + SIDE_GAP
	return maxf(room, 1.0)


func _fit_height() -> void:
	size.y = get_combined_minimum_size().y
	_keep_floor()


func _keep_floor() -> void:
	_home.y = _floor - size.y
	position.y = _home.y + _slide


func _exit_tree() -> void:
	reset_transition()


## Where the balloon stands once it has finished sliding in or out. A
## check of its place reads this: for a few frames of a transition the
## balloon itself is up to nine pixels lower.
func home_rect() -> Rect2:
	return Rect2(get_global_rect().position - Vector2(0.0, _slide), size)


func is_waiting() -> bool:
	return _waiting and visible


## The name of the shape beside the speaker's name, or nothing.
func badge_text() -> String:
	return SpeakerStyle.SHAPE_NAMES[_badge.shape] if _active and visible else ""


## The name above the words, the words under it, then the footer and the
## hint: the balloon of the lesson and the host story.
func _build_tall(plate: HBoxContainer) -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	column.add_child(plate)
	column.add_child(_text)
	column.add_child(_footer)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_hint)


## The name and the hint in a narrow column, the words beside them.
func _build_compact(plate: HBoxContainer) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", SIDE_GAP)
	add_child(row)
	var side: VBoxContainer = VBoxContainer.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.custom_minimum_size = Vector2(SIDE_WIDTH, 0.0)
	side.add_theme_constant_override("separation", 2)
	side.add_child(plate)
	side.add_child(_hint)
	row.add_child(side)
	var words: VBoxContainer = VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 2)
	_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(_text)
	_footer.add_theme_font_size_override("font_size", 15)
	words.add_child(_footer)
	row.add_child(words)


func speaker_text() -> String:
	return _speaker.text if _active and visible else ""


func line_text() -> String:
	return _text.text if _active and visible else ""


func footer_text() -> String:
	return _footer.text if _active and visible else ""


func hint_text() -> String:
	return _hint.text if _active and visible else ""


func _process(delta: float) -> void:
	# Scene time, so the guard keeps pace with animations and tree timers.
	if _waiting:
		_shown_seconds += delta


func _input(event: InputEvent) -> void:
	if paused or not is_waiting() or not is_visible_in_tree():
		return
	if not _is_advance_press(event):
		return
	if _is_on_exempt(event):
		return
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	if _shown_seconds < min_read_seconds:
		return
	_waiting = false
	advance_requested.emit()


## True for a click that lands on a control the balloon leaves alone.
func _is_on_exempt(event: InputEvent) -> bool:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null:
		return false
	for control: Control in exempt:
		if is_instance_valid(control) and control.is_visible_in_tree():
			if control.get_global_rect().has_point(click.position):
				return true
	return false


func _is_advance_press(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_accept", true):
		return true
	var click: InputEventMouseButton = event as InputEventMouseButton
	return click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT


func _draw() -> void:
	if not compact or _speaker == null:
		return
	var anchor: Vector2
	var direction: Vector2
	match _speaker.text:
		"James":
			anchor = Vector2(1, size.y * 0.5)
			direction = Vector2.LEFT
		"Emily":
			anchor = Vector2(size.x - 1, size.y * 0.5)
			direction = Vector2.RIGHT
		"William":
			anchor = Vector2(size.x * 0.32, 1)
			direction = Vector2.UP
		_:
			return
	var edge: Vector2 = direction.orthogonal() * 8
	draw_colored_polygon(
		PackedVector2Array([anchor - edge, anchor + direction * 14, anchor + edge]),
		SpeakerStyle.color(_speaker.text)
	)
