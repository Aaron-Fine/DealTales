# SPDX-License-Identifier: MPL-2.0
class_name HandHud
extends Control
## Everything on the full-hand table that is text: the seat plates, the
## facts of the hand, the rules in play, the table's line, the sentence
## about the focused card and the score panel.
##
## It shows what it is given. Points, totals and the moon come from the
## [TableSnapshot] and the [ScoreBoard] the session sends, never from a sum
## made here. Text about a concealed seat is its name, its points and how
## many cards it holds.

## The learner pressed the button that goes on from the score.
signal advance_pressed
## The learner asked for the menu from the score panel.
signal menu_pressed
## A snapshot showed hearts broken for the first time in this hand.
signal hearts_broke

const PLATES: Dictionary[Hearts.Seat, Rect2] = {
	Hearts.Seat.WILLIAM: Rect2(796.0, 206.0, 186.0, SeatPill.HEIGHT),
	Hearts.Seat.EMILY: Rect2(947.0, 384.0, 186.0, SeatPill.HEIGHT),
	Hearts.Seat.LEARNER: Rect2(1080.0, 582.0, 186.0, SeatPill.HEIGHT),
	Hearts.Seat.JAMES: Rect2(147.0, 384.0, 186.0, SeatPill.HEIGHT),
}
const TURN_TEXTS: Dictionary[bool, String] = {true: "your turn", false: "playing"}
## The teaching line and the words about the focused card, above the hand.
const STRIP: Rect2 = Rect2(230.0, 484.0, 820.0, 56.0)
const COLUMNS: Array[String] = ["", "Took", "This hand", "Total"]
## Presses this soon after the score appears are swallowed.
const MIN_READ_SECONDS: float = 0.25

## Seconds the totals take to run up on the score panel.
@export var count_seconds: float = 0.6
@export var min_read_seconds: float = MIN_READ_SECONDS

## Where the words of the facts and under each name are on screen, for
## whatever is drawn beside them. Set when the labels are built.
var words: HudWords

var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		if value and is_node_ready():
			_finish_motion()
var quick: bool = false:
	set(value):
		quick = value
		if value and is_node_ready():
			_finish_motion()
## True at a table a host story runs: the score is answered with
## "Continue" and the panel offers no menu, since the host decides what
## comes next.
var hosted: bool = false

## True while something covers the table. The score panel's buttons then
## take no press and hold no focus, even when the read guard runs out
## meanwhile. They wake when the cover goes.
var covered: bool = false:
	set(value):
		if covered == value:
			return
		covered = value
		if is_node_ready():
			_arm()

## The small buttons along the top: last trick, rules, commentary, skip.
var tools: TableTools:
	get:
		return _tools

## What the button under the score says.
var advance_text: String:
	get:
		return _advance.text

## Read by tests and the scripted run. The total each seat's plate shows,
## as written, by [enum Hearts.Seat]. Empty where a plate shows none.
var plate_totals: Array[String]:
	get:
		return _plate_total.duplicate()

## The total the score panel shows for each seat, as written, by
## [enum Hearts.Seat]. Empty strings while the panel is down.
var score_totals: Array[String]:
	get:
		var shown: Array[String] = []
		for seat: Hearts.Seat in Hearts.seats():
			var cell: Label = _cells[seat * COLUMNS.size() + 3]
			shown.append(cell.text if _panel.visible else "")
		return shown

## The seed as the score panel gives it, "Seed 11". Empty while the panel
## is down and for a match that was not dealt from a seed.
var score_seed_text: String:
	get:
		return _panel_seed.text if _panel.visible else ""

## True while the strip under the table is on screen.
var strip_shown: bool:
	get:
		return _strip.visible

## What the learner could have done better, under the scores of a hand.
var look_back: Hindsight:
	set(value):
		look_back = value
		_panel_back.text = value.text() if value != null else ""
		_panel_back.visible = value != null

## The keys of the table, put away until asked for.
var keys: KeyList = KeyList.new(Vector2(960.0, 44.0))
## The totals of a longer match, on paper.
var pad: ScorePad = ScorePad.new()

