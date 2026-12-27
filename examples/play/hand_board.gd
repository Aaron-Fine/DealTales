# SPDX-License-Identifier: MPL-2.0
class_name HandBoard
extends Control
## The Simple Cards nodes of a full hand: the learner's thirteen cards along
## the bottom edge, a compact fan for each other seat and the trick in the
## middle.
##
## The board draws what [HandTable] tells it and reports what the learner
## did. It never decides whether a play or a pass is legal, never moves a
## card on its own and holds no score. A pick by pointer and a pick by Enter
## or Space both arrive through [signal Card.card_clicked].
##
## An open seat holds small face-up cards. A concealed seat holds
## [CardTable.CardBack] nodes and nothing else: no card of a hand the
## audience may not see is ever made. The card such a seat plays is made
## when the session announces the play.
##
## The learner's cards stand whole above the bottom edge, each showing its
## rank and suit in the strip its neighbour leaves free. A card rises when
## it may be played, is chosen or has focus, and it rises in its place:
## Simple Cards would lift the focused card over its neighbours, and the
## board puts it back in its layer, so no card ever covers the index of
## the next. A card that rises under the pointer stays under the pointer.
##
## Pace: bots play one card at a time. [member fast] shortens every wait,
## [member skipping] removes them until the learner must act, and
## [member reduced_motion] moves cards at once but keeps the waits, so play
## still reads one card at a time.

## The learner activated one of their cards while a play was asked for.
signal card_picked(card_id: StringName)
## The learner confirmed the cards chosen to pass.
signal pass_offered(card_ids: Array[StringName])
## The move started by [method play_card] has ended.
signal play_finished(token: int)
## The exchange started by [method pass_cards] has ended.
signal pass_finished(token: int)
## The sweep started by [method collect] has ended.
signal collect_finished(token: int)
## Hook: a committed card leaves a hand for the trick. It is public now.
## Emitted before the card starts to move, so a listener may still set the
## pace of this flight. A listener may also restart or close the session:
## the board then drops the play it was starting.
signal card_played(card_id: StringName, seat: Hearts.Seat)
## Hook: the table was cleared and dealt anew, by a start, a next hand or a
## restart. Nothing of the hand before is on it.
signal table_rebuilt
## The sentence about the focused card changed. Empty when there is none.
signal caption_changed(text: String)

enum Mode { LOCKED = 0, PLAY = 1, PASS = 2 }

const CARD_SIZE: Vector2 = Vector2(96.0, 134.0)
const MINI_SIZE: Vector2 = Vector2(48.0, 67.0)
const HAND_SIZE: int = 13
const LEARNER_SPACING: float = 62.0
## How much a hand is bent. A concealed hand is held as people hold one. A
## hand that is open lies flatter, so that every index can be read.
const LEARNER_RADIUS: float = 4200.0
const OPEN_SPACING: float = 21.0
const OPEN_RADIUS: float = 900.0
const CLOSED_SPACING: float = 11.0
const CLOSED_RADIUS: float = 130.0
## The middle of each seat's hand: the place of its cards, of its tricks
## and of its effects.
const SEAT_ANCHORS: Dictionary[Hearts.Seat, Vector2] = {
	Hearts.Seat.WILLIAM: Vector2(640.0, 224.0),
	Hearts.Seat.EMILY: Vector2(1040.0, 312.0),
	Hearts.Seat.LEARNER: Vector2(640.0, 632.0),
	Hearts.Seat.JAMES: Vector2(240.0, 312.0),
}
## The hands follow the edge of the round table.
const SEAT_TURNS: Dictionary[Hearts.Seat, float] = {
	Hearts.Seat.WILLIAM: 0.0,
	Hearts.Seat.EMILY: 0.15,
	Hearts.Seat.LEARNER: 0.0,
	Hearts.Seat.JAMES: -0.15,
}
## The learner's cards are gone by then, and the score covers the rest.
const MOON_AT: Vector2 = Vector2(640.0, 604.0)
const TRICK_CENTER: Vector2 = Vector2(640.0, 362.0)
const TRICK_SCALE: float = 0.8
## Half the height of the heart that breaks beside the table's facts.
const HEART_REACH: float = 20.0
const RAISE_LEGAL: float = -12.0
const RAISE_CHOSEN: float = -18.0
const RAISE_FOCUS: float = -24.0
const FAST_FACTOR: float = 0.4
const CAPTION_PLAY: String = "Left and Right choose a card. Enter or Space plays it."
const CAPTION_PASS: String = "Enter or Space chooses a card, again to put it back. P passes."
const TAG_PASS: String = "PASS"
const TAG_NEW: String = "NEW"
const NAVIGATION_ACTIONS: Array[StringName] = [
	&"ui_left", &"ui_right", &"ui_up", &"ui_down", &"ui_accept", &"ui_focus_next", &"ui_focus_prev"
]

