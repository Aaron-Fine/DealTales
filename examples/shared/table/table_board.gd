# SPDX-License-Identifier: MPL-2.0
class_name TableBoard
extends Control
## The Simple Cards nodes of the lesson table: one [CardHand] per seat, a
## trick area, name plates and the focus caption.
##
## The board draws what [SimpleCardsTable] tells it and reports what the
## learner picked. It never decides whether a pick is legal and never moves
## a card on its own. A pick by pointer and a pick by Enter or Space both
## arrive through [signal Card.card_clicked] and leave through
## [signal card_picked].
##
## Workarounds for the pinned Simple Cards, see docs/spike-notes.md:
## [br]- A card grabs focus on hover and drops it when the pointer leaves.
## Every hand that is not taking input is made unfocusable and deaf to the
## mouse, and a navigation key pressed while nothing has focus puts focus
## back on the learner's hand.
## [br]- Dragging has no drop target, so cards are not draggable.
##
## Cards carry no engine tooltip. The caption beside the learner's hand
## shows the same sentence on hover and on focus, and the accessibility
## name and description carry it for assistive tools. A tooltip popup also
## covered the neighbouring card, and closing one makes the 4.7.2 release
## export template log "Attempt to disconnect a nonexistent connection".
##
## A polish pass can listen to the signals below and override nothing.

## The learner activated one of their cards while input was enabled.
signal card_picked(card_id: StringName)
## The move started by [method play_card] has ended.
signal play_finished(token: int)
## Hook: a committed card leaves its hand for the trick.
signal play_started(card: Card, seat: Hearts.Seat)
## Hook: a committed card has settled in the trick.
signal play_landed(card: Card, seat: Hearts.Seat)
## Hook: the set of raised cards changed. Empty when all are cleared.
signal highlights_changed(cards: Array[Card])
## Hook: the settled trick is about to leave the table.
signal trick_clearing(cards: Array[Card])
## Hook: the table was rebuilt from a snapshot.
signal table_rebuilt

const CARD_SIZE: Vector2 = Vector2(96.0, 134.0)
const RAISE: Vector2 = Vector2(0.0, -13.0)
const WIDE_SPACING: float = 100.0
const SIDE_SPACING: float = 98.0
const HAND_ORIGINS: Dictionary[Hearts.Seat, Vector2] = {
	Hearts.Seat.WILLIAM: Vector2(442.0, 40.0),
	Hearts.Seat.EMILY: Vector2(870.0, 240.0),
	Hearts.Seat.LEARNER: Vector2(442.0, 417.0),
	Hearts.Seat.JAMES: Vector2(20.0, 240.0),
}
const TRICK_ORIGIN: Vector2 = Vector2(442.0, 240.0)
const PORTRAIT: float = 50.0
const CAPTION_IDLE: String = "Left and Right choose a card. Enter or Space plays it."
const NAVIGATION_ACTIONS: Array[StringName] = [
	&"ui_left", &"ui_right", &"ui_up", &"ui_down", &"ui_accept", &"ui_focus_next", &"ui_focus_prev"
]

## Seconds a committed card takes to reach the trick. Zero moves at once.
@export var move_seconds: float = 0.35
## Seconds a card takes to rise, sink or close a gap in its hand.
@export var settle_seconds: float = 0.18:
	set(value):
		settle_seconds = value
		_update_durations()

var sound: TableSound = TableSound.new()
var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		if not is_node_ready():
			return
		_clear_effect()
		for card: Card in _cards.values():
			_reset_card(card)
		_update_durations()
		if value:
			for hand: CardHand in _hands.values():
				hand.arrange(0.0)
			_trick.arrange(0.0)

var _stopped: bool = false
var _effect: TrickEffect
var _hands: Dictionary[Hearts.Seat, CardHand] = {}
var _trick: CardHand
var _cards: Dictionary[StringName, Card] = {}
var _seats: Dictionary[StringName, Hearts.Seat] = {}
var _options: Dictionary[StringName, RuleResult] = {}
var _highlighted: Array[StringName] = []
var _plates: Dictionary[Hearts.Seat, Label] = {}
var _faces: Dictionary[Hearts.Seat, Portrait] = {}
var _score_labels: Dictionary[Hearts.Seat, Label] = {}
var _trick_labels: Array[Label] = []
var _caption_panel: PanelContainer
var _caption: Label
var _input_enabled: bool = false
var _generation: int = 0
var _last_focus_id: StringName = &""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not CardGlobal.has_layout(LessonCardData.FACE_LAYOUT):
		push_error(
			(
				(
					"Simple Cards has no layout '%s'. Run `just setup` so the editor import "
					+ "registers examples/shared/cards/card_face.tscn."
				)
				% LessonCardData.FACE_LAYOUT
			)
		)
	add_child(sound)
	_build_trick()
	for seat: Hearts.Seat in Hearts.seats():
		_build_seat(seat)
	_build_caption()


