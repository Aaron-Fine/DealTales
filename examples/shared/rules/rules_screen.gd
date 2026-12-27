# SPDX-License-Identifier: MPL-2.0
class_name RulesScreen
extends Control
## The rules of a match, one at a time, each with its worked example drawn
## with real card faces. The menu opens it for the rules chosen there and
## the table opens it for the rules of the match in play.
##
## Everything on it comes from the [RuleReferenceEntry] list it is given,
## which [HeartsRulesReference] builds from a rules snapshot alone. No
## card on it is a card of anybody's hand: the examples are the rules'
## own, the same whatever was dealt.
##
## Up and Down choose a rule. Whoever opened the screen closes it, on
## [signal back_requested] or on Esc.

## The learner asked to go back.
signal back_requested

const LIST_LEFT: float = 20.0
const LIST_WIDTH: float = 300.0
const PAGE_LEFT: float = 340.0
const PAGE_WIDTH: float = 920.0
const TOP: float = 62.0
const CARD_SCALE: float = 0.7
const CARD_STEP: float = 76.0
const MAY_PLAY: String = "may play"
const MAY_NOT: String = "may not"
const DIRECTION_WORDS: Dictionary[Hearts.PassDirection, String] = {
	Hearts.PassDirection.LEFT: "to the left",
	Hearts.PassDirection.RIGHT: "to the right",
	Hearts.PassDirection.ACROSS: "across",
	Hearts.PassDirection.HOLD: "no pass",
}

## The rules to show. Set before the screen enters the tree.
var entries: Array[RuleReferenceEntry] = []
## Written under the heading: which match or which choices these are.
var heading_text: String = "Rules in play"
var subtitle: String = ""

var _buttons: Array[Button] = []
var _title: Label
var _text: Label
var _page: PanelContainer
var _rule: ColorRect
var _worked: Label
var _caption: Label
var _outcome: Label
var _area: Control
var _back: Button
var _selected: int = -1
var _faces: Array[LessonCardFace] = []
var _notes: Array[Label] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var felt: ColorRect = ColorRect.new()
	felt.color = TableSkin.worn().felt_dark
	felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ExampleStyle.dress(felt)
	add_child(felt)
	var heading: Label = ExampleStyle.title(heading_text, 28)
	heading.position = Vector2(LIST_LEFT, 12.0)
	add_child(heading)
	var hint: Label = ExampleStyle.label(subtitle, 15)
	hint.name = "RulesSubtitle"
	hint.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	hint.position = Vector2(PAGE_LEFT, 22.0)
	add_child(hint)
	_build_list()
	_build_page()
	_back = ExampleStyle.button("Back (Esc)", 18)
	_back.name = "RulesBack"
	_back.position = Vector2(LIST_LEFT, 656.0)
	_back.pressed.connect(back_requested.emit)
	add_child(_back)
	_fence_focus()
	if entries.is_empty():
		_title.text = "These rules cannot be played together."
		_text.text = "Change the settings, then look again."
		_back.grab_focus.call_deferred()
		return
	select(0)
	focus_list.call_deferred()


## Puts keyboard focus on the chosen rule in the list.
func focus_list() -> void:
	if is_inside_tree() and _selected >= 0:
		_buttons[_selected].grab_focus()
	elif is_inside_tree():
		_back.grab_focus()


## Shows one rule and its example.
func select(index: int) -> void:
	if index < 0 or index >= entries.size() or index == _selected:
		return
	_selected = index
	for at: int in range(_buttons.size()):
		_buttons[at].text = ("> " if at == index else "   ") + entries[at].title
	var entry: RuleReferenceEntry = entries[index]
	_title.text = entry.title
	_text.text = entry.text
	_clear_example()
	var example: RuleExample = entry.example
	_worked.visible = example != null
	_rule.visible = example != null
	_area.visible = example != null
	_caption.text = example.caption if example != null else ""
	_caption.visible = not _caption.text.is_empty()
	_outcome.text = example.outcome if example != null else ""
	_outcome.visible = example != null
	if example != null:
		_draw_example(example)
	# The page keeps the height of the last rule until it is told otherwise.
	_shrink.call_deferred()


func _shrink() -> void:
	if is_inside_tree():
		await get_tree().process_frame
	_page.reset_size()