## Seconds a played card is in the air.
@export var move_seconds: float = 0.3
## Seconds between a card landing and the next thing happening.
@export var beat_seconds: float = 0.16
## Seconds a finished trick lies on the table before it is swept away.
@export var hold_seconds: float = 0.8
## Seconds a sweep or a pass is in the air.
@export var sweep_seconds: float = 0.34
## Seconds the received cards are shown before play starts.
@export var received_seconds: float = 0.9
## Seconds between two cards of the deal. The deal takes 52 of these.
@export var deal_stagger: float = 0.011
## Seconds a card takes to rise, sink or close a gap in its hand.
@export var settle_seconds: float = 0.14:
	set(value):
		settle_seconds = value
		_update_durations()

var sound: TableSound = TableSound.new()
var fx: TableFx = TableFx.new()
var fast: bool = false:
	set(value):
		fast = value
		fx.fast = value
## True from a skip request until the learner must act again.
var skipping: bool = false
## True while the cards of a new deal are still arriving. The hand takes no
## input until they have.
var dealing: bool = false
## What the learner's hand is taking: nothing, a play or a pass.
var input_mode: Mode = Mode.LOCKED
## The public reminders switch also controls the pass preview.
var preview_pass: bool = true:
	set(value):
		if preview_pass == value:
			return
		preview_pass = value
		if input_mode == Mode.PASS:
			if _focus_id != &"":
				_on_card_focus_entered(_focus_id)
			else:
				caption_changed.emit(_idle_caption())
## Whether a card that may not be played is grayed. A card refused says
## why either way.
var dims_cards: bool = true:
	set(value):
		dims_cards = value
		for id: StringName in _options:
			_face(_cards[id]).dimmed = value and not _options[id].allowed
var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		if not is_node_ready():
			return
		fx.clear()
		for card: Card in _all_cards():
			_reset_card(card)
		_update_durations()

## True while something covers the table: the rules page or the last
## trick. Nothing here then takes a key, a click or keyboard focus,
## whatever the session opens meanwhile. When the cover goes, the keyboard
## returns to the learner's cards if they are waiting for a choice.
var covered: bool = false:
	set(value):
		if covered == value:
			return
		covered = value
		if not is_node_ready():
			return
		if value:
			_drop_focus()
			focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
			mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		else:
			focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
			mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
			if input_mode != Mode.LOCKED and not dealing:
				_focus_learner_card()

## Read by tests and the scripted run. The card that is on its way to the
## trick, or an empty name.
var flying_card_id: StringName:
	get:
		return _flying_id

var _stopped: bool = false
var _generation: int = 0
var _waits: Array[Tween] = []
var _hands: Dictionary[Hearts.Seat, CardHand] = {}
var _trick: CardHand
var _trick_shape: SeatCrossShape = SeatCrossShape.new()
var _ring: TrickRing = TrickRing.new()
var _cards: Dictionary[StringName, Card] = {}
var _options: Dictionary[StringName, RuleResult] = {}
var _highlighted: Array[StringName] = []
var _selected: Array[StringName] = []
var _received: Array[StringName] = []
var _focus_id: StringName = &""
var _last_focus_id: StringName = &""
var _pass_button: Button
## The card a play has taken out of its hand and not yet sent on its way.
## It exists only while [signal card_played] is being emitted.
var _launching: Card
var _flying_id: StringName = &""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for layout: StringName in [LessonCardData.FACE_LAYOUT, LessonCardData.MINI_LAYOUT]:
		if not CardGlobal.has_layout(layout):
			push_error("Simple Cards has no layout '%s'. Run `just setup`." % layout)
	add_child(sound)
	for seat: Hearts.Seat in [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]:
		_hands[seat] = _make_hand(seat)
	_ring.name = "TrickRing"
	_ring.position = TRICK_CENTER
	add_child(_ring)
	_trick = CardHand.new()
	_trick.name = "Trick"
	_trick.shape = _trick_shape
	_trick.position = TRICK_CENTER
	_prepare(_trick)
	_hands[Hearts.Seat.LEARNER] = _make_hand(Hearts.Seat.LEARNER)
	_build_pass_button()
	fx.name = "TableFx"
	fx.z_index = 100
	add_child(fx)


#region What the adapter asks for