#region What the adapter asks for


## Replaces everything on the table with the snapshot.
func rebuild(view: TableSnapshot) -> void:
	_halt()
	_stopped = false
	sound.resume()
	_input_enabled = false
	_options.clear()
	_highlighted.clear()
	_cards.clear()
	_seats.clear()
	_last_focus_id = &""
	_trick.clear_and_free()
	for label: Label in _trick_labels:
		label.text = ""
		label.modulate = Color.WHITE
	for seat_view: TableSeatView in view.seats:
		var hand: CardHand = _hands[seat_view.seat]
		hand.clear_and_free()
		_set_interactive(hand, false)
		if seat_view.face_up:
			for card: PlayingCard in seat_view.cards:
				_deal(_make_card(card, seat_view.seat), hand)
		else:
			for _index: int in range(seat_view.card_count):
				_deal(_make_back(), hand)
	for play: TrickPlay in view.trick:
		_trick_labels[_trick.get_card_count()].text = HandText.seat_name(play.seat)
		_deal(_make_card(play.card, play.seat), _trick)
	for face: Portrait in _faces.values():
		face.mood = CharacterArt.Mood.CALM
	show_scores(view.scores)
	_show_caption("")
	table_rebuilt.emit()
	_fan()


## Raises exactly these cards and lowers every other card.
func set_highlights(card_ids: Array[StringName]) -> void:
	_highlighted = card_ids.duplicate()
	var changed: Array[CardContainer] = []
	var raised: Array[Card] = []
	for card_id: StringName in _cards:
		var card: Card = _cards[card_id]
		var on: bool = card_ids.has(card_id)
		if on:
			raised.append(card)
		if _apply_highlight(card, on):
			var container: CardContainer = card.get_parent() as CardContainer
			if container != null and not changed.has(container):
				changed.append(container)
	for container: CardContainer in changed:
		container.arrange(0.0 if _stopped or reduced_motion else settle_seconds)
	if not raised.is_empty():
		sound.play(TableSound.TICK, -17.0, 1.1)
	highlights_changed.emit(raised)


## Lets the learner pick. [param options] holds one result per learner card.
func enable_input(options: Array[RuleResult]) -> void:
	_options.clear()
	for option: RuleResult in options:
		if option.card == null or not _cards.has(option.card.id):
			continue
		_options[option.card.id] = option
		var card: Card = _cards[option.card.id]
		card.accessibility_name = HeartsRuleText.card_name(option.card)
		card.accessibility_description = (
			"%s. %s" % [HeartsRuleText.playability(option), HeartsRuleText.reason_text(option)]
		)
	_input_enabled = true
	_set_interactive(_hands[Hearts.Seat.LEARNER], true)
	_show_caption(CAPTION_IDLE)
	_focus_learner_card()


func lock_input() -> void:
	_input_enabled = false
	var focused: Card = get_viewport().gui_get_focus_owner() as Card if is_inside_tree() else null
	if focused != null and _cards.values().has(focused):
		focused.release_focus()
	for seat: Hearts.Seat in _hands:
		_set_interactive(_hands[seat], false)
	for card_id: StringName in _options:
		if _cards.has(card_id):
			var card: Card = _cards[card_id]
			card.accessibility_description = ""
	_options.clear()
	_show_caption("")


## Moves one card to the trick, then emits [signal play_finished] with the
## same token. A card that is not on the table still answers, so a lesson
## cannot stall on the table.
func play_card(token: int, seat: Hearts.Seat, card_id: StringName) -> void:
	var card: Card = _cards.get(card_id)
	if card == null or card.get_parent() == _trick:
		push_error("TableBoard: %s is not in a hand to be played." % card_id)
		play_finished.emit(token)
		return
	_apply_highlight(card, false)
	_trick_labels[mini(_trick.get_card_count(), _trick_labels.size() - 1)].text = (
		HandText.seat_name(seat)
	)
	var generation: int = _generation
	play_started.emit(card, seat)
	if generation != _generation:
		return
	_reset_card(card)
	sound.play(TableSound.SLIDE)
	var config: Card.MoveConfig = Card.MoveConfig.new(0.0 if reduced_motion else move_seconds)
	config.position_callable = CardFlight.travel.bind(1.0)
	card.move_completed.connect(_on_play_landed.bind(token, seat, _generation), CONNECT_ONE_SHOT)
	card.move_to(_trick, config)


