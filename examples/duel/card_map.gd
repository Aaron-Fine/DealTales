# SPDX-License-Identifier: MPL-2.0
class_name CardMap
extends Control
## All 52 cards at a glance, a row for each suit: which the learner holds,
## which lie open or are gone, which the other side is known to have and
## which nobody has seen. It adds nothing to what was shown at the table.
## It only remembers it, for somebody who is still learning to.

enum Place { UNSEEN = 0, MINE = 1, OPEN = 2, GONE = 3, THEIRS = 4 }

const CELL: Vector2 = Vector2(18.0, 24.0)
const LEFT: float = 20.0
const RANKS: Array[String] = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS: Array[PlayingCard.Suit] = [
	PlayingCard.Suit.SPADES,
	PlayingCard.Suit.HEARTS,
	PlayingCard.Suit.CLUBS,
	PlayingCard.Suit.DIAMONDS,
]

var _places: Dictionary[StringName, Place] = {}


func _init() -> void:
	name = "CardMap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(LEFT + CELL.x * 13.0, CELL.y * 4.0)
	size = custom_minimum_size


func clear() -> void:
	_places.clear()
	queue_redraw()


func put(cards: Array[PlayingCard], place: Place) -> void:
	for card: PlayingCard in cards:
		_places[card.id] = place
	queue_redraw()


func place_of(card: PlayingCard) -> Place:
	return _places.get(card.id, Place.UNSEEN)


func _draw() -> void:
	for row: int in range(SUITS.size()):
		var middle: float = CELL.y * (row + 0.5)
		SuitArt.draw(self, SUITS[row], Vector2(8.0, middle), 6.5, TableSkin.worn().text)
	for id: StringName in _all_ids():
		_draw_cell(PlayingCard.from_id(id))


static func _all_ids() -> Array[StringName]:
	var found: Array[StringName] = []
	for card: PlayingCard in PlayingCard.deck():
		found.append(card.id)
	return found


## Each place has a look of its own besides its color: a filled box, an
## outline, a struck letter, an underlined one and a plain one.
func _draw_cell(card: PlayingCard) -> void:
	var order: int = DuelGame.order(card)
	var box: Rect2 = Rect2(
		Vector2(LEFT + CELL.x * (order - 1), CELL.y * SUITS.find(card.suit)), CELL
	)
	var inner: Rect2 = box.grow_individual(-1.0, -3.0, -1.0, -3.0)
	var ink: Color = TableSkin.worn().text
	var place: Place = place_of(card)
	match place:
		Place.MINE:
			draw_rect(inner, TableSkin.worn().accent)
			ink = LessonCardFace.EDGE
		Place.OPEN:
			draw_rect(inner, TableSkin.worn().text, false, 1.5)
		Place.GONE:
			ink = Color(TableSkin.worn().text_muted, 0.45)
		Place.THEIRS:
			draw_rect(inner, Color("24506e"))
			draw_line(Vector2(inner.position.x, inner.end.y), inner.end, Color("7cc4ff"), 2.5)
	draw_string(
		TableSkin.worn().interface_bold_font,
		Vector2(box.position.x, box.position.y + 17.0),
		RANKS[order - 1],
		HORIZONTAL_ALIGNMENT_CENTER,
		CELL.x,
		14 if RANKS[order - 1].length() == 1 else 12,
		ink
	)
	if place == Place.GONE:
		var middle: float = box.get_center().y
		draw_line(
			Vector2(inner.position.x + 1.0, middle), Vector2(inner.end.x - 1.0, middle), ink, 1.5
		)