## Replaces everything on the table with the snapshot and deals it in.
func rebuild(view: TableSnapshot) -> void:
	_halt()
	_stopped = false
	sound.resume()
	skipping = false
	_fill(view)
	_deal_in()
	# A listener may rebuild the table again. Each emit is then the last
	# thing this call does.
	var generation: int = _generation
	caption_changed.emit("")
	if generation == _generation:
		table_rebuilt.emit()


## Marks exactly these cards. A marked card in the learner's hand rises.
func set_highlights(card_ids: Array[StringName]) -> void:
	_highlighted = card_ids.duplicate()
	for card_id: StringName in _cards:
		var face: LessonCardFace = _cards[card_id].get_layout() as LessonCardFace
		if face != null:
			face.highlighted = card_ids.has(card_id)
	_refresh_offsets()


## Lets the learner pick a card to play. [param options] holds one result
## per learner card.
func enable_play_input(options: Array[RuleResult]) -> void:
	_options.clear()
	for option: RuleResult in options:
		if option.card == null or not _cards.has(option.card.id):
			continue
		_options[option.card.id] = option
		var card: Card = _cards[option.card.id]
		card.accessibility_description = (
			"%s. %s" % [HeartsRuleText.playability(option), HeartsRuleText.reason_text(option)]
		)
		_face(card).dimmed = dims_cards and not option.allowed
	_open(Mode.PLAY)


## Lets the learner choose cards to pass. The session judges the offer.
func enable_pass_input() -> void:
	_selected.clear()
	_pass_button.show()
	_describe_pass()
	_open(Mode.PASS)


func lock_input() -> void:
	input_mode = Mode.LOCKED
	_drop_focus()
	_pass_button.hide()
	_set_interactive(false)
	for card: Card in _hands[Hearts.Seat.LEARNER].get_cards():
		card.accessibility_description = ""
		_face(card).dimmed = false
		if _face(card).tag == TAG_PASS:
			_face(card).tag = ""
	_options.clear()
	_selected.clear()
	_focus_id = &""
	_refresh_offsets()
	caption_changed.emit("")


## Moves one card to the trick, waits a beat and emits
## [signal play_finished] with the same token. A bot's card leaves its fan
## here: the small card or the card back goes and the played card is made.
func play_card(token: int, seat: Hearts.Seat, card: PlayingCard) -> void:
	var node: Card = _cards.get(card.id)
	if not Hearts.is_learner(seat):
		node = _leave_fan(seat, node, card)
	if node == null or node.get_parent() == _trick:
		push_error("HandBoard: %s is not in a hand to be played." % card.id)
		play_finished.emit(token)
		return
	_face(node).highlighted = false
	_face(node).tag = ""
	node.position_offset = Vector2.ZERO
	if Hearts.is_learner(seat):
		_reset_card(node)
	sound.play(TableSound.SLIDE, -11.0, randf_range(0.94, 1.08))
	_trick_shape.seats.append(seat)
	# A listener may restart or close the session from the hook. The table
	# was then halted, and maybe rebuilt, and this play is over: the card
	# was freed with the old table or put down by [method cancel_motion].
	var generation: int = _generation
	_launching = node
	card_played.emit(card.id, seat)
	if generation != _generation:
		return
	_launching = null
	_flying_id = card.id
	var config: Card.MoveConfig = Card.MoveConfig.new(_motion(move_seconds))
	config.position_callable = CardFlight.travel.bind(TRICK_SCALE)
	node.move_completed.connect(_on_play_landed.bind(token, generation), CONNECT_ONE_SHOT)
	node.move_to(_trick, config)


## Sends the learner's cards on their way, shows backs travelling between
## the seats, then shows [param after] with the received cards marked.
func pass_cards(token: int, view: PassView) -> void:
	var leaving: Array[Card] = []
	for card: PlayingCard in view.given(Hearts.Seat.LEARNER):
		if _cards.has(card.id):
			leaving.append(_cards[card.id])
	var seconds: float = _motion(sweep_seconds)
	if seconds > 0.0:
		sound.play(TableSound.FAN, -9.0, 1.15)
		fx.sweep(leaving, SEAT_ANCHORS[view.target(Hearts.Seat.LEARNER)], seconds)
		for seat: Hearts.Seat in _hands:
			if not Hearts.is_learner(seat):
				var to: Vector2 = SEAT_ANCHORS[view.target(seat)]
				fx.backs(SEAT_ANCHORS[seat], to, view.count, seconds, TRICK_CENTER)
	for card: Card in leaving:
		card.hide()
	_after(seconds * 1.25, _show_received.bind(token, view))