func clear_trick() -> void:
	var leaving: Array[Card] = _trick.get_cards()
	var generation: int = _generation
	trick_clearing.emit(leaving)
	if generation != _generation:
		return
	sound.play(TableSound.FAN, -8.0, 0.82)
	if _effect != null:
		_effect.sweep(leaving)
	for card: Card in leaving:
		var data: LessonCardData = card.card_data as LessonCardData
		if data != null and data.playing_card != null:
			_cards.erase(data.playing_card.id)
			_seats.erase(data.playing_card.id)
	_trick.clear_and_free()
	for label: Label in _trick_labels:
		label.text = ""
		label.modulate = Color.WHITE


## Shows one total per seat, in [enum Hearts.Seat] order.
func show_scores(scores: Array[int]) -> void:
	for seat: Hearts.Seat in Hearts.seats():
		if seat < scores.size():
			_score_labels[seat].text = HeartsRuleText.points_text(scores[seat])


#endregion

#region What tests and the screenshot driver read


func hand_card_ids(seat: Hearts.Seat) -> Array[StringName]:
	return _ids_in(_hands[seat])


func trick_card_ids() -> Array[StringName]:
	return _ids_in(_trick)


func highlighted_ids() -> Array[StringName]:
	return _highlighted.duplicate()


func card_node(card_id: StringName) -> Card:
	var card: Card = _cards.get(card_id)
	return card


func is_input_enabled() -> bool:
	return _input_enabled


## The card that has keyboard focus, or an empty name.
func focused_card_id() -> StringName:
	var focused: Card = get_viewport().gui_get_focus_owner() as Card
	if focused == null:
		return &""
	var data: LessonCardData = focused.card_data as LessonCardData
	return data.playing_card.id if data != null and data.playing_card != null else &""


func caption_text() -> String:
	return _caption.text if _caption_panel.visible else ""


func score_text(seat: Hearts.Seat) -> String:
	return _score_labels[seat].text


func trick_label_texts() -> Array[String]:
	var texts: Array[String] = []
	for label: Label in _trick_labels:
		texts.append(label.text)
	return texts


#endregion


func _exit_tree() -> void:
	_halt()


## Stops every flight, effect and sound and puts each card down in its
## place, as if all motion had ended. Nothing is reported for a flight cut
## short: [signal play_landed] and [signal play_finished] stay silent. The
## table is quiet until it is rebuilt.
func cancel_motion() -> void:
	_halt()
	# A card cut off in the air is already a child of its new container.
	# Arranging with no duration moves it to its slot and restores the
	# order the container draws its cards in.
	for hand: CardHand in _hands.values():
		hand.arrange(0.0)
	_trick.arrange(0.0)


func _halt() -> void:
	_stopped = true
	_generation += 1
	sound.halt()
	_clear_effect()
	for card: Card in _cards.values():
		card.kill_all_tweens()
		_reset_card(card)


func _update_durations() -> void:
	var seconds: float = 0.0 if reduced_motion else settle_seconds
	for hand: CardHand in _hands.values():
		hand.card_move_duration = seconds
	if _trick != null:
		_trick.card_move_duration = seconds


func _clear_effect() -> void:
	if is_instance_valid(_effect):
		_effect.free()
	_effect = null
	position = Vector2.ZERO


func _reset_card(card: Card) -> void:
	card.scale = Vector2.ONE
	card.rotation = 0.0
	var face: LessonCardFace = card.get_layout() as LessonCardFace
	if face != null:
		face.reset_motion()
		face.still = reduced_motion


func _fan() -> void:
	if reduced_motion or settle_seconds <= 0.0:
		return
	sound.play(TableSound.FAN, -12.0)
	var index: int = 0
	for seat: Hearts.Seat in _hands:
		var hand: CardHand = _hands[seat]
		hand.arrange(0.0)
		for card: Card in hand.get_cards():
			var face: LessonCardFace = card.get_layout() as LessonCardFace
			if face != null:
				face.deal_from = TRICK_ORIGIN + Vector2(150, 0) - hand.position - card.position
				face.deal_time = -0.011 * index
			index += 1