## False hides the goal and the rules in play and leaves only what changes
## during a hand.
var reminders: bool = true:
	set(value):
		reminders = value
		if is_node_ready():
			_goal.visible = value
			_rules.visible = value
			_refresh_facts()

var _goal: Label
var _rules: Label
var _facts: Label
var _line: Label
var _caption: Label
var _pills: Dictionary[Hearts.Seat, SeatPill] = {}
var _points: Dictionary[Hearts.Seat, Label] = {}
var _setup_text: String = ""
## "Seed 11" for a seeded match, else empty. Shown with the score.
var _seed_text: String = ""
var _plate_hand: Array[int] = [0, 0, 0, 0]
var _plate_total: Array[String] = ["", "", "", ""]
var _length_text: String = ""
var _pass_text: String = ""
var _hand_number: int = 0
var _hearts_broken: bool = false
var _panel: PanelContainer
var _panel_title: Label
var _panel_note: Label
var _panel_result: Label
var _panel_back: Label
var _panel_seed: Label
var _strip: PanelContainer
var _cells: Array[Label] = []
var _advance: Button
var _menu: Button
var _tools: TableTools = TableTools.new()
var _board: ScoreBoard
var _light: EdgeLight = EdgeLight.new()
var _count: Tween
var _guard: Tween
## True once the read guard of the score on screen has run out.
var _awake: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title: Label = ExampleStyle.title("Hearts", 34)
	title.position = Vector2(20.0, 2.0)
	add_child(title)
	_goal = _text("", 15, true, Rect2(20.0, 50.0, 190.0, 60.0))
	_goal.name = "GoalReminder"
	_goal.add_theme_color_override("font_color", TableSkin.worn().title)
	_rules = _text("", 14, false, Rect2(20.0, 116.0, 176.0, 130.0))
	_rules.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	_facts = _text("", 15, false, Rect2(1008.0, 46.0, 252.0, 100.0))
	_facts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for seat: Hearts.Seat in Hearts.seats():
		var pill: SeatPill = SeatPill.new(PLATES[seat])
		pill.name = "Plate%s" % HandText.seat_name(seat)
		pill.title.text = HandText.seat_name(seat)
		add_child(pill)
		_pills[seat] = pill
		_points[seat] = pill.points
	pad.position = Vector2(20.0, 560.0)
	pad.hide()
	add_child(pad)
	words = HudWords.new(_facts, _points)
	_build_tools()
	_build_strip()
	add_child(keys)
	_build_panel()
	add_child(_light)


#region What the adapter and the stage set


## The facts that hold for the whole match: what is shown, how long the
## match runs and the rules in play, as the session accepted them.
##
## A seed names every card of the deal, so a concealed table does not show
## it while a hand is in play. It is given with the score, where the deal
## can be noted and played again. An open table shows it all along.
func show_setup(setup: HandSetup, rules: HeartsRulesSnapshot, changed_rules: String) -> void:
	var open: bool = setup.visibility == Hearts.Visibility.OPEN
	# The words of the menu: a concealed table is "face down" to a player.
	var shown: String = "face up" if open else "face down"
	_setup_text = "Hands %s" % shown
	_seed_text = ""
	if setup.source == HandSetup.Source.SEED:
		_seed_text = "Seed %d" % setup.seed_value
		if open:
			_setup_text = "%s  ·  hands %s" % [_seed_text, shown]
	match setup.length.kind:
		MatchLength.Kind.ONE_HAND:
			_length_text = "One hand"
		MatchLength.Kind.FIXED_HANDS:
			_length_text = "of %d" % setup.length.hand_count
		MatchLength.Kind.TO_TARGET:
			_length_text = "to %d points" % rules.policies.target_score
	_goal.text = HeartsRuleText.goal_reminder(rules.heart_points, rules.queen_of_spades_points)
	_rules.text = changed_rules
	_refresh_facts()