## Holds the finished trick for a moment, sweeps it to its winner and emits
## [signal collect_finished] with the same token.
func collect(token: int, trick: TrickResult) -> void:
	for card_id: StringName in _received:
		if _cards.has(card_id):
			_face(_cards[card_id]).tag = ""
	_received.clear()
	_refresh_offsets()
	var winner: Card = _cards.get(trick.winning_card.id)
	if winner != null:
		_face(winner).winner = true
		_face(winner).queue_redraw()
	if trick.points > 0 and not reduced_motion and not skipping:
		var point: Vector2 = SEAT_ANCHORS[trick.winner] + Vector2(0.0, -8.0)
		if Hearts.is_learner(trick.winner):
			point = Vector2(1040, 540)
		fx.count(point, trick.points)
	if trick.queen_of_spades_taken():
		sound.play(TableSound.QUEEN, -5.0, 0.68)
		sound.play(TableSound.PLACE, -9.0, 0.55)
		var queen: Card = _queen_in_trick()
		if queen != null and not reduced_motion and not skipping:
			fx.burst(TRICK_CENTER + queen.position + queen.size * 0.5)
	_after(_wait(hold_seconds), _sweep.bind(token, trick.winner))


## Removes the trick from the table without a sweep.
func clear_trick() -> void:
	for card: Card in _trick.get_cards():
		_cards.erase(card.card_id)
	_empty_trick()


## The moon: a bigger effect and its own sound over the shooter's seat.
func celebrate_moon() -> void:
	sound.play(TableSound.QUEEN, -3.0, 0.5)
	sound.play(TableSound.FAN, -6.0, 0.6)
	sound.play(TableSound.TICK, -8.0, 1.6)
	if not reduced_motion:
		fx.moon(MOON_AT)


## Hearts are broken: a small heart splits at [param at], the place the
## table states the fact. See [method HudWords.hearts_fact_point].
func break_hearts(at: Vector2) -> void:
	sound.play(TableSound.REFUSE, -10.0, 1.3)
	if not reduced_motion and not skipping:
		fx.heart(fx.to_local(at), HEART_REACH)


## Public commentary alone triggers the reward or refusal.
func react(_step_id: int, line: LessonLine) -> void:
	if line.is_praise() and not skipping and not _stopped:
		sound.play(TableSound.QUEEN, -16.0, 1.45)
		sound.play(TableSound.TICK, -13.0, 1.82)
		if not reduced_motion:
			fx.praise(HandHud.PLATES[Hearts.Seat.LEARNER].get_center())
		return
	if not String(line.key).begins_with("refusal_"):
		return
	sound.play(TableSound.REFUSE, -9.0, 0.78)
	var refused: Card = _cards.get(line.card.id) if line.card != null else null
	if refused != null and not reduced_motion:
		_face(refused).refusal = 0.25


## Stops every flight, wait, effect and sound and puts each card down in
## its place. Nothing is reported for what was cut short. The table is
## quiet until it is rebuilt.
func cancel_motion() -> void:
	_halt()
	# A card caught between its hand and the trick was already played.
	if is_instance_valid(_launching) and not _launching.is_queued_for_deletion():
		_put(_launching, _trick)
	_launching = null
	for hand: CardHand in _hands.values():
		hand.arrange(0.0)
	_trick.arrange(0.0)


#endregion

#region What tests and the scripted run read


## The face-up cards of a seat, in hand order. Empty for a concealed seat.
func hand_card_ids(seat: Hearts.Seat) -> Array[StringName]:
	return _ids_in(_hands[seat])


## Every node in a seat's hand, face up or not.
func hand_nodes(seat: Hearts.Seat) -> Array[Card]:
	return _hands[seat].get_cards()


func trick_card_ids() -> Array[StringName]:
	return _ids_in(_trick)


func highlighted_ids() -> Array[StringName]:
	return _highlighted.duplicate()


func selected_ids() -> Array[StringName]:
	return _selected.duplicate()


func card_node(card_id: StringName) -> Card:
	var card: Card = _cards.get(card_id)
	return card


## The learner card that has keyboard focus, or an empty name.
func focused_card_id() -> StringName:
	var focused: Card = get_viewport().gui_get_focus_owner() as Card
	if focused == null or focused.get_parent() != _hands[Hearts.Seat.LEARNER]:
		return &""
	return focused.card_id


#endregion


func _exit_tree() -> void:
	_halt()