func react(_step: int, line: LessonLine) -> void:
	if line.key == LessonLine.REFUSAL_MUST_FOLLOW and line.card != null:
		sound.play(TableSound.REFUSE, -9.0, 0.78)
		var refused: Card = card_node(line.card.id)
		if refused != null and not reduced_motion:
			var face: LessonCardFace = refused.get_layout() as LessonCardFace
			if face != null:
				face.refusal = 0.25
	if line.trick_result == null:
		return
	var winner: Card = card_node(line.trick_result.winning_card.id)
	if winner != null:
		var index: int = _trick.get_card_index(winner)
		if index >= 0:
			var seat: Hearts.Seat = line.trick_result.winner
			var verb: String = "win" if Hearts.is_learner(seat) else "wins"
			_trick_labels[index].text = "%s %s" % [HandText.seat_name(seat), verb]
			_trick_labels[index].modulate = TableSkin.worn().accent
		var face: LessonCardFace = winner.get_layout() as LessonCardFace
		if face != null:
			face.winner = true
			face.queue_redraw()
	for seat: Hearts.Seat in _faces:
		var hurt: bool = seat == line.trick_result.winner and line.trick_result.points > 0
		_faces[seat].mood = CharacterArt.Mood.RUEFUL if hurt else CharacterArt.Mood.PLEASED
	if line.key == LessonLine.RESULT_QUEEN_TAKEN:
		sound.play(TableSound.QUEEN, -5.0, 0.68)
		sound.play(TableSound.PLACE, -9.0, 0.55)
	if not reduced_motion:
		_effect = TrickEffect.new()
		_effect.z_index = 100
		add_child(_effect)
		_effect.begin(self, line)


func _unhandled_input(event: InputEvent) -> void:
	# Simple Cards drops focus when the pointer leaves a card, which strands
	# the keyboard. The first navigation key puts focus back.
	if not _input_enabled or get_viewport().gui_get_focus_owner() != null:
		return
	for action: StringName in NAVIGATION_ACTIONS:
		if event.is_action_pressed(action):
			_focus_learner_card()
			get_viewport().set_input_as_handled()
			return


func _on_card_clicked(card: Card) -> void:
	if not _input_enabled:
		return
	var data: LessonCardData = card.card_data as LessonCardData
	if data == null or data.playing_card == null:
		return
	if _seats.get(data.playing_card.id, Hearts.Seat.WILLIAM) != Hearts.Seat.LEARNER:
		return
	card_picked.emit(data.playing_card.id)


func _on_card_focus_entered(card_id: StringName) -> void:
	if not _input_enabled or not _options.has(card_id):
		return
	_last_focus_id = card_id
	_show_caption(HeartsRuleText.card_description(_options[card_id]))


func _on_card_focus_exited(card_id: StringName) -> void:
	if _input_enabled and _last_focus_id == card_id:
		_show_caption(CAPTION_IDLE)


func _on_play_landed(card: Card, token: int, seat: Hearts.Seat, generation: int) -> void:
	if generation != _generation:
		return
	sound.play(TableSound.PLACE)
	play_landed.emit(card, seat)
	if generation == _generation:
		play_finished.emit(token)


func _focus_learner_card() -> void:
	if not is_inside_tree():
		return
	var target: Card = _cards.get(_last_focus_id)
	var hand: CardHand = _hands[Hearts.Seat.LEARNER]
	if target == null or target.get_parent() != hand:
		target = hand.get_card_at(0)
	if target != null:
		target.grab_focus()


## Returns true when the card's raised state changed.
func _apply_highlight(card: Card, on: bool) -> bool:
	var face: LessonCardFace = card.get_layout() as LessonCardFace
	if face != null:
		face.highlighted = on
	# A card in the trick is marked but stays level, clear of the seat names.
	var offset: Vector2 = RAISE if on and card.get_parent() != _trick else Vector2.ZERO
	if card.position_offset == offset:
		return false
	card.position_offset = offset
	return true


func _set_interactive(hand: CardHand, on: bool) -> void:
	hand.cards_focusable = on
	hand.mouse_behavior_recursive = (
		Control.MOUSE_BEHAVIOR_INHERITED if on else Control.MOUSE_BEHAVIOR_DISABLED
	)


func _make_card(card: PlayingCard, seat: Hearts.Seat) -> Card:
	var node: Card = Card.new(LessonCardData.new().show_card(card))
	node.undraggable = true
	node.card_id = card.id
	node.accessibility_name = HeartsRuleText.card_name(card)
	node.card_clicked.connect(_on_card_clicked)
	node.focus_entered.connect(_on_card_focus_entered.bind(card.id))
	node.focus_exited.connect(_on_card_focus_exited.bind(card.id))
	_cards[card.id] = node
	_seats[card.id] = seat
	return node


## A concealed card: no data, so no rank or suit exists on the node.
func _make_back() -> Card:
	var node: Card = Card.new()
	node.undraggable = true
	node.front_layout_name = LessonCardData.FACE_LAYOUT
	node.accessibility_name = "Face-down card"
	return node


