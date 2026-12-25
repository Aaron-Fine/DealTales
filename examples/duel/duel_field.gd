# SPDX-License-Identifier: MPL-2.0
class_name DuelField
extends Control
## The cards of a two-player table. A stage says where every card belongs
## and the field gets them there: a card that is still on the table moves,
## a new one comes from the pack and one that is gone leaves.
##
## A card that turns over is one node before and after. When the other
## side plays, one of its backs becomes that card, so it is seen to come
## from that hand. Nodes carry no card's name.

signal card_pressed(card: PlayingCard)
## A card face down was pressed: the stock. The key names its place.
signal back_pressed(key: StringName)

## Where new cards come from and where taken cards go, in this control.
var source: Vector2 = Vector2(560.0, 300.0)
var target: Vector2 = Vector2(560.0, -160.0)
## Cards jump instead of travelling.
var still: bool = false
var _cards: Dictionary[StringName, DuelCard] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Puts the table in the order given. Later spots lie on top.
func arrange(spots: Array[DuelSpot], seconds: float) -> void:
	var time: float = 0.0 if still else seconds
	var wanted: Dictionary[StringName, bool] = {}
	for spot: DuelSpot in spots:
		wanted[spot.key] = true
	var gone: Array[StringName] = []
	for key: StringName in _cards:
		if not wanted.has(key):
			gone.append(key)
	for index: int in range(spots.size()):
		var spot: DuelSpot = spots[index]
		var known: bool = _cards.has(spot.key)
		if not known:
			_take_over(gone, spot)
			if not _cards.has(spot.key):
				_add(spot)
		if known:
			# Only a card that is dealt waits for its turn.
			spot.delay = 0.0
		_cards[spot.key].still = still
		_cards[spot.key].take(spot, time)
		move_child(_cards[spot.key], index)
	for key: StringName in gone:
		_send_off(key, time)


## Takes every card away at once.
func clear() -> void:
	for made: DuelCard in _cards.values():
		remove_child(made)
		made.queue_free()
	_cards.clear()


func card_node(card: PlayingCard) -> DuelCard:
	return _cards.get(card.id) if card != null else null


## The cards face up on the table, in the order they lie.
func shown_cards() -> Array[PlayingCard]:
	var found: Array[PlayingCard] = []
	for child: Node in get_children():
		var made: DuelCard = child as DuelCard
		if made != null and made.card() != null and _cards.get(made.spot.key) == made:
			found.append(made.card())
	return found


func enabled_cards() -> Array[PlayingCard]:
	var found: Array[PlayingCard] = []
	for card: PlayingCard in shown_cards():
		if not _cards[card.id].disabled:
			found.append(card)
	return found


func is_moving() -> bool:
	for made: DuelCard in _cards.values():
		if made.is_moving():
			return true
	return false


## Finishes every movement now.
func land() -> void:
	for made: DuelCard in _cards.values():
		made.land()


## The card of [param cards] that lies furthest to the left, or to the
## right. Null for none.
func outermost(cards: Array[PlayingCard], left: bool) -> PlayingCard:
	var found: PlayingCard = null
	for card: PlayingCard in cards:
		if card_node(card) == null:
			continue
		var x: float = card_node(card).spot.at.x
		if found == null or (x < card_node(found).spot.at.x) == left:
			found = card
	return found


func focus_card(card: PlayingCard) -> void:
	var made: DuelCard = card_node(card)
	if made != null and made.focus_mode != Control.FOCUS_NONE:
		made.grab_focus()


## One card leaves a hidden place for an open one, or the other way: use
## its node for the new spot, so it is seen to turn over. A back that goes
## to another hidden place, such as a card laid away to the crib, moves
## there face down.
func _take_over(gone: Array[StringName], spot: DuelSpot) -> void:
	var found: StringName = &""
	for key: StringName in gone:
		if (_cards[key].card() == null) != (spot.card == null):
			found = key
			break
		if found == &"" and spot.card == null and _cards[key].card() == null:
			found = key
	if found == &"":
		return
	gone.erase(found)
	_cards[spot.key] = _cards[found]
	_cards.erase(found)
	spot.delay = 0.0


func _add(spot: DuelSpot) -> void:
	var made: DuelCard = DuelCard.new()
	made.name = "Card"
	made.start_from(
		spot.from if spot.from.is_finite() else source,
		spot.from_scale if spot.from_scale > 0.0 else spot.scale
	)
	made.pressed.connect(_on_pressed.bind(made))
	add_child(made)
	_cards[spot.key] = made


func _send_off(key: StringName, seconds: float) -> void:
	var made: DuelCard = _cards[key]
	_cards.erase(key)
	made.disabled = true
	made.focus_mode = Control.FOCUS_NONE
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if seconds <= 0.0:
		remove_child(made)
		made.queue_free()
		return
	made.stop()
	made.z_index = DuelCard.FLIGHT_Z
	var leave: Tween = made.create_tween().set_parallel()
	leave.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	leave.tween_property(made, "position", target, seconds * 1.3)
	leave.tween_property(made, "scale", Vector2.ONE * 0.4, seconds * 1.3)
	leave.tween_property(made, "modulate:a", 0.0, seconds * 0.5).set_delay(seconds * 0.8)
	leave.chain().tween_callback(made.queue_free)


func _on_pressed(made: DuelCard) -> void:
	if made.card() != null:
		card_pressed.emit(made.card())
	else:
		back_pressed.emit(made.spot.key)
