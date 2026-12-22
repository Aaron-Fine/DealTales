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
signal review_pressed
## The learner asked for the menu from the score panel.
signal menu_pressed
## A snapshot showed hearts broken for the first time in this hand.
signal hearts_broke

const PLATES: Dictionary[Hearts.Seat, Rect2] = {
	Hearts.Seat.WILLIAM: Rect2(306.0, 62.0, 172.0, 60.0),
	Hearts.Seat.EMILY: Rect2(960.0, 190.0, 300.0, 60.0),
	Hearts.Seat.LEARNER: Rect2(20.0, 628.0, 176.0, 60.0),
	Hearts.Seat.JAMES: Rect2(20.0, 190.0, 300.0, 60.0),
}
const TURN_TEXTS: Dictionary[bool, String] = {true: "your turn", false: "playing"}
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

var offers_review: bool:
	get:
		return _review.is_visible_in_tree()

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
			shown.append(cell.text if _panel.visible and cell.visible else "")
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

var _single: bool
var _number: int
var _led: String = ""
var _badge: SpeakerBadge = SpeakerBadge.new()
var _goal: Label
var _rules: Label
var _help: Label
var _facts: Label
var _line: Label
var _caption: Label
var _names: Dictionary[Hearts.Seat, Label] = {}
var _points: Dictionary[Hearts.Seat, Label] = {}
var _setup_text: String = ""
## "Seed 11" for a seeded match, else empty. Shown with the score.
var _seed_text: String = ""
var _plate_hand: Array[int] = [0, 0, 0, 0]
var _plate_total: Array[String] = ["", "", "", ""]
var _plate_cards: Array[int] = [0, 0, 0, 0]
var _length_text: String = ""
var _pass_text: String = ""
var _hand_number: int = 0
var _hearts_broken: bool = false
var _panel: PanelContainer
var _panel_title: Label
var _panel_note: Label
var _panel_result: Label
var _panel_seed: Label
var _strip: PanelContainer
var _grid: GridContainer = GridContainer.new()
var _cells: Array[Label] = []
var _allow_review: bool
var _review: Button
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
	_text("Hearts", 22, true, Rect2(20.0, 8.0, 280.0, 30.0))
	_goal = _text("", 16, true, Rect2(20.0, 40.0, 282.0, 44.0))
	_goal.name = "GoalReminder"
	_goal.add_theme_color_override("font_color", ExampleStyle.ACCENT)
	_rules = _text("", 14, false, Rect2(20.0, 88.0, 282.0, 96.0))
	_rules.add_theme_color_override("font_color", ExampleStyle.TEXT_MUTED)
	_help = _text("", 13, false, Rect2(600.0, 40.0, 660.0, 20.0))
	_help.autowrap_mode = TextServer.AUTOWRAP_OFF
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_help.add_theme_color_override("font_color", ExampleStyle.TEXT_MUTED)
	_facts = _text("", 16, false, Rect2(960.0, 62.0, 300.0, 110.0))
	_facts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for seat: Hearts.Seat in Hearts.seats():
		var box: Rect2 = PLATES[seat]
		var right: bool = seat == Hearts.Seat.WILLIAM or seat == Hearts.Seat.EMILY
		_names[seat] = _text(HandText.seat_name(seat), 20, true, Rect2(box.position, box.size))
		_points[seat] = _text("", 16, false, Rect2(box.position + Vector2(0.0, 27.0), box.size))
		for label: Label in [_names[seat], _points[seat]]:
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			if right:
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	words = HudWords.new(_facts, _points)
	_build_tools()
	_build_strip()
	_build_panel()
	add_child(_light)
	add_child(_badge)


#region What the adapter and the stage set


