# SPDX-License-Identifier: MPL-2.0
class_name CardArt
extends RefCounted
## What is printed on the cards: the back, the pips and the courts. All of
## it is drawn from polygons made here, on a card of 96 by 134.
##
## The courts are half figures that stand on their heads like printed ones.
## A king has a beard, a queen long hair and a jack a cap, so a rank can be
## told without its letter. The queen of spades wears a robe of her own.

const PIP: float = 9.0
const LEFT: float = 48.0
const RIGHT: float = 78.0
const MIDDLE: float = 63.0
const TOP: float = 27.0
const BOTTOM: float = 107.0

const PANEL: Rect2 = Rect2(38.0, 13.0, 50.0, 108.0)
const PANEL_PAPER: Color = Color("f5e8c8")
const SKIN: Color = Color("f3d3ab")
const HAIR: Color = Color("6b4423")
const GRAY: Color = Color("a59c8c")
const BLUE: Color = Color("2c4a78")
const VIOLET: Color = Color("54306f")
const ROBE_RED: Color = Color("b3261e")
const LINE: Color = Color("20232b")

const ROBE: Array[Vector2] = [
	Vector2(-24, 0),
	Vector2(-22, -10),
	Vector2(-14, -17),
	Vector2(-5, -20),
	Vector2(5, -20),
	Vector2(14, -17),
	Vector2(22, -10),
	Vector2(24, 0),
]
const COLLAR: Array[Vector2] = [Vector2(-8, -19), Vector2(8, -19), Vector2(0, -6)]
const CROWN: Array[Vector2] = [
	Vector2(-9, -37),
	Vector2(-11, -48),
	Vector2(-5, -42),
	Vector2(0, -50),
	Vector2(5, -42),
	Vector2(11, -48),
	Vector2(9, -37),
]
const CAP: Array[Vector2] = [
	Vector2(-11, -35),
	Vector2(-10, -42),
	Vector2(-3, -46),
	Vector2(8, -45),
	Vector2(13, -38),
	Vector2(10, -35),
]
const BEARD: Array[Vector2] = [
	Vector2(-8, -29), Vector2(8, -29), Vector2(6, -20), Vector2(0, -15), Vector2(-6, -20)
]
const LONG_HAIR: Array[Vector2] = [
	Vector2(-11, -34), Vector2(11, -34), Vector2(12, -17), Vector2(-12, -17)
]

static var _panel: StyleBoxFlat
static var _marks: Dictionary[Vector2, PackedVector2Array] = {}


static func ink(suit: PlayingCard.Suit) -> Color:
	return TableSkin.worn().ink(suit)


## The printed part of a back, inside a margin of paper.
static func draw_back(canvas: CanvasItem, size: Vector2) -> void:
	var skin: TableSkin = TableSkin.worn()
	if skin.back != null:
		canvas.draw_texture_rect(skin.back, Rect2(Vector2.ZERO, size), false)
		return
	_ensure()
	var k: float = size.x / 96.0
	var inside: Rect2 = Rect2(Vector2.ZERO, size).grow(-6.0 * k)
	_panel.bg_color = skin.back_color
	_panel.border_color = skin.card_gold
	_panel.set_corner_radius_all(maxi(2, roundi(5.0 * k)))
	canvas.draw_style_box(_panel, inside)
	var points: PackedVector2Array = _lattice(inside)
	RenderingServer.canvas_item_add_triangle_array(
		canvas.get_canvas_item(), _order(points.size()), points, PackedColorArray([skin.back_mark])
	)


## The middle of a face: pips by number, one large suit for an ace and a
## figure for a court.
static func draw_middle(canvas: CanvasItem, card: PlayingCard, from: Transform2D) -> void:
	var color: Color = ink(card.suit)
	var skin: TableSkin = TableSkin.worn()
	if skin.middles.has(card.id):
		canvas.draw_texture_rect(skin.middles[card.id], PANEL, false)
		return
	match card.rank:
		PlayingCard.Rank.ACE:
			SuitArt.draw(canvas, card.suit, Vector2(MIDDLE - 3.0, 70.0), 27.0, color)
		PlayingCard.Rank.JACK, PlayingCard.Rank.QUEEN, PlayingCard.Rank.KING:
			_draw_court(canvas, card, color, from)
		_:
			for at: Vector2 in pips(DuelGame.order(card)):
				var down: bool = at.y > 68.0
				canvas.draw_set_transform_matrix(from * Transform2D(PI if down else 0.0, at))
				SuitArt.draw(canvas, card.suit, Vector2.ZERO, PIP, color)
			canvas.draw_set_transform_matrix(from)


## Where the pips of a number card stand.
static func pips(count: int) -> Array[Vector2]:
	var found: Array[Vector2] = []
	if count < 4:
		found.assign([Vector2(MIDDLE, TOP), Vector2(MIDDLE, BOTTOM)])
	else:
		var rows: int = 4 if count >= 9 else (3 if count >= 6 else 2)
		for row: int in range(rows):
			var y: float = lerpf(TOP, BOTTOM, float(row) / float(rows - 1))
			found.append(Vector2(LEFT, y))
			found.append(Vector2(RIGHT, y))
	if count == 3 or count == 5 or count == 9:
		found.append(Vector2(MIDDLE, 67.0))
	if count == 7 or count == 8:
		found.append(Vector2(MIDDLE, 47.0))
	if count == 8:
		found.append(Vector2(MIDDLE, 87.0))
	if count == 10:
		found.append(Vector2(MIDDLE, 40.5))
		found.append(Vector2(MIDDLE, 93.5))
	return found