## Points, totals, card counts and the state of hearts from a snapshot.
func show_view(view: TableSnapshot) -> void:
	if view.hand_number != _hand_number:
		_hearts_broken = false
	_hand_number = view.hand_number
	var totals: Array[int] = view.totals
	var scores: Array[int] = view.scores
	for seat_view: TableSeatView in view.seats:
		var seat: Hearts.Seat = seat_view.seat
		_plate_hand[seat] = scores[seat]
		_plate_total[seat] = str(totals[seat]) if seat < totals.size() else ""
		_write_plate(seat)
	var broke: bool = view.hearts_broken and not _hearts_broken
	_hearts_broken = view.hearts_broken
	_write_pad()
	_refresh_facts()
	if broke:
		hearts_broke.emit()


## Marks the seat that is playing. Pass -1 for nobody.
func show_turn(seat: int) -> void:
	_light.clear()
	for each: Hearts.Seat in Hearts.seats():
		var active: bool = each == seat
		var name_text: String = HandText.seat_name(each)
		if active:
			name_text += "  ·  %s" % TURN_TEXTS[Hearts.is_learner(each)]
		_pills[each].title.text = name_text
		_pills[each].active = active
		if active and not reduced_motion and not quick:
			_light.flash([PLATES[each]], 0.38)


func set_pass_text(text: String) -> void:
	_pass_text = text
	_refresh_facts()


func set_line(text: String) -> void:
	_line.text = text
	_fit_strip()


func set_caption(text: String) -> void:
	_caption.text = text
	_fit_strip()


func set_help(muted: bool, reduced: bool, fast: bool) -> void:
	(
		keys
		. write(
			[
				"Left, Right\tchoose a card",
				"Enter, Space\tplay it, or go on",
				"P\tpass the chosen cards",
				"R\tdeal this hand again",
				"O\tsettings",
				"F\t%s" % ("play at normal speed" if fast else "play faster"),
				"M\t%s" % ("sound on" if muted else "sound off"),
				"V\t%s" % ("all motion" if reduced else "less motion"),
				"Esc\t%s" % ("leave the table" if hosted else "menu"),
			]
		)
	)