## The facts that hold for the whole match: what is shown, how long the
## match runs and the rules in play, as the session accepted them.
##
## A seed names every card of the deal, so a concealed table does not show
## it while a hand is in play. It is given with the score, where the deal
## can be noted and played again. An open table shows it all along.
func show_setup(setup: HandSetup, rules: HeartsRulesSnapshot, changed_rules: String) -> void:
	_allow_review = setup.allow_review and setup.source != HandSetup.Source.FIXTURE
	var open: bool = setup.visibility == Hearts.Visibility.OPEN
	# The words of the menu: a concealed table is "face down" to a player.
	var shown: String = "face up" if open else "face down"
	_setup_text = "Hands %s" % shown
	_seed_text = ""
	if setup.source == HandSetup.Source.SEED:
		_seed_text = "Seed %d" % setup.seed_value
		if open:
			_setup_text = "%s  ·  hands %s" % [_seed_text, shown]
	_single = setup.length.hand_count == 1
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
	_number = mini(view.tricks_settled + 1, HeartsDeal.HAND_SIZE) if view.has_leader else 0
	_led = "" if view.trick.is_empty() else HeartsRuleText.suit_name(view.trick[0].card.suit)
	var totals: Array[int] = view.totals
	var scores: Array[int] = view.scores
	for seat_view: TableSeatView in view.seats:
		var seat: Hearts.Seat = seat_view.seat
		_plate_hand[seat] = scores[seat]
		_plate_total[seat] = str(totals[seat]) if not _single and seat < totals.size() else ""
		_plate_cards[seat] = 0 if seat_view.face_up else seat_view.card_count
		_write_plate(seat)
	var broke: bool = view.hearts_broken and not _hearts_broken
	_hearts_broken = view.hearts_broken
	_refresh_facts()
	if broke:
		hearts_broke.emit()


## Marks the seat that is playing. Pass -1 for nobody.
func show_turn(seat: int, speaker: String = "", play: TrickPlay = null) -> void:
	if play != null and _plate_cards[play.seat] > 0:
		_plate_cards[play.seat] -= 1
		_write_plate(play.seat)
	if play != null and _led.is_empty():
		_led = HeartsRuleText.suit_name(play.card.suit)
		_refresh_facts()
	_badge.hide()
	_light.clear()
	for each: Hearts.Seat in Hearts.seats():
		var active: bool = each == seat
		var name_text: String = HandText.seat_name(each)
		if active:
			name_text += "  ·  %s" % TURN_TEXTS[Hearts.is_learner(each)]
		_names[each].text = name_text
		if active and not reduced_motion and not quick:
			var plate: Rect2 = PLATES[each]
			var width: float = _names[each].get_minimum_size().x
			if _names[each].horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
				plate.position.x += plate.size.x - width
			plate.size = Vector2(width, 26.0)
			_light.flash([plate], 0.38)
		_names[each].add_theme_color_override(
			"font_color", ExampleStyle.ACCENT if active else ExampleStyle.TEXT
		)

		if not speaker.is_empty() and speaker == HandText.seat_name(each):
			var color: Color = SpeakerStyle.color(speaker)
			_names[each].add_theme_color_override("font_color", color)
			_badge.shape = SpeakerStyle.shape(speaker)
			_badge.color = color
			var right: bool = _names[each].horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT
			var room: Rect2 = PLATES[each]
			var x: float = (
				room.end.x - _names[each].get_minimum_size().x - 20
				if right
				else room.position.x + _names[each].get_minimum_size().x + 4
			)
			_badge.position = Vector2(x, room.position.y + 6)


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
	_help.text = (
		"R  Restart hand   ·   F  Speed: %s   ·   M  %s   ·   V  %s   ·   Esc  %s"
		% [
			"fast" if fast else "normal",
			"Unmute" if muted else "Mute",
			"Full motion" if reduced else "Reduce motion",
			"Leave" if hosted else "Menu"
		]
	)


