# SPDX-License-Identifier: MPL-2.0
class_name Lobby
extends Control
## The room before a two-player game: who sits opposite, which rules, what
## is shown and how much is said. Everything has a default, so the first
## button starts a match at once. What is changed here is kept for the
## next visit.

signal play_requested
signal continue_requested
signal rules_requested
signal practice_requested
signal settings_requested
signal story_requested
signal back_requested

const SURE: String = "Give up the waiting match?"
const ROW_LEFT: float = 560.0
const ROW_WIDTH: float = 690.0
const ROW_STEP: float = 74.0
const HABITS: Dictionary[Duel.Character, String] = {
	Duel.Character.JAMES: "James plays by feel. A relaxed table to learn at.",
	Duel.Character.WILLIAM: "William thinks a move ahead and says why.",
	Duel.Character.EMILY: "Emily remembers every card and weighs what is left.",
}
const ABOUT: Dictionary[Duel.GameId, String] = {
	Duel.GameId.CASSINO:
	"Take cards from the table by matching them or by adding them up. A fine first game.",
	Duel.GameId.CRIBBAGE:
	"Keep four cards, give two away, and race around the board with fifteens, pairs and runs.",
	Duel.GameId.GIN:
	"Draw and discard until your cards fall into sets and runs, then knock before it is too late.",
}

var game: Duel.GameId = Duel.GameId.CRIBBAGE
var store: FrontStore

var _buttons: Dictionary[StringName, Button] = {}
var _rows: Array[SettingRow] = []
var _record: Label
var _portrait: Portrait


func _ready() -> void:
	name = "Lobby"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var room: TableRoom = TableRoom.new(Duel.GAME_KEYS[game])
	room.middle = Vector2(640.0, 700.0)
	room.reach = Vector2(1700.0, 780.0)
	room.window_at = Rect2(1160.0, -120.0, 10.0, 10.0)
	add_child(room)
	var title: Label = ExampleStyle.title(Duel.GAME_NAMES[game], 48)
	title.position = Vector2(60.0, 32.0)
	add_child(title)
	_portrait = Portrait.new("", 52.0)
	_portrait.position = Vector2(400.0, 14.0)
	add_child(_portrait)
	_text(ABOUT[game], Vector2(62.0, 122.0), 19, false, 450.0)
	_record = _text("", Vector2(62.0, 204.0), 16, false, 450.0)
	_record.add_theme_color_override("font_color", TableSkin.worn().gold)
	_show_opponent()
	_build_buttons()
	_build_rows()
	var keys: Label = _text(
		"Up and Down choose. Left and Right change a choice. Enter opens. Esc goes back.",
		Vector2(62.0, 684.0),
		15,
		false,
		1100.0
	)
	keys.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	focus_first.call_deferred()


func focus_first() -> void:
	if is_inside_tree():
		var first: StringName = &"continue" if _buttons.has(&"continue") else &"play"
		_buttons[first].grab_focus()


func button(key: StringName) -> Button:
	return _buttons.get(key)


func rows() -> Array[SettingRow]:
	return _rows


func _build_buttons() -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.position = Vector2(60.0, 246.0)
	column.custom_minimum_size = Vector2(400.0, 0.0)
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	var stored: DuelSetup = store.stored_match(game)
	if stored != null:
		var scores: Array[int] = stored.mark.scores
		_add(
			column,
			&"continue",
			(
				"Continue: you %d, %s %d"
				% [scores[0], Duel.character_name(stored.opponent), scores[1]]
			),
			continue_requested
		)
	var fresh: Button = _add(column, &"play", "New match", play_requested)
	if stored != null:
		fresh.pressed.disconnect(play_requested.emit)
		fresh.pressed.connect(_start_over.bind(fresh))
	_add(column, &"rules", "How to play", rules_requested)
	if game == Duel.GameId.CRIBBAGE:
		_add(column, &"practice", "Practice counting hands", practice_requested)
		_add(column, &"story", "Story: The last train", story_requested)
	if game == Duel.GameId.GIN:
		_add(column, &"practice", "Practice discarding", practice_requested)
	_add(column, &"settings", "Settings", settings_requested)
	_add(column, &"back", "All games", back_requested)


