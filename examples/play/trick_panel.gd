# SPDX-License-Identifier: MPL-2.0
class_name TrickPanel
extends Control
## A finished trick, to look back at, or every trick of a scored hand with
## Left and Right to step through them: the four cards where their
## seats played them, the order they came in, who took the trick and what
## it cost. Read-only. It is drawn from a [TrickView] and nothing else, so
## it shows four cards everyone saw played and no card of any hand.
##
## While it is up it takes the keyboard and the pointer: Esc, Enter, Space,
## T or a click anywhere closes it.
## It asks nothing of the session and changes nothing in it.

## The panel was closed by the learner.
signal closed
signal review_requested

const PANEL_SIZE: Vector2 = Vector2(620.0, 452.0)
const CARD_SCALE: float = 0.8
const CROSS: Dictionary[Hearts.Seat, Vector2] = {
	Hearts.Seat.WILLIAM: Vector2(0.0, -80.0),
	Hearts.Seat.EMILY: Vector2(150.0, 0.0),
	Hearts.Seat.LEARNER: Vector2(0.0, 80.0),
	Hearts.Seat.JAMES: Vector2(-150.0, 0.0),
}
const ORDER_WORDS: Array[String] = ["led", "second", "third", "last"]

var _panel: PanelContainer
var _title: Label
var _summary: Label
var _area: Control
var _close: Button
var _faces: Array[LessonCardFace] = []
var _tags: Array[Label] = []
var _views: Array[TrickView] = []
var _index: int = 0
var _review: Button
var _before: Button
var _after: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Above the table's effects and the score panel.
	z_index = 300
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_panel = PanelContainer.new()
	_panel.name = "TrickPanelBox"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var solid: StyleBoxFlat = ExampleStyle.panel_box()
	solid.bg_color = Color(solid.bg_color, 1.0)
	_panel.add_theme_stylebox_override("panel", solid)
	_panel.position = (Vector2(1280.0, 720.0) - PANEL_SIZE) / 2.0 - Vector2(0.0, 30.0)
	_panel.custom_minimum_size = PANEL_SIZE
	_panel.size = PANEL_SIZE
	add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	_panel.add_child(column)
	_title = ExampleStyle.label("", 24, true)
	_title.add_theme_color_override("font_color", TableSkin.worn().accent)
	column.add_child(_title)
	_area = Control.new()
	_area.name = "TrickCards"
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.custom_minimum_size = Vector2(PANEL_SIZE.x - 28.0, 292.0)
	column.add_child(_area)
	_summary = ExampleStyle.label("", 17)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size = Vector2(PANEL_SIZE.x - 28.0, 44.0)
	column.add_child(_summary)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(row)
	_before = _step_button("< Previous", -1)
	_after = _step_button("Next >", 1)
	_review = ExampleStyle.button("Review", 17)
	_review.focus_mode = Control.FOCUS_NONE
	_review.pressed.connect(_review_hand)
	row.add_child(_review)
	row.add_child(_before)
	row.add_child(_after)
	_close = ExampleStyle.button("Back to the hand (Esc)", 17)
	_close.name = "CloseTrick"
	_close.pressed.connect(close)
	row.add_child(_close)
	# The arrow keys and Tab stay on the one button, so focus cannot
	# wander to a card under the panel.
	var own: NodePath = _close.get_path_to(_close)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_close.set_focus_neighbor(side, own)
	_close.focus_next = own
	_close.focus_previous = own
	hide()


## Shows the trick and takes the input. Whoever opens it decides where
## keyboard focus goes on [signal closed].
func open(view: TrickView) -> void:
	if view != null:
		open_all([view])


## Shows the last of these tricks, with the way to the others.
func open_all(views: Array[TrickView]) -> void:
	if views.is_empty() or not is_inside_tree():
		return
	_views = views.duplicate()
	_index = _views.size() - 1
	_show_step()
	show()
	_close.grab_focus()


## Goes to an earlier or a later trick, and stays at either end.
func step(amount: int) -> void:
	var next: int = clampi(_index + amount, 0, _views.size() - 1)
	if not visible or next == _index:
		return
	_index = next
	_show_step()


func _review_hand() -> void:
	close()
	review_requested.emit()


func _show_step() -> void:
	_review.visible = _views.size() > 1
	_fill(_views[_index])
	for button: Button in [_before, _after]:
		button.visible = _views.size() > 1
	_before.disabled = _index == 0
	_after.disabled = _index == _views.size() - 1


func _step_button(words: String, amount: int) -> Button:
	var made: Button = ExampleStyle.button(words, 17)
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(step.bind(amount))
	return made


func close() -> void:
	if not visible:
		return
	hide()
	_clear()
	if _close.has_focus():
		_close.release_focus()
	closed.emit()


#region What tests and the scripted run read


func is_open() -> bool:
	return visible


func title_text() -> String:
	return _title.text if visible else ""


func summary_text() -> String:
	return _summary.text if visible else ""


## The cards drawn, in the order they were played.
func card_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for face: LessonCardFace in _faces:
		ids.append(CardPicture.card_of(face).id)
	return ids


## What stands under each card, in play order: "William · led".
func tag_texts() -> Array[String]:
	var texts: Array[String] = []
	for tag: Label in _tags:
		texts.append(tag.text)
	return texts


func box() -> Rect2:
	return _panel.get_global_rect()


#endregion


## Left and Right step through the tricks before the buttons can take them.
func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if not visible or _views.size() < 2 or key == null or not key.pressed:
		return
	if key.keycode == KEY_LEFT or key.keycode == KEY_RIGHT:
		step(-1 if key.keycode == KEY_LEFT else 1)
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()


func _clear() -> void:
	for face: LessonCardFace in _faces:
		face.queue_free()
	for tag: Label in _tags:
		tag.queue_free()
	_faces.clear()
	_tags.clear()


func _fill(view: TrickView) -> void:
	_clear()
	var winner: String = HandText.seat_name(view.winner)
	var took: String = "You took it" if Hearts.is_learner(view.winner) else "%s took it" % winner
	_title.text = (
		"%s  ·  %s  ·  %s"
		% [
			(
				"Trick %d of %d" % [view.number, _views.size()]
				if _views.size() > 1
				else "Trick %d" % view.number
			),
			took,
			HeartsRuleText.points_text(view.points)
		]
	)
	_summary.text = view.summary
	var size_of: Vector2 = CardPicture.FULL_SIZE * CARD_SCALE
	var middle: Vector2 = _area.custom_minimum_size / 2.0 - Vector2(0.0, 12.0)
	var plays: Array[TrickPlay] = view.plays
	for index: int in range(plays.size()):
		var play: TrickPlay = plays[index]
		var face: LessonCardFace = CardPicture.make(play.card, CARD_SCALE)
		face.position = middle + CROSS[play.seat] - size_of / 2.0
		if play.seat == view.winner:
			face.tag = CardPicture.WINS
		_area.add_child(face)
		_faces.append(face)
		var words: String = "%s  ·  %s" % [HandText.seat_name(play.seat), ORDER_WORDS[index]]
		if play.seat == view.winner:
			words += "  ·  took it"
		var tag: Label = ExampleStyle.label(words, 15, play.seat == view.winner)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.size = Vector2(220.0, 20.0)
		tag.position = face.position + Vector2(size_of.x / 2.0 - 110.0, size_of.y + 2.0)
		# Under the top card lies the middle of the table, so its words go
		# to the left of it, above the card of the seat on the left.
		if play.seat == Hearts.Seat.WILLIAM:
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			tag.position = face.position + Vector2(-230.0, 8.0)
		_area.add_child(tag)
		_tags.append(tag)