#region What tests and the scripted run read


func selected_index() -> int:
	return _selected


func selected_key() -> StringName:
	return entries[_selected].key if _selected >= 0 else &""


func entry_button(index: int) -> Button:
	return _buttons[index]


func back_button() -> Button:
	return _back


## Every word of the page on screen, a line each.
func page_text() -> String:
	var lines: PackedStringArray = PackedStringArray(
		[_title.text, _text.text, _caption.text, _outcome.text]
	)
	for note: Label in _notes:
		lines.append(note.text)
	return "\n".join(lines)


## The card faces of the example on screen, in the order drawn, each
## with its marks: "QS", "QS dimmed" or "AS marked".
func page_cards() -> Array[String]:
	var cards: Array[String] = []
	for face: LessonCardFace in _faces:
		var text: String = String(CardPicture.card_of(face).id)
		if face.dimmed:
			text += " dimmed"
		if not face.tag.is_empty():
			text += " marked"
		cards.append(text)
	return cards


## What [method page_cards] must read for an example, from the example
## alone: its trick, then its hand.
static func cards_of(example: RuleExample) -> Array[String]:
	var cards: Array[String] = []
	if example == null:
		return cards
	for play: TrickPlay in example.trick:
		var wins: bool = example.has_winner and play.seat == example.winner
		cards.append(String(play.card.id) + (" marked" if wins else ""))
	for card: PlayingCard in example.hand:
		var barred: bool = not example.illegal.is_empty() and not example.legal.has(card)
		cards.append(String(card.id) + (" dimmed" if barred else ""))
	for row: RuleExample.Row in example.rows:
		for card: PlayingCard in row.cards:
			cards.append(String(card.id))
	return cards


## What on the page in view is not the rules' own: a word or a card face
## that a page built from [param fresh] would not show. [param fresh] is
## the reference built again from the rules alone. The page may show any
## card, since a rule's example is fixed by the rules, but nothing on it
## may follow from what was dealt. Empty when the page is clean.
func strays(fresh: Array[RuleReferenceEntry]) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if fresh.size() != entries.size():
		found.append("the rules page lists %d rules, not %d" % [entries.size(), fresh.size()])
		return found
	if _selected < 0:
		return found
	var entry: RuleReferenceEntry = fresh[_selected]
	var page: String = page_text()
	var example: RuleExample = entry.example
	var wanted: PackedStringArray = PackedStringArray([entry.title, entry.text])
	if example != null:
		wanted.append(example.caption)
		wanted.append(example.outcome)
	for text: String in wanted:
		if not page.contains(text):
			found.append("the rules page lacks: %s" % text)
	var drawn: Array[String] = page_cards()
	var cards: Array[String] = cards_of(example)
	if drawn != cards:
		found.append("the rules page draws %s, the rules give %s" % [drawn, cards])
	for line: String in page.split("\n", false):
		if not wanted.has(line) and _names_a_card(line):
			found.append("the rules page says more than the rules: %s" % line)
	return found


## The faces of the example on screen, for a check of what is drawn.
func page_faces() -> Array[LessonCardFace]:
	return _faces.duplicate()


## The whole of the page on screen as one string.
func page_fingerprint() -> String:
	return "%s\n%s" % [page_text(), " ".join(page_cards())]


#endregion


static func _names_a_card(line: String) -> bool:
	var lower: String = line.to_lower()
	for card: PlayingCard in PlayingCard.deck():
		if lower.contains(HeartsRuleText.card_name(card).to_lower()):
			return true
		if line.contains(HeartsRuleText.card_label(card)):
			return true
	return false


## Keeps the arrow keys and Tab on the list and the Back button, so focus
## cannot wander to a card of a table under the page.
func _fence_focus() -> void:
	var stops: Array[Button] = _buttons.duplicate()
	stops.append(_back)
	for index: int in range(stops.size()):
		var stop: Button = stops[index]
		var before: Button = stops[maxi(index - 1, 0)]
		var after: Button = stops[mini(index + 1, stops.size() - 1)]
		stop.focus_neighbor_left = stop.get_path_to(stop)
		stop.focus_neighbor_right = stop.get_path_to(stop)
		stop.focus_neighbor_top = stop.get_path_to(before)
		stop.focus_neighbor_bottom = stop.get_path_to(after)
		stop.focus_previous = stop.get_path_to(before)
		stop.focus_next = stop.get_path_to(after)