## A new match takes the place of the one that waits, so it is asked once
## more before the stored one is dropped.
func _start_over(fresh: Button) -> void:
	if fresh.text == SURE:
		play_requested.emit()
	fresh.text = SURE


func _add(column: VBoxContainer, key: StringName, words: String, pressed: Signal) -> Button:
	var made: Button = ExampleStyle.button(words, 22)
	made.name = "Lobby_%s" % key
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.pressed.connect(pressed.emit)
	column.add_child(made)
	_buttons[key] = made
	return made


func _build_rows() -> void:
	var table: DuelSetup = store.table(game)
	_row(
		"Opponent",
		"",
		func() -> String: return CastNames.put_in(HABITS[table.opponent]),
		func(steps: int) -> void:
			table.opponent = _stepped(Duel.characters(), table.opponent, steps) as Duel.Character
			_show_opponent(),
		func() -> bool: return table.opponent == Duel.Character.JAMES
	)
	for option: DuelOption in table.rules.options():
		var id: StringName = option.id
		_row(
			option.label,
			option.description,
			func() -> String: return option.text_of(table.rules.value(id)),
			func(steps: int) -> void:
				table.rules.choose(id, option.stepped(table.rules.value(id), steps)),
			func() -> bool: return table.rules.value(id) == option.default_value()
		)
	_row(
		"Your opponent’s hand",
		"Face up, your opponent can say what each card is for.",
		func() -> String: return "Face up, to learn from" if table.face_up else "Face down",
		func(_steps: int) -> void: table.face_up = not table.face_up,
		func() -> bool: return not table.face_up
	)
	_row(
		"Commentary",
		"Full: lessons, reasons and praise. Rules only: lessons. Off: a quiet table.",
		func() -> String: return PlaySettings.COMMENTARY_TEXTS[table.commentary],
		func(steps: int) -> void:
			table.commentary = (
				_stepped(Commentary.levels(), table.commentary, steps) as Commentary.Level
			),
		func() -> bool: return table.commentary == Commentary.Level.FULL
	)
	_row(
		"Lessons",
		"Each idea is explained the first time it matters.",
		_lessons_text,
		func(_steps: int) -> void: store.forget_lessons(game),
		func() -> bool: return store.lessons(game).is_empty()
	)


## Who sits opposite, and how it went against them so far.
func _show_opponent() -> void:
	var who: Duel.Character = store.table(game).opponent
	_portrait.who = Duel.character_name(who)
	var words: PackedStringArray = PackedStringArray([store.record_text(game)])
	if store.wins_against(game, who) > 0:
		words.append(
			"%d of them against %s" % [store.wins_against(game, who), Duel.character_name(who)]
		)
	if store.best_of(game) > 0:
		words.append("best %s" % DuelText.points(store.best_of(game)))
	_record.text = "   ·   ".join(words)


func _lessons_text() -> String:
	var had: int = store.lessons(game).size()
	if had == 0:
		return "Explain everything"
	return "%d ideas explained. Change to hear them again." % had


## The value [param steps] along a list, around its end.
static func _stepped(values: Array, now: int, steps: int) -> int:
	return values[posmod(values.find(now) + steps, values.size())]


func _row(
	title: String, about: String, value: Callable, step: Callable, standard: Callable
) -> void:
	var row: SettingRow = SettingRow.new()
	row.title = title
	row.description = about if not about.is_empty() else "Who sits across the table."
	row.value_text = value
	row.step = step
	row.is_default = standard
	row.show_note = false
	row.value_width = 400.0
	row.position = Vector2(ROW_LEFT, 48.0 + ROW_STEP * _rows.size())
	row.custom_minimum_size = Vector2(ROW_WIDTH, ROW_STEP - 10.0)
	add_child(row)
	_rows.append(row)


func _text(words: String, at: Vector2, font_size: int, bold: bool, width: float) -> Label:
	var made: Label = ExampleStyle.label(words, font_size, bold)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.position = at
	made.size = Vector2(width, 30.0)
	add_child(made)
	return made
