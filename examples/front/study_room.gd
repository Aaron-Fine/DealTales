# SPDX-License-Identifier: MPL-2.0
class_name StudyRoom
extends Control

signal back_requested
var store: FrontStore
var deal: int = 1
var topic: CardExercise.Topic
var exercise: CardExercise
var _column: VBoxContainer
var _response: Label
var _hint: Button
var _choices: Array[Button] = []
var _home: bool = false
var _level: int = 0
var _return_game: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var felt: ColorRect = ColorRect.new()
	felt.color = TableSkin.worn().felt_dark
	felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(felt)
	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(120, 45)
	panel.custom_minimum_size = Vector2(1040, 628)
	var box: StyleBoxFlat = ExampleStyle.panel_box(2)
	box.set_content_margin_all(25)
	panel.add_theme_stylebox_override("panel", box)
	add_child(panel)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 12)
	panel.add_child(_column)
	home()


func _clear(title: String) -> void:
	_home = false
	for old: Node in _column.get_children():
		_column.remove_child(old)
		old.queue_free()
	_choices.clear()
	_column.add_child(ExampleStyle.title(title, 32))


func _words(text: String) -> Label:
	var made: Label = ExampleStyle.label(text, 19)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x = 970
	_column.add_child(made)
	return made


func _button(caption: String, action: Callable) -> Button:
	var button: Button = ExampleStyle.button(caption, 19)
	button.pressed.connect(action)
	_column.add_child(button)
	return button


func home() -> void:
	_return_game = ""
	exercise = null
	_clear("Practice & progress")
	_home = true
	_words("At a table, press G for a hint, A for advice or N for notes and review.")
	for kind: CardExercise.Topic in CardExercise.Topic.values():
		var button: Button = _button(CardExercise.TITLES[kind], start.bind(kind))
		if kind == topic:
			button.grab_focus()
	_button("Your progress", _progress).name = "Progress"
	_button("Back to games (Esc)", back_requested.emit)


func _progress(game: String = "hearts") -> void:
	exercise = null
	_return_game = game
	_clear("Your progress")
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.name = "Tabs"
	tabs.add_theme_constant_override("separation", 14)
	_column.add_child(tabs)
	for key: String in ["hearts", "cassino", "cribbage", "gin"]:
		var title: String = "Gin Rummy" if key == "gin" else key.capitalize()
		var tab: Button = ExampleStyle.button(title, 19)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.name = key
		if key == game:
			tab.text = "•  " + title
		tab.toggle_mode = true
		tab.button_pressed = key == game
		tab.pressed.connect(_progress.bind(key))
		tabs.add_child(tab)
		if key == game:
			tab.grab_focus()
	_words("Completed deals and hands. Face-up play or asking for a hint or advice counts as help.")
	_words(store.progress_text(game, false))
	_words(store.progress_text(game, true))
	var tip: Label = _words(_next_goal(game))
	tip.add_theme_color_override("font_color", TableSkin.worn().gold)
	var drills: Array[CardExercise.Topic] = []
	match game:
		"hearts":
			drills.append(CardExercise.Topic.PASS)
		"cassino":
			drills.append(CardExercise.Topic.CAPTURE)
		"cribbage":
			drills.append(CardExercise.Topic.KEEP)
			drills.append(CardExercise.Topic.PEG)
		"gin":
			drills.append(CardExercise.Topic.KNOCK)
	for kind: CardExercise.Topic in drills:
		var drill: Button = _button("Practice   ·   " + CardExercise.TITLES[kind], start.bind(kind))
		drill.name = "Drill%d" % kind
	_button("Back (Esc)", home)


