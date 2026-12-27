# SPDX-License-Identifier: MPL-2.0
class_name DuelPlate
extends Control
## One side of a two-player table: the name with its mark, the score and a
## line for what the side is doing in this deal. The side to act has a gold
## edge and a bar, so it does not rest on color.

const SIZE: Vector2 = Vector2(196.0, 92.0)

var active: bool = false:
	set(value):
		active = value
		queue_redraw()

var _name: Label
var _score: Label
var _role: Label
var _shine: Tween
var _glint: float = 0.0
var _shown: float = 0.0
var _score_goal: int = 0
var _count_up: Tween
var _box: StyleBoxFlat = ExampleStyle.panel_box(1)
var _who: String = ""


func _init(who: String) -> void:
	_who = who
	name = "Plate%s" % who
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	custom_minimum_size = SIZE
	_box.bg_color = Color(TableSkin.worn().ink_panel, 0.94)
	_box.set_corner_radius_all(16)
	var badge: SpeakerBadge = SpeakerBadge.new()
	badge.shape = SpeakerStyle.shape(who)
	badge.color = SpeakerStyle.color(who)
	badge.position = Vector2(12.0, 12.0)
	add_child(badge)
	_name = ExampleStyle.label(who, 19, true)
	_name.position = Vector2(40.0 if badge.shape != SpeakerStyle.Shape.NONE else 12.0, 8.0)
	add_child(_name)
	_score = ExampleStyle.title("0", 38)
	_score.position = Vector2(104.0, 18.0)
	_score.size = Vector2(80.0, 40.0)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_score)
	_role = ExampleStyle.label("", 15)
	_role.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	_role.position = Vector2(12.0, 62.0)
	add_child(_role)


## Sets the score, counting up to it in [param seconds].
func set_score(value: int, seconds: float) -> void:
	if value == _score_goal and _count_up != null and _count_up.is_running():
		return
	_score_goal = value
	if _count_up != null:
		_count_up.kill()
	if seconds <= 0.0 or roundi(_shown) >= value:
		_show(float(value))
		return
	_count_up = create_tween()
	_count_up.tween_method(_show, _shown, float(value), seconds)


func set_role(text: String) -> void:
	_role.text = text


func score_text() -> String:
	return str(_score_goal)


func role_text() -> String:
	return _role.text


## Where points and praise appear, in the table's coordinates.
func heart() -> Vector2:
	return position + size * 0.5


func _show(value: float) -> void:
	_shown = value
	_score.text = str(roundi(value))


## A short sweep of lamplight on the scorer's brass frame. Independent of
## the scoring clock and restricted to the plate, clear of selectable cards.
func shine(seconds: float) -> void:
	if _shine != null:
		_shine.kill()
		_shine = null
	_light(0.0)
	if seconds > 0:
		_shine = create_tween()
		_shine.tween_method(_light, 0.0, 1.0, seconds)


func _light(progress: float) -> void:
	_glint = progress
	queue_redraw()


func _draw() -> void:
	_box.border_color = TableSkin.worn().accent if active else Color(TableSkin.worn().gold, 0.6)
	_box.set_border_width_all(3 if active else 1)
	var glow: float = sin(PI * _glint) if _glint < 1.0 else 0.0
	var skin: TableSkin = TableSkin.worn()
	_box.shadow_color = Color(skin.gold, glow * 0.64)
	_box.shadow_size = roundi(glow * 12)
	draw_style_box(_box, Rect2(Vector2.ZERO, size))
	if glow > 0.0:
		for y: float in [1.0, SIZE.y - 1.0]:
			var point: Vector2 = Vector2(18 + (SIZE.x - 36) * _glint, y)
			var tail: Vector2 = Vector2.LEFT * 36 * glow
			draw_line(point + tail, point, Color(skin.gold, glow), 3.5, true)
			SuitArt.draw(self, PlayingCard.Suit.DIAMONDS, point, 8.0 * glow, skin.title)
	if active:
		draw_rect(Rect2(14.0, size.y - 9.0, size.x - 28.0, 3.0), TableSkin.worn().accent)
