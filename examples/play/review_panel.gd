# SPDX-License-Identifier: MPL-2.0
extends ColorRect
## A self-contained score overlay. Only the four cards in the centre are in play.

signal closed

const Review = preload("res://addons/dealtales/play/hand_review.gd")

const FANS: Dictionary[Hearts.Seat, Vector2i] = {
	Hearts.Seat.WILLIAM: Vector2i(640, 52),
	Hearts.Seat.JAMES: Vector2i(234, 280),
	Hearts.Seat.EMILY: Vector2i(1046, 280),
	Hearts.Seat.LEARNER: Vector2i(640, 521),
}
const PLAYS: Dictionary[Hearts.Seat, Vector2] = {
	Hearts.Seat.WILLIAM: Vector2(608, 231),
	Hearts.Seat.JAMES: Vector2(521, 309),
	Hearts.Seat.EMILY: Vector2(695, 309),
	Hearts.Seat.LEARNER: Vector2(608, 387),
}

var pips: Array[Button] = []
var review: Review
var index: int
var step: Review.Step:
	get:
		return review.steps[index]

var _page: Control = Control.new()
var _back: Button = ExampleStyle.button("Back to score (Esc)", 18)


func _ready() -> void:
	name = "HandReview"
	color = ExampleStyle.FELT
	ExampleStyle.dress(self)
	z_index = 400
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_page)
	_back.position = Vector2(1050, 10)
	_back.pressed.connect(closed.emit)
	add_child(_back)
	_timeline()
	_back.grab_focus()
	_show_step(review.start_index)


func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed:
		return
	match key.keycode:
		KEY_HOME:
			_show_step(0)
		KEY_END:
			_show_step(review.steps.size() - 1)
		KEY_LEFT:
			_show_step(index - 1)
		KEY_RIGHT:
			_show_step(index + 1)
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			closed.emit()
			return
		_:
			return
	get_viewport().set_input_as_handled()


func _show_step(at: int) -> void:
	index = clampi(at, 0, review.steps.size() - 1)
	for child: Node in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	for i: int in range(pips.size()):
		pips[i].set_pressed_no_signal(i == index)
	_label("Review the hand   /   Trick %d" % (index + 1), 24, 16, 24, true)
	_label("Trick", 30, 642, 17)
	_label("Points", 30, 686, 16)
	var trick: TrickResult = step.trick
	var outcome: String = (
		"%s took %s" % [HandText.seat_name(trick.winner), HeartsRuleText.points_text(trick.points)]
	)
	_label(outcome, 24, 54, 21)
	if _passed():
		_label("Hands shown after the pass", 24, 90, 17)
	_label("Left / Right    Step", 1000, 78, 17)
	_label("Home / End    First / Last", 1000, 105, 17)
	for order: int in range(trick.plays.size()):
		var play: TrickPlay = trick.plays[order]
		_hand(play, order + 1)
		var face: LessonCardFace = CardPicture.make(play.card, 0.66)
		face.position = PLAYS[play.seat]
		if play.seat == trick.winner:
			face.tag = CardPicture.WINS
		_page.add_child(face)


func _passed() -> bool:
	return index == 0 and review.exchange != null


func _cards(cards: Array[PlayingCard]) -> String:
	var words: PackedStringArray = PackedStringArray()
	for card: PlayingCard in cards:
		words.append(HeartsRuleText.card_label(card))
	return "  ".join(words)


func _hand(play: TrickPlay, order: int) -> void:
	var seat: Hearts.Seat = play.seat
	var centre: Vector2i = FANS[seat]
	var cards: Array[PlayingCard] = step.hands[seat].cards()
	cards.sort_custom(PlayingCard.hand_order)
	var x: int = centre.x - 26 - (cards.size() - 1) * 15
	var y: int = centre.y
	var speaker: String = HandText.seat_name(seat)
	var title: String = (
		"%d    %s played %s" % [order, speaker, HeartsRuleText.card_label(play.card)]
	)
	_centred(title, centre.x, y - 43, 18, true)
	for i: int in range(cards.size()):
		var face: LessonCardFace = CardPicture.make(cards[i], 0.55)
		face.fanned = true
		face.position = Vector2(x + i * 30, y)
		if cards[i] == play.card:
			face.position.y -= 12
			face.winner = true
			face.accessibility_name += ", played"
		_page.add_child(face)
	y += 79
	if _passed():
		var exchange: PassExchange = review.exchange
		var summary: String = (
			"Gave  %s      Got  %s"
			% [_cards(exchange.given(seat)), _cards(exchange.received(seat))]
		)
		_centred(summary, centre.x, y, 16)
		y += 26
	if Hearts.is_learner(seat):
		return
	var width: int = 840 if seat == Hearts.Seat.WILLIAM else 432
	x = centre.x - (width >> 1)
	var badge: SpeakerBadge = SpeakerBadge.new()
	badge.position = Vector2(x, y + 4)
	badge.shape = SpeakerStyle.shape(speaker)
	badge.color = SpeakerStyle.color(speaker)
	_page.add_child(badge)
	var why: Label = ExampleStyle.label("", 17)
	why.position = Vector2(x + 24, y)
	why.add_theme_color_override("font_color", badge.color)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.size = Vector2(width - 24, 0)
	_page.add_child(why)
	why.text = step.reasons[seat].sentence


func _centred(words: String, x: int, y: int, font_size: int, gold: bool = false) -> void:
	var label: Label = _label(words, x, y, font_size, gold)
	label.position.x -= roundf(label.get_minimum_size().x * 0.5)


func _timeline() -> void:
	var controls: Array[Button] = [_back]
	for i: int in range(review.steps.size()):
		var trick: TrickResult = review.steps[i].trick
		var yours: bool = Hearts.is_learner(trick.winner)
		var pip: Button = ExampleStyle.button(str(i + 1), 17)
		pip.position = Vector2(126 + i * 86, 632)
		pip.size = Vector2(74, 44)
		pip.toggle_mode = true
		pip.pressed.connect(_show_step.bind(i))
		pip.add_theme_color_override("font_pressed_color", ExampleStyle.ACCENT)
		add_child(pip)
		pips.append(pip)
		controls.append(pip)
		var points: String = str(trick.points) if trick.points else "–"
		if yours:
			points = "You  " + points
		var cost: Label = ExampleStyle.label(points, 16, yours)
		if yours:
			cost.add_theme_color_override("font_color", ExampleStyle.ACCENT)
		cost.position = Vector2(pip.position.x, 686)
		cost.size.x = pip.size.x
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(cost)
	for i: int in range(controls.size()):
		var button: Button = controls[i]
		button.focus_previous = button.get_path_to(controls[i - 1])
		button.focus_next = button.get_path_to(controls[(i + 1) % controls.size()])
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			button.set_focus_neighbor(side, button.get_path_to(button))


func _label(words: String, x: int, y: int, font_size: int, gold: bool = false) -> Label:
	var label: Label = ExampleStyle.label(words, font_size, gold)
	label.position = Vector2(x, y)
	if gold:
		label.add_theme_color_override("font_color", ExampleStyle.ACCENT)
	_page.add_child(label)
	return label
