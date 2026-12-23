# SPDX-License-Identifier: MPL-2.0
class_name GinSheet
extends Panel
## The panel beside a hand of Gin Rummy: what the loose cards cost, where
## every card is as far as it was seen, and what the other side took.

var map: CardMap = CardMap.new()

var _deadwood: Label
var _note: Label
var _took: Label


func _init() -> void:
	name = "Sheet"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = DuelStage.SIDE.position
	size = DuelStage.SIDE.size
	add_theme_stylebox_override("panel", ExampleStyle.panel_box(1))
	_put(ExampleStyle.label("Your deadwood", 17, true), Vector2(16.0, 12.0))
	_deadwood = _put(ExampleStyle.label("", 46, true), Vector2(16.0, 32.0))
	_note = _put(ExampleStyle.label("", 15), Vector2(100.0, 46.0), Vector2(164.0, 44.0))
	_note.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	_put(ExampleStyle.label("Where the cards are", 17, true), Vector2(16.0, 104.0))
	map.position = Vector2(12.0, 132.0)
	add_child(map)
	var legend: Label = ExampleStyle.label(
		"Gold: yours. Boxed: on the pile. Struck out: gone. Underlined: your opponent has it.", 13
	)
	legend.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	_put(legend, Vector2(16.0, 234.0), Vector2(248.0, 40.0))
	_took = _put(ExampleStyle.label("", 15), Vector2(16.0, 292.0), Vector2(248.0, 70.0))


## Shows what [param seen] holds, with [param who] sitting opposite.
func show_view(seen: GinView, who: String) -> void:
	var best: GinHand = GinHand.best(seen.hand)
	_deadwood.text = str(best.deadwood) if not seen.hand.is_empty() else ""
	_note.text = _knock_note(seen, best)
	map.clear()
	map.put(seen.discards, CardMap.Place.GONE)
	if seen.top() != null:
		map.put([seen.top()], CardMap.Place.OPEN)
	map.put(seen.other_took, CardMap.Place.THEIRS)
	map.put(seen.shown, CardMap.Place.THEIRS)
	map.put(seen.hand, CardMap.Place.MINE)
	if seen.other_took.is_empty():
		_took.text = "%s has taken nothing from the pile." % who
	else:
		_took.text = "%s took %s." % [who, DuelText.list(seen.other_took)]


## A label with a size of its own wraps its words.
func _put(label: Label, where: Vector2, room: Vector2 = Vector2.ZERO) -> Label:
	if room != Vector2.ZERO:
		# Before anything else, or the unwrapped words hold it open.
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size = room
	label.position = where
	add_child(label)
	return label


static func _knock_note(seen: GinView, best: GinHand) -> String:
	if seen.limit == 0:
		return "Only gin ends a deal in this match."
	# With eleven cards one still goes, so the hand is judged without it.
	if seen.hand.size() > GinGame.HAND:
		var left: Array[GinDiscard] = GinDiscard.all_of(seen)
		if not left.is_empty() and left[0].deadwood <= seen.limit:
			return "You may knock with %d." % left[0].deadwood
	return (
		"Low enough to knock on your turn."
		if best.deadwood <= seen.limit
		else "Knock at %d or less." % seen.limit
	)