func _build_list() -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "RuleList"
	column.position = Vector2(LIST_LEFT, TOP)
	column.custom_minimum_size = Vector2(LIST_WIDTH, 0.0)
	column.add_theme_constant_override("separation", 6)
	if entries.size() > 12 and heading_text == "Notebook":
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.position = column.position
		scroll.size = Vector2(LIST_WIDTH + 18, 580)
		scroll.follow_focus = true
		column.position = Vector2.ZERO
		add_child(scroll)
		scroll.add_child(column)
	else:
		add_child(column)
	for index: int in range(entries.size()):
		var made: Button = ExampleStyle.button(entries[index].title, 17)
		made.name = "Rule_%s" % entries[index].key
		made.alignment = HORIZONTAL_ALIGNMENT_LEFT
		made.custom_minimum_size = Vector2(LIST_WIDTH, 0.0)
		made.clip_text = true
		made.focus_entered.connect(select.bind(index))
		made.pressed.connect(select.bind(index))
		column.add_child(made)
		_buttons.append(made)


func _build_page() -> void:
	var panel: PanelContainer = PanelContainer.new()
	_page = panel
	panel.name = "RulePage"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = ExampleStyle.panel_box(1)
	box.bg_color = Color(0.05, 0.07, 0.09, 0.72)
	box.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", box)
	panel.position = Vector2(PAGE_LEFT, TOP)
	panel.custom_minimum_size = Vector2(PAGE_WIDTH, 634.0)
	panel.size = panel.custom_minimum_size
	add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	_title = ExampleStyle.label("", 26, true)
	_title.add_theme_color_override("font_color", TableSkin.worn().accent)
	column.add_child(_title)
	_text = ExampleStyle.label("", 19)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_text)
	_rule = ColorRect.new()
	_rule.color = Color(TableSkin.worn().panel_border, 0.35)
	_rule.custom_minimum_size = Vector2(0.0, 1.0)
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_rule)
	_worked = ExampleStyle.label("An example", 17, true)
	_worked.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	column.add_child(_worked)
	_caption = ExampleStyle.label("", 18)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_caption)
	_area = Control.new()
	_area.name = "ExampleCards"
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.custom_minimum_size = Vector2(PAGE_WIDTH - 36.0, 10.0)
	column.add_child(_area)
	_outcome = ExampleStyle.label("", 19, true)
	_outcome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_outcome)


func _clear_example() -> void:
	for face: LessonCardFace in _faces:
		face.queue_free()
	for note: Label in _notes:
		note.queue_free()
	_faces.clear()
	_notes.clear()


## Draws what the example holds, a row for each kind: the cards on the
## table, the cards a seat holds, the passes, a hand's points, a match's
## totals. Every mark is also written out, so none rests on colour.
func _draw_example(example: RuleExample) -> void:
	var y: float = 0.0
	if not example.trick.is_empty():
		y = _draw_trick(example, y)
	if not example.hand.is_empty():
		y = _draw_hand(example, y)
	for row: RuleExample.Row in example.rows:
		y = _draw_row(row, y)
	if not example.directions.is_empty():
		var parts: Array[String] = []
		for index: int in range(example.directions.size()):
			parts.append("Hand %d\n%s" % [index + 1, DIRECTION_WORDS[example.directions[index]]])
		y = _draw_columns(parts, y)
	if not example.taken.is_empty():
		var parts: Array[String] = []
		for seat: Hearts.Seat in Hearts.seats():
			parts.append(
				(
					"%s\ntook %d\n%s %d"
					% [
						HandText.seat_name(seat),
						example.taken[seat],
						_verb(seat, "scores", "score"),
						example.charged[seat]
					]
				)
			)
		y = _draw_columns(parts, y)
	if not example.totals.is_empty():
		var parts: Array[String] = []
		for seat: Hearts.Seat in Hearts.seats():
			var words: String = "%s\n%d" % [HandText.seat_name(seat), example.totals[seat]]
			if example.winners.has(seat):
				words += "\n%s" % _verb(seat, "wins", "win")
			parts.append(words)
		y = _draw_columns(parts, y)
	_area.custom_minimum_size.y = maxf(y, 10.0)