## Shows the score of a finished hand. The buttons wake up with
## [method ready_scores], once the session waits for the learner.
func show_scores(board: ScoreBoard) -> void:
	halt()
	_board = board
	_panel_title.text = (
		"Hand over"
		if _single
		else ("Match over" if board.match_over else "Hand %d" % board.hand_number)
	)
	_panel_note.text = ""
	if board.has_shooter:
		_panel_note.text = (
			"%s shot the moon: every heart and the queen of spades."
			% HandText.seat_name(board.shooter)
		)
	_panel_note.visible = board.has_shooter
	_panel_result.text = _summary(board)
	if board.match_over:
		_panel_result.text += "\n" + HandText.match_result(board)
	var show_points: bool = not _single or board.taken != board.points
	for index: int in range(3, _grid.get_child_count(), COLUMNS.size()):
		(_grid.get_child(index) as Label).visible = not _single
		(_grid.get_child(index - 1) as Label).visible = show_points
	_grid.columns = 2 + int(show_points) + int(not _single)
	_panel_seed.text = _seed_text
	for seat: Hearts.Seat in Hearts.seats():
		_plate_hand[seat] = board.taken[seat]
	_advance.text = "Play again (Enter)" if board.match_over else "Next hand (Enter)"
	if hosted:
		_advance.text = "Continue (Enter)"
	_review.visible = _allow_review
	_help.visible = not _allow_review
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
	_review.hide()
	_help.show()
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
	return "%s\n%s" % [_names[seat].text, _points[seat].text]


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
			var cell: Label = _cells[row * COLUMNS.size() + column]
			if cell.visible:
				cells.append(cell.text)
		lines.append(" ".join(cells))
	for label: Label in [_panel_note, _panel_result, _panel_seed]:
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
	for button: Button in [_advance, _menu, _review]:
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
	if _number > 0:
		var progress: String = "Trick %d of %d" % [_number, HeartsDeal.HAND_SIZE]
		if not _led.is_empty():
			progress += "  ·  %s led" % _led.capitalize()
		lines.append(progress)
	lines.append("Hearts are broken" if _hearts_broken else "Hearts not broken yet")
	lines.append(_setup_text)
	_facts.text = "\n".join(lines)


## The strip is on screen only while it has something to say.
func _fit_strip() -> void:
	_strip.visible = not (_line.text.is_empty() and _caption.text.is_empty())


func _write_plate(seat: Hearts.Seat) -> void:
	var text: String = "Taken %d" % _plate_hand[seat]
	if not _plate_total[seat].is_empty():
		text += "  ·  Total %s" % _plate_total[seat]
	if _plate_cards[seat] > 0:
		# The top plate is narrow: its count goes on a line of its own.
		var joint: String = "\n" if seat == Hearts.Seat.WILLIAM else "  ·  "
		text += "%s%d card%s" % [joint, _plate_cards[seat], "" if _plate_cards[seat] == 1 else "s"]
	_points[seat].text = text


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
		_plate_total[seat] = "" if _single else _cells[row + 3].text
		_write_plate(seat)
		var leads: bool = progress >= 1.0 and _board.leaders.has(seat)
		for column: int in range(width):
			_cells[row + column].add_theme_color_override(
				"font_color", ExampleStyle.ACCENT if leads else ExampleStyle.TEXT
			)
		if leads:
			var title: String = "winner" if _board.match_over else "lowest"
			if _board.is_tie:
				title = "tied " + title
			_cells[row].text += "  ·  " + title


func _summary(board: ScoreBoard) -> String:
	var learner: int = Hearts.Seat.LEARNER
	var place: String = "You " + board.placement(Hearts.Seat.LEARNER)
	if board.has_shooter:
		var points: int = board.taken[board.shooter]
		if board.points[board.shooter] < 0:
			var who: String = (
				"You lose"
				if Hearts.is_learner(board.shooter)
				else "%s loses" % HandText.seat_name(board.shooter)
			)
			return (
				"%s %s %s for shooting the moon." % [place, who, HeartsRuleText.points_text(points)]
			)
		return "%s Each other player adds %s." % [place, HeartsRuleText.points_text(points)]
	var parts: PackedStringArray = []
	var costs: Array[int] = board.trick_costs
	for index: int in range(costs.size()):
		if costs[index] > 0:
			parts.append("trick %d (%d)" % [index + 1, costs[index]])
	if parts.is_empty():
		return place + " You took no points."
	return (
		"%s\nYour %s: %s."
		% [place, HeartsRuleText.points_text(board.taken[learner]), ", ".join(parts)]
	)


