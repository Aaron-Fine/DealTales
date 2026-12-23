# SPDX-License-Identifier: MPL-2.0
class_name CassinoSheet
extends Panel
## The score sheet beside a Cassino table. During a deal it counts what
## both sides have taken so far, all of it seen by everybody. At the end it
## shows the points each line earned.

## What a line counts and the points it is worth.
const ROWS: Array[String] = [
	"Most cards (3)",
	"Most spades (1)",
	"Big: the 10♦ (2)",
	"Little: the 2♠ (1)",
	"Aces (1 each)",
	"Sweeps (1 each)",
]

var map: CardMap = CardMap.new()
var _cells: Array[Array] = []
var _heading: Label
var _names: Array[Label] = []


func _init(other: String) -> void:
	name = "Sheet"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ExampleStyle.panel_box(1))
	_heading = _text("Taken so far", Vector2(16.0, 10.0), 17, true, 130.0)
	for side: int in range(2):
		var who: Label = _text(
			"You" if side == 0 else other, Vector2(148.0 + 58.0 * side, 12.0), 14, true, 60.0
		)
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_names.append(who)
	for row: int in range(ROWS.size()):
		var y: float = 38.0 + 25.0 * row
		_text(ROWS[row], Vector2(16.0, y), 16, false, 120.0)
		var cells: Array[Label] = []
		for side: int in range(2):
			var cell: Label = _text("", Vector2(148.0 + 58.0 * side, y), 17, true, 60.0)
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cells.append(cell)
		_cells.append(cells)
	_text("Where the cards are", Vector2(16.0, 200.0), 17, true, 240.0)
	map.position = Vector2(12.0, 228.0)
	add_child(map)
	var legend: Label = _text(
		"Gold is yours. A box is on the table. Struck out is taken.",
		Vector2(16.0, 328.0),
		13,
		false,
		248.0
	)
	legend.add_theme_color_override("font_color", TableSkin.worn().text_muted)


## What both piles hold now, or what they earned once [param seen] has a
## tally.
func show_view(seen: CassinoView) -> void:
	var tally: CassinoTally = seen.tally
	var held: CassinoTally = tally
	if held == null:
		held = CassinoTally.of(seen.taken, seen.sweeps, true)
	_heading.text = "Points" if tally != null else "Taken so far"
	for row: int in range(ROWS.size()):
		var known: bool = row < held.lines.size()
		for side: int in range(2):
			var cell: Label = _cells[row][side]
			cell.text = "–"
			if known:
				var line: CassinoTally.Line = held.lines[row]
				cell.text = str(line.held[side] if tally == null else line.points[side])
				var ahead: bool = line.points[side] > 0
				cell.add_theme_color_override(
					"font_color", TableSkin.worn().accent if ahead else TableSkin.worn().text
				)
	map.clear()
	for pile: Array in seen.taken:
		var cards: Array[PlayingCard] = []
		cards.assign(pile)
		map.put(cards, CardMap.Place.GONE)
	map.put(seen.loose, CardMap.Place.OPEN)
	for build: CassinoBuild in seen.builds:
		map.put(build.cards(), CardMap.Place.OPEN)
	map.put(seen.shown, CardMap.Place.THEIRS)
	map.put(seen.hand, CardMap.Place.MINE)


## A row as text: "Spades 3 2".
func row_text(row: int) -> String:
	var mine: Label = _cells[row][0]
	var other: Label = _cells[row][1]
	return "%s %s %s" % [ROWS[row], mine.text, other.text]


func _text(words: String, at: Vector2, font_size: int, bold: bool, width: float) -> Label:
	var made: Label = ExampleStyle.label(words, font_size, bold)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.position = at
	made.size = Vector2(width, 22.0)
	add_child(made)
	return made