func _draw_trick(example: RuleExample, top: float) -> float:
	_row_heading("On the table", top)
	var size_of: Vector2 = CardPicture.FULL_SIZE * CARD_SCALE
	var x: float = 0.0
	for play: TrickPlay in example.trick:
		var face: LessonCardFace = _face(play.card, Vector2(x, top + 26.0))
		var words: String = HandText.seat_name(play.seat)
		var wins: bool = example.has_winner and play.seat == example.winner
		if wins:
			face.tag = CardPicture.WINS
			words += "\n%s it" % _verb(play.seat, "takes", "take")
		_note(words, Vector2(x - 20.0, top + 28.0 + size_of.y), 15, wins, size_of.x + 40.0)
		x += size_of.x + 44.0
	return top + 26.0 + size_of.y + 50.0


func _draw_hand(example: RuleExample, top: float) -> float:
	var heading: String = "A seat holds"
	if example.has_seat:
		heading = (
			"%s %s" % [HandText.seat_name(example.seat), _verb(example.seat, "holds", "hold")]
		)
	_row_heading(heading, top)
	var size_of: Vector2 = CardPicture.FULL_SIZE * CARD_SCALE
	var count: int = example.hand.size()
	var step: float = CARD_STEP
	if count > 1:
		step = minf(CARD_STEP, (_area.custom_minimum_size.x - size_of.x) / (count - 1))
	var marked: bool = not example.illegal.is_empty()
	for index: int in range(count):
		var card: PlayingCard = example.hand[index]
		var face: LessonCardFace = _face(card, Vector2(index * step, top + 26.0))
		if not marked:
			continue
		var legal: bool = example.legal.has(card)
		face.dimmed = not legal
		_note(
			MAY_PLAY if legal else MAY_NOT,
			Vector2(index * step - 4.0, top + 28.0 + size_of.y),
			14,
			legal,
			size_of.x + 8.0
		)
	return top + 26.0 + size_of.y + (30.0 if marked else 10.0)


## A row of cards of a two-player game with what it comes to beside it.
func _draw_row(row: RuleExample.Row, top: float) -> float:
	_row_heading(row.heading, top)
	var size_of: Vector2 = CardPicture.FULL_SIZE * CARD_SCALE
	for index: int in range(row.cards.size()):
		_face(row.cards[index], Vector2(index * CARD_STEP, top + 24.0))
	var left: float = row.cards.size() * CARD_STEP + 16.0
	var room: float = _area.custom_minimum_size.x - left
	var note: Label = _note(row.result, Vector2(left, top + 24.0), 18, true, room)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size = Vector2(room, size_of.y)
	return top + 24.0 + size_of.y + 12.0


## Short blocks of words side by side, for what an example has no cards
## for.
func _draw_columns(parts: Array[String], top: float) -> float:
	var lines: int = 1
	for index: int in range(parts.size()):
		_note(parts[index], Vector2(index * 180.0, top + 4.0), 18, false, 170.0)
		lines = maxi(lines, parts[index].count("\n") + 1)
	return top + 12.0 + lines * 24.0


## The verb that agrees with a seat's name: the learner's seat is "You",
## so it takes, scores, holds and wins in the second person.
static func _verb(seat: Hearts.Seat, third_person: String, second_person: String) -> String:
	return second_person if Hearts.is_learner(seat) else third_person


func _face(card: PlayingCard, at: Vector2) -> LessonCardFace:
	var face: LessonCardFace = CardPicture.make(card, CARD_SCALE)
	face.position = at
	_area.add_child(face)
	_faces.append(face)
	return face


func _note(text: String, at: Vector2, font_size: int, bold: bool, width: float) -> Label:
	var note: Label = ExampleStyle.label(text, font_size, bold)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.position = at
	note.size = Vector2(width, 20.0)
	_area.add_child(note)
	_notes.append(note)
	return note


func _row_heading(text: String, top: float) -> void:
	var note: Label = _note(text, Vector2(0.0, top), 15, false, 300.0)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	note.add_theme_color_override("font_color", TableSkin.worn().text_muted)
