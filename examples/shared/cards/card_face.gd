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
const VEIL: Color = Color(0.07, 0.1, 0.12, 0.5)
const VEIL_LINE: Color = Color(0.07, 0.1, 0.12, 0.55)
const FULL_WIDTH: float = 96.0
const RANK_SIZE: int = 34
const CORNER: int = 9

# One set of boxes and one pointer outline serve every face. A face sets
# what differs just before it draws, so a pulsing card allocates nothing.
static var _paper: StyleBoxFlat
static var _ghost: StyleBoxFlat
static var _ring: StyleBoxFlat
static var _inner: StyleBoxFlat
static var _pointer_fill: PackedVector2Array
static var _pointer_line: PackedVector2Array

var highlighted: bool = false:
	set(value):
		if highlighted != value:
			_bounce = 0.0
		highlighted = value
		queue_redraw()

var focus_ring: bool = false:
	set(value):
		focus_ring = value
		queue_redraw()

## A card the learner may not play now: a dark veil with hatching, so the
## difference does not rest on color.
var dimmed: bool = false:
	set(value):
		dimmed = value
		queue_redraw()

## A short word on a gold strip across the face, such as "PASS" or "NEW".
var tag: String = "":
	set(value):
		tag = value
		queue_redraw()

## A card in an overlapping hand, where only a strip of it shows: the big
## suit moves to the lower right corner, clear of the rank and suit index.
var fanned: bool = false:
	set(value):
		fanned = value
		queue_redraw()

## A highlight that does not pulse, for a hand where many cards are marked.
var calm: bool = false
var still: bool = false
var winner: bool = false
var trail: Vector2
var deal_from: Vector2
var deal_time: float = 1.0
var refusal: float = 0.0
var _pulse: float = 0.0
var _focus: float = 0.0
var _bounce: float = 0.0
var _pose_transform: Transform2D = Transform2D.IDENTITY


func reset_motion() -> void:
	deal_time = 1.0
	refusal = 0.0
	_focus = 0.0
	_bounce = 0.0
	_pulse = 0.0
	trail = Vector2.ZERO
	winner = false
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or still:
		return
	if deal_time < 0.3:
		deal_time += delta
		queue_redraw()
	if highlighted:
		_pulse += delta
		_bounce = minf(1.0, _bounce + delta / 0.28)
		queue_redraw()
	if refusal > 0.0:
		refusal = maxf(0.0, refusal - delta)
		queue_redraw()
	var target: float = 1.0 if focus_ring else 0.0
	if _focus != target:
		_focus = move_toward(_focus, target, delta * 10.0)
		queue_redraw()


## How far the artwork is drawn from the card's own rectangle, which is
## what the pointer hits. Focus and highlight never move it: they animate
## the ring and the pointer mark instead, so a click on any visible part
## of a waiting card lands on that card. Only the deal and the short shake
## of a refused card move the artwork, and both end by themselves.
func art_shift() -> Vector2:
	var remaining: float = pow(1.0 - clampf(deal_time / 0.3, 0.0, 1.0), 3.0)
	var shift: Vector2 = remaining * deal_from
	shift.x += sin(refusal * 55.0) * refusal * 24.0
	return shift


## How far the focus ring has grown, from 0 to 1. With reduced motion it
## is there at once.
func focus_amount() -> float:
	if still:
		return 1.0 if focus_ring else 0.0
	return _focus


func _pose(face: Rect2) -> void:
	var remaining: float = pow(1.0 - clampf(deal_time / 0.3, 0.0, 1.0), 3.0)
	var angle: float = remaining * signf(deal_from.x) * 0.21
	var zoom: float = 1.0 - remaining * 0.38
	if winner:
		zoom += 0.055 * (1.0 if still else smoothstep(0.0, 0.72, _bounce))
	var center: Vector2 = face.get_center()
	var origin: Vector2 = art_shift() + center - center.rotated(angle) * zoom
	_pose_transform = Transform2D(angle, Vector2.ONE * zoom, 0.0, origin)
	draw_set_transform_matrix(_pose_transform)
	if trail.length_squared() > 1.0:
		for index: int in range(8, 0, -1):
			var t: float = float(index) / 8.0
			_ghost.bg_color = Color(PAPER, 0.13 * (1.0 - t))
			_ghost.shadow_color = Color(ExampleStyle.ACCENT, 0.09 * (1.0 - t))
			draw_style_box(_ghost, Rect2(trail * t, size).grow(-6.0 * t))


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
	_ensure_styles()
	var face: Rect2 = Rect2(Vector2.ZERO, size)
	var data: LessonCardData = card_resource as LessonCardData
	_pose(face)
	# A small face, as in a compact seat, is the same drawing scaled down.
	var k: float = size.x / FULL_WIDTH
	_paper.set_corner_radius_all(roundi(CORNER * k))
	_paper.bg_color = PAPER if data != null else BACK
	if highlighted or winner:
		_paper.shadow_size = roundi((22.0 if winner else 15.0) * k)
		_paper.shadow_offset = Vector2.ZERO
		var glow: float = 0.5 if calm else 0.68 + 0.21 * sin(_pulse * 3.8)
		_paper.shadow_color = Color(ExampleStyle.ACCENT, glow)
		_paper.set_border_width_all(maxi(2, roundi(6.0 * k)))
		_paper.border_color = ExampleStyle.ACCENT
	else:
		_paper.shadow_size = roundi(9.0 * k)
		_paper.shadow_offset = Vector2(1, 4) * k
		_paper.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
		_paper.set_border_width_all(2 if k >= 1.0 else 1)
		_paper.border_color = EDGE
	draw_style_box(_paper, face)
	if highlighted:
		_draw_pointer()
	if focus_ring or focus_amount() > 0.0:
		_draw_focus_ring(face)
	if data == null or data.playing_card == null:
		_hatch(face.grow(-10.0 * k), BACK_LINE, 14.0 * k, true)
		return
	_draw_face(data.playing_card, k)
	if dimmed:
		_paper.bg_color = VEIL
		_paper.shadow_size = 0
		_paper.set_border_width_all(0)
		draw_style_box(_paper, face)
		_hatch(face.grow(-4.0), VEIL_LINE, 12.0, false)
	if not tag.is_empty():
		_draw_tag(k)