## Shows the score of a finished hand. The buttons wake up with
## [method ready_scores], once the session waits for the learner.
func show_scores(board: ScoreBoard) -> void:
	halt()
	_board = board
	_panel_title.text = "Match over" if board.match_over else "Hand %d" % board.hand_number
	_panel_note.text = ""
	if board.has_shooter:
		_panel_note.text = (
			"%s shot the moon: every heart and the queen of spades."
			% HandText.seat_name(board.shooter)
		)
	_panel_note.visible = board.has_shooter
	_panel_result.text = HandText.match_result(board) if board.match_over else ""
	_panel_result.visible = board.match_over
	_panel_seed.text = _seed_text
	look_back = null
	for seat: Hearts.Seat in Hearts.seats():
		_plate_hand[seat] = board.taken[seat]
	_advance.text = "Play again (Enter)" if board.match_over else "Next hand (Enter)"
	if hosted:
		_advance.text = "Continue (Enter)"
	_menu.visible = not hosted
	_awake = false
	_arm()
	_fill_cells(0.0)
	_panel.show()
	if reduced_motion or count_seconds <= 0.0:
		_fill_cells(1.0)
		return
	_count = create_tween()
	var pace: float = HandBoard.FAST_FACTOR if quick else 1.0
	(
		_count
		. tween_method(_fill_cells, 0.0, 1.0, count_seconds * pace)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	_count.tween_callback(_mark_leaders)


## The session now waits for the learner: wake the buttons, after a moment
## so that a press meant for a card cannot answer the score.
func ready_scores() -> void:
	if not _panel.visible:
		return
	if min_read_seconds <= 0.0:
		_wake()
		return
	_guard = create_tween()
	_guard.tween_interval(min_read_seconds)
	_guard.tween_callback(_wake)


## Takes the score panel down. Its buttons take no press and hold no focus
## until a score is shown and woken again.
func hide_scores() -> void:
	halt()
	_awake = false
	_arm()
	_panel.hide()
	_panel_seed.text = ""
	_board = null


## Stops the running count and the read guard.
func halt() -> void:
	if _guard != null:
		_guard.kill()
	_guard = null
	_finish_motion()


func _mark_leaders() -> void:
	var plates: Array[Rect2] = []
	for seat: Hearts.Seat in _board.leaders:
		plates.append(PLATES[seat])
	_light.flash(plates, 0.3 if quick else 0.78)


func _finish_motion() -> void:
	_light.clear()
	if _count != null:
		_count.kill()
	_count = null
	if _board != null and _panel.visible:
		_fill_cells(1.0)


#endregion

#region What tests and the scripted run read


func line_text() -> String:
	return _line.text


func caption_text() -> String:
	return _caption.text


func facts_text() -> String:
	return _facts.text


func rules_text() -> String:
	return "%s\n%s" % [_goal.text, _rules.text]


func plate_text(seat: Hearts.Seat) -> String:
	return "%s\n%s" % [_pills[seat].title.text, _points[seat].text]


func is_score_shown() -> bool:
	return _panel.visible


## True once the score panel takes a press.
func is_score_ready() -> bool:
	return _panel.visible and not _advance.disabled


## The whole score panel as text, one row per line.
func score_text() -> String:
	if not _panel.visible:
		return ""
	var lines: PackedStringArray = PackedStringArray([_panel_title.text])
	for row: int in range(Hearts.SEAT_COUNT):
		var cells: PackedStringArray = PackedStringArray()
		for column: int in range(COLUMNS.size()):
			cells.append(_cells[row * COLUMNS.size() + column].text)
		lines.append(" ".join(cells))
	for label: Label in [_panel_note, _panel_result, _panel_back, _panel_seed]:
		if label.visible and not label.text.is_empty():
			lines.append(label.text)
	return "\n".join(lines)


func press_advance() -> void:
	if is_score_ready():
		_advance.pressed.emit()


#endregion


func _exit_tree() -> void:
	halt()


func _wake() -> void:
	if not _panel.visible:
		return
	_awake = true
	_arm()


## The score's buttons take a press only once the guard has run out and
## nothing covers the table. Enter then answers the score.
func _arm() -> void:
	var live: bool = _awake and not covered and _panel.visible
	for button: Button in [_advance, _menu]:
		if not live and button.has_focus():
			button.release_focus()
		button.disabled = not live
	if live and not _advance.has_focus():
		_advance.grab_focus()


func _refresh_facts() -> void:
	var lines: PackedStringArray = PackedStringArray()
	if _hand_number > 0:
		var hand: String = "Hand %d" % _hand_number
		if _length_text.begins_with("One"):
			hand = _length_text
		elif not _length_text.is_empty():
			hand += " %s" % _length_text
		lines.append(hand)
	if not _pass_text.is_empty():
		lines.append(_pass_text)
	lines.append("Hearts are broken" if _hearts_broken else "Hearts not broken yet")
	if reminders:
		lines.append(_setup_text)
	_facts.text = "\n".join(lines)


## The strip is on screen only while it has something to say.
func _fit_strip() -> void:
	_line.visible = not _line.text.is_empty()
	_caption.visible = not _caption.text.is_empty()
	_strip.visible = _line.visible or _caption.visible
	_strip.size = Vector2(STRIP.size.x, 0.0)


func _write_plate(seat: Hearts.Seat) -> void:
	_points[seat].text = "%d pt%s" % [_plate_hand[seat], "" if _plate_hand[seat] == 1 else "s"]


## Totals belong to a match. A single hand has none to keep.
func _write_pad() -> void:
	var one_hand: bool = _length_text.begins_with("One") or _hand_number == 0
	var title: String = "" if one_hand else "Hand %d, %s" % [_hand_number, _length_text]
	pad.show_totals(title.trim_suffix(" points"), _plate_total)


## The score table with the totals [param progress] of the way from where
## they stood to where the board puts them. The seat plates run with it,
## so the table never shows two totals for one seat.
func _fill_cells(progress: float) -> void:
	if _board == null:
		return
	var width: int = COLUMNS.size()
	for seat: Hearts.Seat in Hearts.seats():
		var before: int = _board.totals_before[seat]
		var after: int = _board.totals_after[seat]
		var row: int = seat * width
		_cells[row].text = HandText.seat_name(seat)
		_cells[row + 1].text = str(_board.taken[seat])
		_cells[row + 2].text = "%+d" % _board.points[seat] if _board.points[seat] != 0 else "0"
		_cells[row + 3].text = str(before + roundi((after - before) * progress))
		_plate_total[seat] = _cells[row + 3].text
		_write_plate(seat)
		var leads: bool = progress >= 1.0 and _board.leaders.has(seat)
		for column: int in range(width):
			_cells[row + column].add_theme_color_override(
				"font_color", TableSkin.worn().accent if leads else TableSkin.worn().text
			)
		if leads:
			_cells[row].text += "  ·  lowest"
	_write_pad()


func _text(text: String, font_size: int, bold: bool, box: Rect2) -> Label:
	var label: Label = ExampleStyle.label(text, font_size, bold)
	label.position = box.position
	label.size = box.size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label


func _build_tools() -> void:
	_tools.position = Vector2(460.0, 8.0)
	_tools.size = Vector2(800.0, 30.0)
	add_child(_tools)


func _build_strip() -> void:
	var strip: PanelContainer = PanelContainer.new()
	_strip = strip
	strip.name = "StatusStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.04, 0.08, 0.07, 0.72)
	box.set_corner_radius_all(18)
	box.set_content_margin_all(4)
	strip.add_theme_stylebox_override("panel", box)
	strip.position = STRIP.position
	strip.custom_minimum_size = Vector2(STRIP.size.x, 0.0)
	strip.size = STRIP.size
	# It grows upward from the learner's cards and is as tall as its words.
	strip.resized.connect(func() -> void: strip.position.y = STRIP.end.y - strip.size.y)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	strip.add_child(column)
	_line = ExampleStyle.label("", 20)
	_line.add_theme_font_override("font", TableSkin.worn().dialogue_font)
	_line.add_theme_color_override("font_color", TableSkin.worn().title)
	_caption = ExampleStyle.label("", 17)
	for label: Label in [_line, _caption]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.clip_text = true
		label.custom_minimum_size = Vector2(STRIP.size.x - 30.0, 24.0)
		column.add_child(label)
	strip.hide()
	add_child(strip)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "ScorePanel"
	# Above the table's effects, so a moon never covers the score.
	_panel.z_index = 200
	_panel.add_theme_stylebox_override("panel", ExampleStyle.panel_box())
	_panel.position = Vector2(350.0, 132.0)
	_panel.custom_minimum_size = Vector2(580.0, 350.0)
	_panel.size = Vector2(580.0, 350.0)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	_panel_title = ExampleStyle.title("", 32)
	column.add_child(_panel_title)
	_panel_note = ExampleStyle.label("", 18, true)
	_panel_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_panel_note)
	var grid: GridContainer = GridContainer.new()
	grid.columns = COLUMNS.size()
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(grid)
	for heading: String in COLUMNS:
		var head: Label = ExampleStyle.label(heading, 17)
		head.add_theme_color_override("font_color", TableSkin.worn().text_muted)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(head)
	for index: int in range(Hearts.SEAT_COUNT * COLUMNS.size()):
		var cell: Label = ExampleStyle.label("", 22, index % COLUMNS.size() == 0)
		if index % COLUMNS.size() == 0:
			cell.custom_minimum_size = Vector2(220.0, 0.0)
		else:
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cell.custom_minimum_size = Vector2(84.0, 0.0)
		grid.add_child(cell)
		_cells.append(cell)
	_panel_result = ExampleStyle.label("", 20, true)
	_panel_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_panel_result)
	_panel_back = ExampleStyle.label("", 17)
	_panel_back.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_back.add_theme_color_override("font_color", TableSkin.worn().title)
	column.add_child(_panel_back)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(row)
	_panel_seed = ExampleStyle.label("", 16)
	# Named for what it is for. The table scans its node names for a seed.
	_panel_seed.name = "ScoreReplay"
	_panel_seed.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	_panel_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_panel_seed)
	_menu = ExampleStyle.button("Menu (Esc)", 18)
	_menu.pressed.connect(menu_pressed.emit)
	_menu.disabled = true
	row.add_child(_menu)
	_advance = ExampleStyle.button("Next hand (Enter)", 18)
	_advance.pressed.connect(advance_pressed.emit)
	_advance.disabled = true
	row.add_child(_advance)
	_panel.hide()
	add_child(_panel)