func _deal(card: Card, container: CardContainer) -> void:
	card.move_to(container, Card.MoveConfig.new(0.0))
	_reset_card(card)


func _ids_in(container: CardContainer) -> Array[StringName]:
	var ids: Array[StringName] = []
	for card: Card in container.get_cards():
		var data: LessonCardData = card.card_data as LessonCardData
		if data != null and data.playing_card != null:
			ids.append(data.playing_card.id)
	return ids


func _show_caption(text: String) -> void:
	_caption.text = text
	_caption_panel.visible = not text.is_empty()


#region Building the nodes


func _build_seat(seat: Hearts.Seat) -> void:
	var wide: bool = seat == Hearts.Seat.WILLIAM or seat == Hearts.Seat.LEARNER
	var spacing: float = WIDE_SPACING if wide else SIDE_SPACING
	var hand: CardHand = _make_hand(HAND_ORIGINS[seat], spacing, LineShape.Alignment.CENTER)
	hand.name = "Hand%s" % HandText.seat_name(seat)
	hand.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_hands[seat] = hand
	var plate: Label = ExampleStyle.label(HandText.seat_name(seat), 24, true)
	var score: Label = ExampleStyle.label("", 17)
	score.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	var origin: Vector2 = HAND_ORIGINS[seat]
	if wide:
		# Name and score sit to the left of a top or bottom hand.
		plate.position = origin + Vector2(-196.0, 34.0)
		plate.size = Vector2(176.0, 32.0)
		plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score.position = origin + Vector2(-196.0, 66.0)
		score.size = Vector2(176.0, 24.0)
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		# Name and score sit above a side hand, clear of a raised card.
		plate.position = origin + Vector2(2.0 + PORTRAIT + 12.0, -80.0)
		var bold: Font = TableSkin.worn().interface_bold_font
		var width: float = bold.get_string_size(plate.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24).x
		score.position = plate.position + Vector2(maxf(88.0, width + 12.0), 7.0)
	add_child(plate)
	add_child(score)
	if not Hearts.is_learner(seat):
		var face: Portrait = Portrait.new(HandText.seat_name(seat), PORTRAIT * 0.5)
		face.position = plate.position + Vector2(18.0 if wide else -PORTRAIT - 14.0, -10.0)
		add_child(face)
		_faces[seat] = face
	_plates[seat] = plate
	_score_labels[seat] = score


func _build_trick() -> void:
	_trick = _make_hand(TRICK_ORIGIN, WIDE_SPACING, LineShape.Alignment.BEGIN)
	_trick.name = "Trick"
	_trick.custom_minimum_size = Vector2(3.0 * WIDE_SPACING + CARD_SIZE.x, CARD_SIZE.y)
	var mat: StyleBoxFlat = StyleBoxFlat.new()
	mat.bg_color = Color(0.0, 0.0, 0.0, 0.2)
	mat.set_corner_radius_all(12)
	mat.set_expand_margin_all(10.0)
	mat.expand_margin_top = 52.0
	_trick.add_theme_stylebox_override("panel", mat)
	for index: int in range(Hearts.SEAT_COUNT):
		var label: Label = ExampleStyle.label("", 17)
		label.position = TRICK_ORIGIN + Vector2(index * WIDE_SPACING, -48.0)
		label.size = Vector2(CARD_SIZE.x, 22.0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(label)
		_trick_labels.append(label)


func _make_hand(origin: Vector2, spacing: float, alignment: LineShape.Alignment) -> CardHand:
	var hand: CardHand = CardHand.new()
	var shape: LineShape = LineShape.new(0.0, 3.0 * spacing + CARD_SIZE.x, spacing)
	shape.alignment = alignment
	hand.shape = shape
	hand.enable_reordering = false
	hand.card_move_duration = 0.0 if reduced_motion else settle_seconds
	hand.position = origin
	_set_interactive(hand, false)
	add_child(hand)
	return hand


func _build_caption() -> void:
	_caption_panel = PanelContainer.new()
	_caption_panel.name = "FocusCaption"
	_caption_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_panel.add_theme_stylebox_override("panel", ExampleStyle.panel_box(1))
	_caption_panel.position = HAND_ORIGINS[Hearts.Seat.LEARNER] + Vector2(428.0, 14.0)
	_caption_panel.custom_minimum_size = Vector2(390.0, 106.0)
	_caption_panel.size = Vector2(390.0, 106.0)
	_caption = ExampleStyle.label("", 21)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption_panel.add_child(_caption)
	_caption_panel.hide()
	add_child(_caption_panel)

#endregion