static func _ensure_styles() -> void:
	if _paper != null:
		return
	_paper = StyleBoxFlat.new()
	_paper.set_corner_radius_all(CORNER)
	_paper.anti_aliasing = true
	_ghost = StyleBoxFlat.new()
	_ghost.set_corner_radius_all(CORNER)
	_ghost.shadow_size = 9
	_ring = StyleBoxFlat.new()
	_ring.draw_center = false
	_ring.set_corner_radius_all(CORNER + 6)
	_ring.set_border_width_all(4)
	_ring.anti_aliasing = true
	_inner = StyleBoxFlat.new()
	_inner.draw_center = false
	_inner.set_corner_radius_all(CORNER + 2)
	_inner.set_border_width_all(2)
	_inner.anti_aliasing = true
	# The pointer mark, with its tip at the origin's x and above the card.
	_pointer_fill = PackedVector2Array(
		[Vector2(-11.0, -19.0), Vector2(11.0, -19.0), Vector2(0.0, -5.0)]
	)
	_pointer_line = _pointer_fill.duplicate()
	_pointer_line.append(_pointer_fill[0])


func _draw_face(card: PlayingCard, k: float) -> void:
	var ink: Color = RED_INK
	if card.suit == PlayingCard.Suit.CLUBS or card.suit == PlayingCard.Suit.SPADES:
		ink = BLACK_INK
	var font: Font = ExampleStyle.INTERFACE_BOLD_FONT
	var rank: String = HeartsRuleText.card_label(card)
	rank = rank.left(rank.length() - 1)
	var rank_size: int = roundi(RANK_SIZE * k)
	var left: float = 10.0 * k
	if k < 1.0:
		# In a fan only a narrow strip shows, so the index hugs the edge and
		# the two-digit ten is set smaller.
		rank_size = roundi(RANK_SIZE * k * (0.84 if rank.length() > 1 else 1.12))
		left = 4.0
	var baseline: float = 9.0 * k + font.get_ascent(rank_size)
	draw_string(
		font, Vector2(left, baseline), rank, HORIZONTAL_ALIGNMENT_LEFT, -1.0, rank_size, ink
	)
	if k < 1.0:
		SuitArt.draw(self, card.suit, Vector2(left + 7.0, 9.0 * k + 30.0), 6.5, ink)
		SuitArt.draw(self, card.suit, Vector2(size.x * 0.5 + 9.0, size.y * 0.68), 11.0, ink)
		return
	SuitArt.draw(self, card.suit, Vector2(23.0, baseline + 20.0), 11.0, ink)
	if fanned:
		SuitArt.draw(self, card.suit, size - Vector2(31.0, 34.0), 23.0, ink)
		return
	SuitArt.draw(self, card.suit, Vector2(size.x * 0.5 + 8.0, size.y * 0.64), 27.0, ink)


func _draw_tag(k: float) -> void:
	var font: Font = ExampleStyle.INTERFACE_BOLD_FONT
	var box: Rect2 = Rect2(5.0 * k, 82.0 * k, 54.0, 21.0)
	draw_rect(box, ExampleStyle.ACCENT)
	draw_rect(box, EDGE, false, 1.5)
	draw_string(
		font,
		box.position + Vector2(0.0, 16.0),
		tag,
		HORIZONTAL_ALIGNMENT_CENTER,
		box.size.x,
		15,
		EDGE
	)


## Diagonal lines across [param inner], optionally inside a frame. A card
## back and the veil over an unplayable card are both drawn this way.
func _hatch(inner: Rect2, line: Color, step: float, framed: bool) -> void:
	if framed:
		draw_rect(inner, line, false, 2.0 if step > 10.0 else 1.0)
	var offset: float = step
	while offset < inner.size.x + inner.size.y:
		var from: Vector2 = inner.position + Vector2(minf(offset, inner.size.x), 0.0)
		if offset > inner.size.x:
			from = inner.position + Vector2(inner.size.x, offset - inner.size.x)
		var to: Vector2 = inner.position + Vector2(0.0, minf(offset, inner.size.y))
		if offset > inner.size.y:
			to = inner.position + Vector2(offset - inner.size.y, inner.size.y)
		draw_line(from, to, line, 1.0, true)
		offset += step


## A filled pointer above the card, so a highlight reads without color.
## It hops once when the highlight arrives. The card itself stays put.
func _draw_pointer() -> void:
	var hop: float = 0.0 if still else -6.0 * sin(_bounce * PI)
	draw_set_transform_matrix(_pose_transform.translated_local(Vector2(size.x * 0.5, hop)))
	draw_colored_polygon(_pointer_fill, ExampleStyle.ACCENT)
	draw_polyline(_pointer_line, EDGE, 1.5, true)
	draw_set_transform_matrix(_pose_transform)


## The ring closes in from outside as focus arrives and fades as it goes.
func _draw_focus_ring(face: Rect2) -> void:
	var amount: float = focus_amount()
	var spread: float = 6.0 * (1.0 - amount)
	_ring.border_color = Color(ExampleStyle.FOCUS, amount)
	draw_style_box(_ring, face.grow(8.0 + spread))
	_inner.border_color = Color(Color.WHITE, amount)
	draw_style_box(_inner, face.grow(4.0 + spread * 0.5))