## Prefer unassisted play and name the sample. Never pool the two records.
func _next_goal(game: String) -> String:
	var help: bool = store.progress_count(game, false, "Hands") == 0
	var hands: int = store.progress_count(game, help, "Hands")
	var lead: String = "Try this next. "
	if hands > 0:
		lead = "With help   ·   " if help else "Solo   ·   "
	match game:
		"hearts":
			if store.progress_count(game, help, "Queens taken") > 0:
				return (
					lead
					+ "Before passing, count the low spades that can protect you from the queen."
				)
			return lead + "Try passing every card of a short suit so you can discard on that lead."
		"cassino":
			if hands > 0:
				lead += (
					"%.1f cards captured per deal. "
					% (float(store.progress_count(game, help, "Cards captured")) / hands)
				)
			return lead + "Look for a matching card and a separate sum you can take together."
		"cribbage":
			var tries: int = store.progress_count(game, help, "Counts attempted")
			if tries > 0:
				lead += (
					"%d of %d counts right. "
					% [store.progress_count(game, help, "Correct counts"), tries]
				)
			return (
				lead + "Compare the same discard in your crib and theirs. Who scores those points?"
			)
		"gin":
			var knocks: int = store.progress_count(game, help, "Knocks")
			if knocks > 0:
				lead += (
					"%.1f deadwood per knock. "
					% (float(store.progress_count(game, help, "Deadwood at knock")) / knocks)
				)
			return lead + "Weigh a knock against the unseen cards that could give you gin."
	return ""


func _back() -> void:
	if _return_game.is_empty() or exercise == null:
		home()
	else:
		_progress(_return_game)


func start(kind: CardExercise.Topic) -> void:
	topic = kind
	exercise = CardExercise.make(kind, deal)
	deal += 1
	_level = 0
	_clear(CardExercise.TITLES[kind])
	_words("C · clubs      D · diamonds      H · hearts      S · spades      T · ten")
	_words(exercise.goal + "\n" + exercise.question)
	_illustrate()
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_column.add_child(row)
	for i: int in range(exercise.options.size()):
		var option: Button = ExampleStyle.button(exercise.options[i], 19)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.pressed.connect(answer.bind(i))
		row.add_child(option)
		_choices.append(option)
	_response = _words("Choose a play, press G for a hint or A for advice.")
	_hint = _button("G  Hint", hint)
	_button("Back (Esc)", _back)
	_choices[0].grab_focus()


## Keep the words for readers who use text, with the same faces as a real hand.
func _illustrate() -> void:
	var strip: HBoxContainer = HBoxContainer.new()
	strip.name = "Position"
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation", 24)
	_column.add_child(strip)
	_cards(strip, "Your hand", exercise.hand)
	if not exercise.table.is_empty():
		_cards(strip, "Table", exercise.table)


func _cards(strip: HBoxContainer, title: String, cards: Array[PlayingCard]) -> void:
	var label: Label = ExampleStyle.title(title, 20)
	strip.add_child(label)
	var group: Control = Control.new()
	var step: float = minf(78.0, 745.0 / cards.size())
	group.custom_minimum_size = Vector2(step * (cards.size() - 1) + 72.0, 112.0)
	strip.add_child(group)
	for index: int in range(cards.size()):
		var face: LessonCardFace = CardPicture.make(cards[index], 0.74)
		face.position = Vector2(index * step, 4)
		group.add_child(face)


func hint() -> void:
	if _level == exercise.hints.size():
		answer(exercise.best())
		return
	_response.text = exercise.hints[_level]
	_level += 1
	_hint.text = "G  Explain" if _level == 1 else "G  Advice"


func answer(index: int) -> void:
	for button: Button in _choices:
		button.disabled = true
	_response.text = exercise.options[index] + "   ·   " + exercise.feedback(index)
	_hint.pressed.disconnect(hint)
	_hint.text = "Next hand"
	_hint.pressed.connect(start.bind(topic))
	_hint.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if (
		key != null
		and key.pressed
		and not key.echo
		and exercise != null
		and not _choices[0].disabled
	):
		if key.keycode in [KEY_G, KEY_A]:
			get_viewport().set_input_as_handled()
			if key.keycode == KEY_G:
				hint()
			else:
				answer(exercise.best())
			return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _home:
			back_requested.emit()
		else:
			_back()