func _text(text: String, font_size: int, bold: bool, box: Rect2) -> Label:
	var label: Label = ExampleStyle.label(text, font_size, bold)
	label.position = box.position
	label.size = box.size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label


func _build_tools() -> void:
	_tools.position = Vector2(560.0, 6.0)
	_tools.size = Vector2(700.0, 30.0)
	add_child(_tools)


func _build_strip() -> void:
	var strip: PanelContainer = PanelContainer.new()
	_strip = strip
	strip.name = "StatusStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = ExampleStyle.panel_box(1)
	box.bg_color = Color(0.05, 0.07, 0.09, 0.72)
	box.set_content_margin_all(6)
	strip.add_theme_stylebox_override("panel", box)
	strip.position = Vector2(170.0, 480.0)
	strip.custom_minimum_size = Vector2(940.0, 62.0)
	strip.size = Vector2(940.0, 62.0)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	strip.add_child(column)
	_line = ExampleStyle.label("", 19, true)
	_caption = ExampleStyle.label("", 17)
	for label: Label in [_line, _caption]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.clip_text = true
		label.custom_minimum_size = Vector2(920.0, 24.0)
		column.add_child(label)
	strip.hide()
	add_child(strip)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "ScorePanel"
	# Above the table's effects, so a moon never covers the score.
	_panel.z_index = 200
	_panel.add_theme_stylebox_override("panel", ExampleStyle.panel_box())
	# Grow toward the empty top hand, keeping the score reaction clear.
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.position = Vector2(330.0, 128.0)
	_panel.custom_minimum_size = Vector2(620.0, 338.0)
	_panel.size = Vector2(620.0, 338.0)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_panel.add_child(column)
	_panel_title = ExampleStyle.label("", 26, true)
	_panel_title.add_theme_color_override("font_color", ExampleStyle.ACCENT)
	var heading_row: HBoxContainer = HBoxContainer.new()
	column.add_child(heading_row)
	heading_row.add_child(_panel_title)
	_panel_note = ExampleStyle.label("", 18, true)
	_panel_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_panel_note)
	_grid.columns = COLUMNS.size()
	_grid.add_theme_constant_override("h_separation", 26)
	_grid.add_theme_constant_override("v_separation", 2)
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_grid)
	for heading: String in COLUMNS:
		var head: Label = ExampleStyle.label(heading, 17)
		head.add_theme_color_override("font_color", ExampleStyle.TEXT_MUTED)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_grid.add_child(head)
	for index: int in range(Hearts.SEAT_COUNT * COLUMNS.size()):
		var learner: bool = floori(float(index) / COLUMNS.size()) == Hearts.Seat.LEARNER
		var cell: Label = ExampleStyle.label("", 20, learner or index % COLUMNS.size() == 0)
		if index % COLUMNS.size() == 0:
			cell.custom_minimum_size = Vector2(220.0, 0.0)
		else:
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cell.custom_minimum_size = Vector2(84.0, 0.0)
		if index == Hearts.Seat.LEARNER * COLUMNS.size():
			var chip: StyleBoxFlat = ExampleStyle.panel_box(1)
			chip.bg_color = Color(ExampleStyle.FOCUS, 0.15)
			chip.set_content_margin_all(0)
			chip.content_margin_left = 8
			cell.add_theme_stylebox_override("normal", chip)
		_grid.add_child(cell)
		_cells.append(cell)
	_panel_result = ExampleStyle.label("", 17, true)
	_panel_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_panel_result)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(row)
	_panel_seed = ExampleStyle.label("", 16)
	# Named for what it is for. The table scans its node names for a seed.
	_panel_seed.name = "ScoreReplay"
	_panel_seed.add_theme_color_override("font_color", ExampleStyle.TEXT_MUTED)
	_panel_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_seed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading_row.add_child(_panel_seed)
	_review = ExampleStyle.button("Review the hand (V)", 18)
	_review.pressed.connect(review_pressed.emit)
	_review.disabled = true
	row.add_child(_review)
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