func _unhandled_input(event: InputEvent) -> void:
	if input_mode == Mode.LOCKED or dealing or covered:
		return
	var key: InputEventKey = event as InputEventKey
	if input_mode == Mode.PASS and key != null and key.pressed and not key.echo:
		if key.keycode == KEY_P:
			get_viewport().set_input_as_handled()
			_offer_pass()
			return
	# Home and End jump to the ends of a hand of thirteen.
	if key != null and key.pressed and (key.keycode == KEY_HOME or key.keycode == KEY_END):
		var cards: Array[Card] = _hands[Hearts.Seat.LEARNER].get_cards()
		if not cards.is_empty():
			get_viewport().set_input_as_handled()
			cards[0 if key.keycode == KEY_HOME else cards.size() - 1].grab_focus()
		return
	# Simple Cards drops focus when the pointer leaves a card, which strands
	# the keyboard. The first navigation key puts focus back.
	if get_viewport().gui_get_focus_owner() != null:
		return
	for action: StringName in NAVIGATION_ACTIONS:
		if event.is_action_pressed(action):
			_focus_learner_card()
			get_viewport().set_input_as_handled()
			return


## Gives up keyboard focus if a learner card or the pass button has it.
func _drop_focus() -> void:
	var focused: Card = get_viewport().gui_get_focus_owner() as Card if is_inside_tree() else null
	if focused != null and focused.get_parent() == _hands[Hearts.Seat.LEARNER]:
		focused.release_focus()
	if _pass_button.has_focus():
		_pass_button.release_focus()


func _halt() -> void:
	_stopped = true
	_generation += 1
	_flying_id = &""
	dealing = false
	for wait: Tween in _waits:
		wait.kill()
	_waits.clear()
	sound.halt()
	fx.clear()
	for card: Card in _all_cards():
		card.kill_all_tweens()
		_reset_card(card)


func _all_cards() -> Array[Card]:
	var found: Array[Card] = []
	for hand: CardHand in _hands.values():
		found.append_array(hand.get_cards())
	if _trick != null:
		found.append_array(_trick.get_cards())
	if is_instance_valid(_launching) and _launching.get_parent() == self:
		found.append(_launching)
	return found


## A wait of the given length at the current pace.
func _wait(seconds: float) -> float:
	if skipping:
		return 0.0
	return seconds * (FAST_FACTOR if fast else 1.0)


## A motion of the given length: none at all with reduced motion.
func _motion(seconds: float) -> float:
	return 0.0 if reduced_motion else _wait(seconds)


## Calls [param done] after the wait, unless the table was halted first.
func _after(seconds: float, done: Callable) -> void:
	if seconds <= 0.0:
		done.call()
		return
	var wait: Tween = create_tween()
	wait.tween_interval(seconds)
	wait.tween_callback(done)
	_waits = _waits.filter(func(old: Tween) -> bool: return old.is_valid() and old.is_running())
	_waits.append(wait)


func _fill(view: TableSnapshot) -> void:
	input_mode = Mode.LOCKED
	_options.clear()
	_highlighted.clear()
	_selected.clear()
	_received.clear()
	_cards.clear()
	_focus_id = &""
	_last_focus_id = &""
	_pass_button.hide()
	_empty_trick()
	# A card of the old table that was in no hand and not yet in the trick.
	_launching = null
	for stray: Node in get_children():
		if stray is Card:
			remove_child(stray)
			stray.queue_free()
	for seat_view: TableSeatView in view.seats:
		var hand: CardHand = _hands[seat_view.seat]
		hand.clear_and_free()
		hand.shape = _fan_of(seat_view.seat, seat_view.face_up)
		var layout: StringName = LessonCardData.MINI_LAYOUT
		if Hearts.is_learner(seat_view.seat):
			layout = LessonCardData.FACE_LAYOUT
		if seat_view.face_up:
			for card: PlayingCard in seat_view.cards:
				var node: Card = _make_card(card, layout)
				_put(node, hand)
				if Hearts.is_learner(seat_view.seat):
					_watch_focus(node)
		else:
			for _index: int in range(seat_view.card_count):
				_put(_make_back(), hand)
	for play: TrickPlay in view.trick:
		_trick_shape.seats.append(play.seat)
		_put(_make_card(play.card, LessonCardData.FACE_LAYOUT), _trick)
	_ring.winning = _winning_seat()
	_set_interactive(false)


func _deal_in() -> void:
	if reduced_motion or deal_stagger <= 0.0:
		return
	sound.play(TableSound.FAN, -12.0)
	for hand: CardHand in _hands.values():
		hand.arrange(0.0)
	var index: int = 0
	for round_index: int in range(HAND_SIZE):
		for seat: Hearts.Seat in _hands:
			var hand: CardHand = _hands[seat]
			if round_index >= hand.get_card_count():
				continue
			var card: Card = hand.get_card_at(round_index)
			var away: Vector2 = TRICK_CENTER - card.position - card.size * 0.5
			_face(card).deal_from = away.rotated(-card.rotation)
			_face(card).deal_time = -_wait(deal_stagger) * index
			index += 1
	dealing = true
	_after(_wait(deal_stagger) * index + 0.3, _on_dealt)


