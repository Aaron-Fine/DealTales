# SPDX-License-Identifier: MPL-2.0
@tool
class_name LessonCardFace
extends CardLayout
## A card face drawn in the engine: a rank in Atkinson Hyperlegible Next and
## a project-owned suit symbol from [SuitArt].
##
## Two markers are kept apart on purpose. A teaching highlight is a thick
## gold border with a pointer above the card, on a card the table also
## raises. Keyboard focus is a blue ring outside the card with a white inner
## line. Neither depends on the other, and a card can carry both.
##
## A card with no data draws a back. Nothing about a concealed card is here.

const PAPER: Color = Color("fbf7ea")
const EDGE: Color = Color("2b2b2b")
const BLACK_INK: Color = Color("1b1b1b")
const RED_INK: Color = Color("c4261d")
const BACK: Color = Color("2f4f7a")
const BACK_LINE: Color = Color("9db7dc")
const RANK_SIZE: int = 34
const CORNER: int = 9

var highlighted: bool = false:
	set(value):
		highlighted = value
		queue_redraw()

var focus_ring: bool = false:
	set(value):
		focus_ring = value
		queue_redraw()


func _update_display() -> void:
	queue_redraw()
	display_updated.emit()


func _focus_in() -> void:
	focus_ring = true
	await super._focus_in()


func _focus_out() -> void:
	focus_ring = false
	await super._focus_out()


func _draw() -> void:
	var face: Rect2 = Rect2(Vector2.ZERO, size)
	var data: LessonCardData = card_resource as LessonCardData
	var paper: StyleBoxFlat = StyleBoxFlat.new()
	paper.bg_color = PAPER if data != null else BACK
	paper.set_corner_radius_all(CORNER)
	paper.set_border_width_all(2)
	paper.border_color = EDGE
	paper.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	paper.shadow_size = 4
	paper.anti_aliasing = true
	if highlighted:
		paper.set_border_width_all(6)
		paper.border_color = ExampleStyle.ACCENT
	draw_style_box(paper, face)
	if highlighted:
		_draw_pointer()
	if focus_ring:
		_draw_focus_ring(face)
	if data == null or data.playing_card == null:
		_draw_back(face)
		return
	_draw_face(data.playing_card)


func _draw_face(card: PlayingCard) -> void:
	var ink: Color = RED_INK
	if card.suit == PlayingCard.Suit.CLUBS or card.suit == PlayingCard.Suit.SPADES:
		ink = BLACK_INK
	var font: Font = ExampleStyle.INTERFACE_BOLD_FONT
	var rank: String = HeartsRuleText.card_label(card)
	rank = rank.left(rank.length() - 1)
	var baseline: float = 9.0 + font.get_ascent(RANK_SIZE)
	draw_string(
		font, Vector2(10.0, baseline), rank, HORIZONTAL_ALIGNMENT_LEFT, -1.0, RANK_SIZE, ink
	)
	SuitArt.draw(self, card.suit, Vector2(23.0, baseline + 20.0), 11.0, ink)
	SuitArt.draw(self, card.suit, Vector2(size.x * 0.5 + 8.0, size.y * 0.64), 27.0, ink)


func _draw_back(face: Rect2) -> void:
	var inner: Rect2 = face.grow(-10.0)
	draw_rect(inner, BACK_LINE, false, 2.0)
	var step: float = 14.0
	var offset: float = step
	while offset < inner.size.x + inner.size.y:
		var from: Vector2 = inner.position + Vector2(minf(offset, inner.size.x), 0.0)
		if offset > inner.size.x:
			from = inner.position + Vector2(inner.size.x, offset - inner.size.x)
		var to: Vector2 = inner.position + Vector2(0.0, minf(offset, inner.size.y))
		if offset > inner.size.y:
			to = inner.position + Vector2(offset - inner.size.y, inner.size.y)
		draw_line(from, to, BACK_LINE, 1.0, true)
		offset += step


## A filled pointer above the card, so a highlight reads without color.
func _draw_pointer() -> void:
	var middle: float = size.x * 0.5
	var pointer: PackedVector2Array = PackedVector2Array(
		[Vector2(middle - 11.0, -19.0), Vector2(middle + 11.0, -19.0), Vector2(middle, -5.0)]
	)
	draw_colored_polygon(pointer, ExampleStyle.ACCENT)
	pointer.append(pointer[0])
	draw_polyline(pointer, EDGE, 1.5, true)


func _draw_focus_ring(face: Rect2) -> void:
	var ring: StyleBoxFlat = StyleBoxFlat.new()
	ring.draw_center = false
	ring.set_corner_radius_all(CORNER + 6)
	ring.set_border_width_all(4)
	ring.border_color = ExampleStyle.FOCUS
	ring.anti_aliasing = true
	draw_style_box(ring, face.grow(8.0))
	var inner: StyleBoxFlat = StyleBoxFlat.new()
	inner.draw_center = false
	inner.set_corner_radius_all(CORNER + 2)
	inner.set_border_width_all(2)
	inner.border_color = Color.WHITE
	inner.anti_aliasing = true
	draw_style_box(inner, face.grow(4.0))