static func _draw_court(
	canvas: CanvasItem, card: PlayingCard, color: Color, from: Transform2D
) -> void:
	_ensure()
	_panel.bg_color = PANEL_PAPER
	_panel.border_color = TableSkin.worn().card_gold
	_panel.set_corner_radius_all(4)
	canvas.draw_style_box(_panel, PANEL)
	var is_red: bool = [PlayingCard.Suit.DIAMONDS, PlayingCard.Suit.HEARTS].has(card.suit)
	var robe: Color = ROBE_RED if is_red else BLUE
	var trim: Color = BLUE if is_red else ROBE_RED
	if card.suit == PlayingCard.Suit.SPADES and card.rank == PlayingCard.Rank.QUEEN:
		robe = VIOLET
		trim = LINE
	for turned: bool in [false, true]:
		canvas.draw_set_transform_matrix(
			from * Transform2D(PI if turned else 0.0, PANEL.get_center())
		)
		_draw_figure(canvas, card.rank, robe, trim)
		SuitArt.draw(canvas, card.suit, Vector2(-17.0, -43.0), 5.5, color)
	canvas.draw_set_transform_matrix(from)
	var middle: Vector2 = PANEL.get_center()
	canvas.draw_line(
		middle - Vector2(24.0, 0.0), middle + Vector2(24.0, 0.0), TableSkin.worn().card_gold, 2.5
	)


static func _draw_figure(
	canvas: CanvasItem, rank: PlayingCard.Rank, robe: Color, trim: Color
) -> void:
	var is_queen: bool = rank == PlayingCard.Rank.QUEEN
	if is_queen:
		_fill(canvas, LONG_HAIR, HAIR)
	_fill(canvas, ROBE, robe)
	_fill(canvas, COLLAR, trim)
	canvas.draw_line(Vector2(-8, -19), Vector2(0, -6), TableSkin.worn().card_gold, 1.5, true)
	canvas.draw_line(Vector2(8, -19), Vector2(0, -6), TableSkin.worn().card_gold, 1.5, true)
	for side: float in [-1.0, 1.0]:
		canvas.draw_line(
			Vector2(14.0 * side, -16.0),
			Vector2(17.0 * side, 0.0),
			TableSkin.worn().card_gold,
			1.5,
			true
		)
	if rank == PlayingCard.Rank.JACK:
		canvas.draw_circle(Vector2(0, -30), 10.0, HAIR, true, -1.0, true)
	canvas.draw_circle(Vector2(0, -30), 8.0, SKIN, true, -1.0, true)
	if rank == PlayingCard.Rank.KING:
		_fill(canvas, BEARD, GRAY)
		canvas.draw_line(Vector2(-3, -26), Vector2(3, -26), LINE, 1.2, true)
	else:
		canvas.draw_line(Vector2(-2, -26), Vector2(2, -26), ROBE_RED, 1.4, true)
	for side: float in [-1.0, 1.0]:
		canvas.draw_circle(Vector2(3.2 * side, -31.0), 1.2, LINE, true, -1.0, true)
	if rank == PlayingCard.Rank.JACK:
		_fill(canvas, CAP, robe)
		canvas.draw_line(
			Vector2(-11, -35.5), Vector2(11, -35.5), TableSkin.worn().card_gold, 2.0, true
		)
		canvas.draw_line(Vector2(9, -43), Vector2(17, -49), TableSkin.worn().card_gold, 2.0, true)
		return
	_fill(canvas, CROWN, TableSkin.worn().card_gold)
	canvas.draw_line(Vector2(-9, -37), Vector2(9, -37), trim, 1.5, true)


static func _fill(canvas: CanvasItem, shape: Array[Vector2], color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array(shape)
	canvas.draw_colored_polygon(points, color)
	points.append(points[0])
	canvas.draw_polyline(points, color, 1.0, true)


## Staggered diamonds, as triangles for one draw call. A small back gets
## fewer and larger ones, since fine ones would flicker.
static func _lattice(inside: Rect2) -> PackedVector2Array:
	if _marks.has(inside.size):
		return _marks[inside.size]
	var small: bool = inside.size.x < 60.0
	var step: Vector2 = Vector2(inside.size.x / (5.0 if small else 7.0), 0.0)
	step.y = step.x * 0.62
	var half: float = step.x * (0.34 if small else 0.3)
	var points: PackedVector2Array = PackedVector2Array()
	var rows: int = floori(inside.size.y / step.y)
	var top: float = inside.position.y + (inside.size.y - step.y * (rows - 1)) * 0.5
	for row: int in range(rows):
		var columns: int = (4 if small else 6) + (1 if row % 2 == 0 else 0)
		var first: float = inside.get_center().x - step.x * (columns - 1) * 0.5
		for column: int in range(columns):
			var at: Vector2 = Vector2(first + step.x * column, top + step.y * row)
			var up: Vector2 = at - Vector2(0.0, half)
			var down: Vector2 = at + Vector2(0.0, half)
			points.append_array([up, at + Vector2(half, 0.0), down])
			points.append_array([up, down, at - Vector2(half, 0.0)])
	_marks[inside.size] = points
	return points


static func _order(count: int) -> PackedInt32Array:
	return PackedInt32Array(range(count))


static func _ensure() -> void:
	if _panel != null:
		return
	_panel = StyleBoxFlat.new()
	_panel.set_border_width_all(1)
	_panel.anti_aliasing = true