func _on_dealt() -> void:
	dealing = false
	if input_mode != Mode.LOCKED:
		_set_interactive(true)
		_focus_learner_card()


func _open(mode: Mode) -> void:
	input_mode = mode
	_refresh_offsets()
	skipping = false
	if dealing:
		return
	_set_interactive(true)
	# Focus changes the caption, and a listener to that may rebuild the table.
	var generation: int = _generation
	_focus_learner_card()
	if generation == _generation and get_viewport().gui_get_focus_owner() == null:
		caption_changed.emit(_idle_caption())


func _idle_caption() -> String:
	if input_mode == Mode.PASS:
		var preview: String = _pass_preview()
		return CAPTION_PASS if preview.is_empty() else "P passes." + preview
	return CAPTION_PLAY


func _pass_preview() -> String:
	if not preview_pass or _selected.is_empty() or input_mode != Mode.PASS:
		return ""
	var left: Array[int] = [0, 0, 0, 0]
	var given: Array[int] = [0, 0, 0, 0]
	for id: StringName in hand_card_ids(Hearts.Seat.LEARNER):
		var suit: PlayingCard.Suit = PlayingCard.from_id(id).suit
		if _selected.has(id):
			given[suit] += 1
		else:
			left[suit] += 1
	var emptied: PackedStringArray = []
	for suit: PlayingCard.Suit in PlayingCard.all_suits():
		if given[suit] > 0 and left[suit] == 0:
			emptied.append(HeartsRuleText.suit_name(suit))
	if not emptied.is_empty():
		return "   ·   Before receiving, no " + " or ".join(emptied) + "."
	return "   ·   Spades before receiving: %d." % left[PlayingCard.Suit.SPADES]


func _on_card_clicked(card: Card) -> void:
	if dealing or covered or card.get_parent() != _hands[Hearts.Seat.LEARNER]:
		return
	if input_mode == Mode.PLAY:
		card_picked.emit(card.card_id)
	elif input_mode == Mode.PASS:
		_toggle_pass(card)


func _toggle_pass(card: Card) -> void:
	if _selected.has(card.card_id):
		_selected.erase(card.card_id)
	else:
		_selected.append(card.card_id)
	_face(card).tag = TAG_PASS if _selected.has(card.card_id) else ""
	sound.play(TableSound.TICK, -15.0, 1.2 if _selected.has(card.card_id) else 0.9)
	_describe_pass()
	_refresh_offsets()
	_on_card_focus_entered(card.card_id)


func _describe_pass() -> void:
	for card: Card in _hands[Hearts.Seat.LEARNER].get_cards():
		var chosen: bool = _selected.has(card.card_id)
		card.accessibility_description = "Chosen to pass." if chosen else "Not chosen."
	_pass_button.text = (
		"Pass %d chosen (P)" % _selected.size() if not _selected.is_empty() else "Pass (P)"
	)


func _offer_pass() -> void:
	if input_mode != Mode.PASS or dealing or covered:
		return
	var offer: Array[StringName] = _selected.duplicate()
	pass_offered.emit(offer)


func _show_received(token: int, view: PassView) -> void:
	_fill(view.after)
	for card: PlayingCard in view.received(Hearts.Seat.LEARNER):
		if _cards.has(card.id):
			_received.append(card.id)
			var face: LessonCardFace = _face(_cards[card.id])
			face.tag = TAG_NEW
			if _motion(received_seconds) >= 0.3:
				face.deal_from = Vector2.UP * 14.0
				face.deal_time = 0.0
	_refresh_offsets()
	if not _received.is_empty():
		sound.play(TableSound.PLACE, -8.0, 1.1)
	var generation: int = _generation
	caption_changed.emit("")
	if generation == _generation:
		_after(_wait(received_seconds), pass_finished.emit.bind(token))


func _sweep(token: int, winner: Hearts.Seat) -> void:
	var seconds: float = _motion(sweep_seconds)
	sound.play(TableSound.FAN, -9.0, 0.82)
	if seconds > 0.0:
		fx.sweep(_trick.get_cards(), SEAT_ANCHORS[winner], seconds)
	clear_trick()
	_after(seconds, collect_finished.emit.bind(token))


