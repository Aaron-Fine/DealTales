# SPDX-License-Identifier: MPL-2.0
class_name CountPractice
extends Control
## Cribbage hands to count, one after the other, with no match around
## them. The learner says a number, then the hand is counted out loud group
## by group, so a wrong answer shows exactly what was missed.

signal exit_requested

const CARDS_LEFT: float = 236.0
const CARDS_TOP: float = 200.0
const STEP: float = 108.0
const ITEM_SECONDS: float = 0.95

var best_streak: int = 0
var streak: int = 0
var muted: bool = false
var reduced_motion: bool = false
## Set to deal the same hands every time.
var seed_value: int = 0

var hand: Array[PlayingCard] = []
var starter: PlayingCard
var _random: DealRandom
var _field: DuelField = DuelField.new()
var _badge: CountBadge = CountBadge.new()
var _sound: TableSound = TableSound.new()
var _fx: TableFx = TableFx.new()
var _story: Label
var _prompt: Label
var _streak: Label
var _number: Label
var _say: Button
var _said: int = 0
var _items: Array[CribbageCount.Item] = []
var _total: int = 0
var _wait: float = 0.0
var _answered: bool = false
var _lit: Array[PlayingCard] = []


func _ready() -> void:
	name = "Practice"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_random = DealRandom.from_seed(seed_value if seed_value > 0 else randi_range(1, 999999999))
	_random.next_below(2)
	_build()
	deal()


## The next hand. A dull one is dealt again now and then, so that most
## hands have something to find.
func deal() -> void:
	for _try: int in range(4):
		var deck: Array[PlayingCard] = _random.shuffled_deck()
		hand = DuelGame.by_rank(deck.slice(0, 4))
		starter = deck[4]
		if CribbageCount.of(hand, starter, false).total >= 4:
			break
	_said = 0
	_answered = false
	_items = []
	_lit = []
	_total = 0
	_badge.hide()
	_field.clear()
	_field.still = reduced_motion
	_sound.play(TableSound.FAN)
	_story.text = "What is this hand worth with the starter?"
	_prompt.text = "Look for fifteens, then runs, then pairs."
	_refresh()


## Changes the number the learner is about to say.
func say_more(amount: int) -> void:
	if _answered:
		return
	_said = clampi(_said + amount, 0, CribbageGame.MOST)
	_sound.click()
	_refresh()


## Says the number, or goes on to the next hand once this one is counted.
func press() -> void:
	if _answered:
		if _items.is_empty():
			deal()
		return
	_answered = true
	var count: CribbageCount = CribbageCount.of(hand, starter, false)
	_items = count.items.duplicate()
	_wait = 0.5
	_badge.show_number(0, "points")
	_story.text = "You say %d." % _said
	_prompt.text = ""
	_refresh()
	if _items.is_empty():
		_finish()


func is_counting() -> bool:
	return _answered and not _items.is_empty()


func story_text() -> String:
	return _story.text


func said() -> int:
	return _said


func _process(delta: float) -> void:
	if not is_counting():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = ITEM_SECONDS
	var item: CribbageCount.Item = _items.pop_front()
	_total += item.points
	_lit = item.cards.duplicate()
	_badge.show_number(_total, "points")
	_story.text = "%s." % CribbageCount.line_of(item)
	_sound.play(TableSound.TICK, -16.0, minf(1.8, 1.0 + _total * 0.05))
	_refresh()
	if _items.is_empty():
		_finish()


func _finish() -> void:
	var count: CribbageCount = CribbageCount.of(hand, starter, false)
	if _said == count.total:
		streak += 1
		best_streak = maxi(best_streak, streak)
		_story.text = "Right, %d. %s" % [count.total, count.spoken()]
		if not reduced_motion:
			_fx.praise(_badge.position + _badge.size * 0.5)
	else:
		streak = 0
		_story.text = "It is worth %d. %s" % [count.total, count.spoken()]
	_prompt.text = "Enter deals the next one."
	_refresh()


func _refresh() -> void:
	var spots: Array[DuelSpot] = []
	for index: int in range(hand.size()):
		spots.append(DuelSpot.of(hand[index], Vector2(CARDS_LEFT + STEP * index, CARDS_TOP)))
	spots.append(DuelSpot.of(starter, Vector2(CARDS_LEFT + STEP * 4.0 + 34.0, CARDS_TOP)))
	for spot: DuelSpot in spots:
		spot.lit = _lit.has(spot.card)
	_field.arrange(spots, 0.3)
	_number.text = str(_said)
	_say.text = "Next hand" if _answered else "Say %d" % _said
	_say.disabled = is_counting()
	if not _say.disabled and is_inside_tree():
		_say.grab_focus()
	_streak.text = "%d in a row   ·   best %d" % [streak, best_streak]


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed:
		return
	match key.keycode:
		KEY_ESCAPE:
			# Before the page goes away, or the key would reach what follows.
			get_viewport().set_input_as_handled()
			exit_requested.emit()
			return
		KEY_LEFT, KEY_DOWN, KEY_MINUS:
			say_more(-1)
		KEY_RIGHT, KEY_UP, KEY_PLUS, KEY_EQUAL:
			say_more(1)
		KEY_M:
			muted = not muted
			_sound.muted = muted
		_:
			return
	get_viewport().set_input_as_handled()


func _build() -> void:
	_text("Count the hand", Vector2(60.0, 40.0), 40, 700.0)
	_streak = _text("", Vector2(62.0, 100.0), 18, 500.0)
	_streak.add_theme_color_override("font_color", ExampleStyle.TEXT_MUTED)
	add_child(_field)
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_badge.position = Vector2(960.0, 228.0)
	_badge.hide()
	add_child(_badge)
	var over: Label = _text("starter", Vector2(CARDS_LEFT + STEP * 4.0 + 34.0, 172.0), 15, 96.0)
	over.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over.add_theme_color_override("font_color", ExampleStyle.TEXT_MUTED)
	_story = _text("", Vector2(140.0, 376.0), 23, 1000.0)
	_story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt = _text("", Vector2(140.0, 446.0), 18, 1000.0)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_color_override("font_color", ExampleStyle.ACCENT)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	row.position = Vector2(140.0, 500.0)
	row.custom_minimum_size = Vector2(1000.0, 0.0)
	add_child(row)
	row.add_child(_stepper("–", -1))
	_number = ExampleStyle.label("0", 44, true)
	_number.custom_minimum_size = Vector2(80.0, 0.0)
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_number)
	row.add_child(_stepper("+", 1))
	_say = ExampleStyle.button("Say 0", 24)
	_say.name = "Say"
	_say.custom_minimum_size = Vector2(170.0, 0.0)
	_say.pressed.connect(press)
	row.add_child(_say)
	var keys: Label = _text(
		"Left and Right change the number. Enter says it. Esc goes back.",
		Vector2(62.0, 684.0),
		15,
		900.0
	)
	keys.add_theme_color_override("font_color", ExampleStyle.TEXT_MUTED)
	_sound.muted = muted
	add_child(_sound)
	add_child(_fx)


func _stepper(words: String, amount: int) -> Button:
	var made: Button = ExampleStyle.button(words, 26)
	made.custom_minimum_size = Vector2(62.0, 0.0)
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(say_more.bind(amount))
	return made


func _text(words: String, at: Vector2, font_size: int, width: float) -> Label:
	var made: Label = ExampleStyle.label(words, font_size, font_size >= 20)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.position = at
	made.size = Vector2(width, 30.0)
	add_child(made)
	return made