func _empty_trick() -> void:
	_trick.clear_and_free()
	_trick_shape.seats.clear()
	_ring.winning = -1


## The seat whose card is the highest of the suit led, or -1 before a lead.
func _winning_seat() -> int:
	var best: PlayingCard = null
	var seat: int = -1
	var cards: Array[Card] = _trick.get_cards()
	for index: int in range(mini(cards.size(), _trick_shape.seats.size())):
		var data: LessonCardData = cards[index].card_data as LessonCardData
		var card: PlayingCard = data.playing_card if data != null else null
		if card == null:
			continue
		if best == null or (card.suit == best.suit and card.rank > best.rank):
			best = card
			seat = _trick_shape.seats[index]
	return seat


func _queen_in_trick() -> Card:
	for card: Card in _trick.get_cards():
		var data: LessonCardData = card.card_data as LessonCardData
		if data != null and data.playing_card != null and data.playing_card.is_queen_of_spades():
			return card
	return null


## Takes one node out of a bot's fan and returns the card it plays, placed
## where that node was. [param held] is the small face-up card, or null for
## a concealed seat, which gives up a card back.
func _leave_fan(seat: Hearts.Seat, held: Card, card: PlayingCard) -> Card:
	var hand: CardHand = _hands[seat]
	var leaving: Card = held
	if leaving == null or leaving.get_parent() != hand:
		leaving = hand.get_card_at(hand.get_card_count() - 1) if not hand.is_empty() else null
	var from: Vector2 = SEAT_ANCHORS[seat] - CARD_SIZE * 0.5
	if leaving != null:
		from = leaving.position + (MINI_SIZE - CARD_SIZE) * 0.5
		hand.remove_child(leaving)
		leaving.free()
	_cards.erase(card.id)
	var played: Card = _make_card(card, LessonCardData.FACE_LAYOUT)
	add_child(played)
	played.position = from
	# As small as the card that left the hand. It grows on its way.
	played.scale = Vector2.ONE * MINI_SIZE.x / CARD_SIZE.x
	return played


func _on_play_landed(card: Card, token: int, generation: int) -> void:
	if generation != _generation:
		return
	card.scale = Vector2.ONE * TRICK_SCALE
	_ring.winning = _winning_seat()
	_flying_id = &""
	sound.play(TableSound.PLACE, -10.0, randf_range(0.95, 1.05))
	_after(_wait(beat_seconds), play_finished.emit.bind(token))


## Connected once the card is in the hand, so this runs after the hand's
## own focus handling and can undo the lift it gives the focused card.
func _watch_focus(card: Card) -> void:
	card.focus_entered.connect(_on_card_focus_entered.bind(card.card_id))
	card.focus_exited.connect(_on_card_focus_exited.bind(card.card_id))


func _on_card_focus_entered(card_id: StringName) -> void:
	var focused: Card = _cards.get(card_id)
	var hand: CardHand = _hands[Hearts.Seat.LEARNER]
	if focused != null and focused.get_parent() == hand:
		focused.z_index = hand.get_cards().find(focused)
	if input_mode == Mode.LOCKED:
		return
	_focus_id = card_id
	_last_focus_id = card_id
	_refresh_offsets()
	var card: Card = _cards.get(card_id)
	if _options.has(card_id):
		caption_changed.emit(HeartsRuleText.card_description(_options[card_id]))
	elif card != null:
		caption_changed.emit(
			"%s. %s%s" % [card.accessibility_name, card.accessibility_description, _pass_preview()]
		)


func _on_card_focus_exited(card_id: StringName) -> void:
	if _focus_id != card_id:
		return
	_focus_id = &""
	_refresh_offsets()
	if input_mode != Mode.LOCKED:
		caption_changed.emit(_idle_caption())


func _focus_learner_card() -> void:
	if not is_inside_tree() or input_mode == Mode.LOCKED or covered:
		return
	var hand: CardHand = _hands[Hearts.Seat.LEARNER]
	var target: Card = _cards.get(_last_focus_id)
	if target == null or target.get_parent() != hand:
		target = hand.get_card_at(0)
		for card: Card in hand.get_cards():
			if _options.has(card.card_id) and _options[card.card_id].allowed:
				target = card
				break
	if target != null:
		target.grab_focus()


## How far each learner card stands above its place: most for the focused
## card, then a card chosen to pass, then a marked or newly received one.
func _refresh_offsets() -> void:
	var hand: CardHand = _hands[Hearts.Seat.LEARNER]
	var changed: bool = false
	for card: Card in hand.get_cards():
		var lift: float = 0.0
		# A received card stands up only until the learner must choose. From
		# then on a raised card always means a card that may be played.
		var arrived: bool = input_mode == Mode.LOCKED and _received.has(card.card_id)
		if _highlighted.has(card.card_id) or arrived:
			lift = RAISE_LEGAL
		if _selected.has(card.card_id):
			lift = RAISE_CHOSEN
		if _focus_id == card.card_id:
			lift = RAISE_FOCUS
		if card.position_offset.y != lift:
			card.position_offset = Vector2(0.0, lift)
			changed = true
	if changed:
		hand.arrange(0.0 if _stopped or reduced_motion else settle_seconds)


func _set_interactive(on: bool) -> void:
	var hand: CardHand = _hands[Hearts.Seat.LEARNER]
	hand.cards_focusable = on
	hand.mouse_behavior_recursive = (
		Control.MOUSE_BEHAVIOR_INHERITED if on else Control.MOUSE_BEHAVIOR_DISABLED
	)


func _update_durations() -> void:
	var seconds: float = 0.0 if reduced_motion else settle_seconds
	for hand: CardHand in _hands.values():
		hand.card_move_duration = seconds
	if _trick != null:
		_trick.card_move_duration = seconds


func _reset_card(card: Card) -> void:
	# A card at rest stands as its container has it: bent with its fan, or
	# small and a little askew in the trick.
	var holder: CardContainer = card.get_parent() as CardContainer
	card.scale = Vector2.ONE * (TRICK_SCALE if holder == _trick and _trick != null else 1.0)
	card.rotation_degrees = holder.get_card_target_rotation(card) if holder != null else 0.0
	var face: LessonCardFace = card.get_layout() as LessonCardFace
	if face != null:
		face.reset_motion()
		face.still = reduced_motion
		face.calm = true


func _face(card: Card) -> LessonCardFace:
	return card.get_layout() as LessonCardFace


func _make_card(card: PlayingCard, layout: StringName) -> Card:
	var node: Card = Card.new(LessonCardData.new().show_card(card, layout))
	node.undraggable = true
	node.card_id = card.id
	node.accessibility_name = HeartsRuleText.card_name(card)
	node.card_clicked.connect(_on_card_clicked)
	_cards[card.id] = node
	return node


## A concealed card: a [CardTable.CardBack] with no data, so no rank or
## suit exists on the node.
func _make_back() -> Card:
	var node: CardTable.CardBack = CardTable.CardBack.new()
	node.undraggable = true
	node.front_layout_name = LessonCardData.MINI_LAYOUT
	node.back_layout_name = LessonCardData.MINI_LAYOUT
	node.accessibility_name = "Face-down card"
	return node


func _put(card: Card, container: CardContainer) -> void:
	card.move_to(container, Card.MoveConfig.new(0.0))
	_reset_card(card)


func _ids_in(container: CardContainer) -> Array[StringName]:
	var ids: Array[StringName] = []
	for card: Card in container.get_cards():
		var data: LessonCardData = card.card_data as LessonCardData
		if data != null and data.playing_card != null:
			ids.append(data.playing_card.id)
	return ids


func _make_hand(seat: Hearts.Seat) -> CardHand:
	var hand: CardHand = CardHand.new()
	hand.shape = _fan_of(seat, true)
	hand.name = "Hand%s" % HandText.seat_name(seat)
	_prepare(hand)
	return hand


## How a seat holds its cards. The learner's hand never depends on how the
## others hold theirs.
func _fan_of(seat: Hearts.Seat, open: bool) -> FanShape:
	var middle: Vector2 = SEAT_ANCHORS[seat]
	if Hearts.is_learner(seat):
		return FanShape.new(LEARNER_SPACING, LEARNER_RADIUS, middle)
	if open:
		return FanShape.new(OPEN_SPACING, OPEN_RADIUS, middle, SEAT_TURNS[seat])
	return FanShape.new(CLOSED_SPACING, CLOSED_RADIUS, middle, SEAT_TURNS[seat])


func _prepare(hand: CardHand) -> void:
	hand.enable_reordering = false
	hand.card_move_duration = 0.0 if reduced_motion else settle_seconds
	hand.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	hand.cards_focusable = false
	hand.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	add_child(hand)


func _build_pass_button() -> void:
	_pass_button = ExampleStyle.button("Pass (P)", 18)
	_pass_button.name = "PassButton"
	_pass_button.position = Vector2(1080.0, 626.0)
	_pass_button.custom_minimum_size = Vector2(172.0, 46.0)
	_pass_button.pressed.connect(_offer_pass)
	_pass_button.hide()
	add_child(_pass_button)
