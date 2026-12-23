# SPDX-License-Identifier: MPL-2.0
class_name SettingsScreen
extends Control
## The chooser of the example project: one row per setting of the catalog
## in [PlaySettings], and the options of the sitting that are not rules.
##
## The rules column is built from the catalog alone. No setting is named in
## this file, so a setting added to the catalog appears here by itself.
## Whether the chosen values may be played together is asked of the setup's
## own validation. Its typed issues are shown in the rules' words and block
## the start.

## The learner asked to play with the chosen values, with the other hands
## face down or face up. The screen has no row for that: each of its two
## play buttons says which, as the menu's two entries do.
signal start_requested(visibility: Hearts.Visibility)
## The learner asked to go back to the menu.
signal back_requested

const LEFT: float = 20.0
const RIGHT: float = 830.0
const LEFT_WIDTH: float = 790.0
const RIGHT_WIDTH: float = 430.0
const TOP: float = 50.0
## From the top of one row to the top of the next.
const ROW_HEIGHT: float = 62.0
const ROW_GAP: float = 2.0
const LENGTH_TEXTS: Dictionary[MatchLength.Kind, String] = {
	MatchLength.Kind.ONE_HAND: "One hand",
	MatchLength.Kind.FIXED_HANDS: "A number of hands",
	MatchLength.Kind.TO_TARGET: "To the target score",
}

## The choices this screen edits. Set it before the screen enters the tree.
var settings: PlaySettings = PlaySettings.new()

var _rule_rows: Dictionary[StringName, SettingRow] = {}
var _session_rows: Array[SettingRow] = []
var _seed: LineEdit
var _issues: Label
var _start: Button
var _start_open: Button
var _reset: Button
var _presets: Dictionary[StringName, Button] = {}
var _back: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var felt: ColorRect = ColorRect.new()
	felt.color = TableSkin.worn().felt_dark
	felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ExampleStyle.dress(felt)
	add_child(felt)
	_heading("Rules", LEFT, "Left and Right change a value. Shift steps by ten.")
	_heading("This sitting", RIGHT, "")
	var y: float = TOP
	for setting: HeartsSetting in settings.catalog:
		_rule_rows[setting.id] = _place(_rule_row(setting), LEFT, y, LEFT_WIDTH)
		y += ROW_HEIGHT
	_reset = ExampleStyle.button("Reset all rules to default", 17)
	_reset.name = "ResetRules"
	_reset.position = Vector2(LEFT, y + 6.0)
	_reset.pressed.connect(reset_rules)
	add_child(_reset)
	_build_presets(y + 6.0)
	_build_session()
	refresh()
	for row: SettingRow in _rule_rows.values():
		row.grab_focus()
		break


#region What tests and the scripted run read


func rule_ids() -> Array[StringName]:
	return _rule_rows.keys()


func rule_row(setting_id: StringName) -> SettingRow:
	return _rule_rows.get(setting_id)


func session_row(index: int) -> SettingRow:
	return _session_rows[index]


func seed_field() -> LineEdit:
	return _seed


func issues_text() -> String:
	return _issues.text


func can_start() -> bool:
	return not _start.disabled


## The button that starts a normal hand, the other hands face down.
func start_button() -> Button:
	return _start


## The button that starts a hand with every hand face up.
func start_open_button() -> Button:
	return _start_open


## The button of a named set of rules.
func preset_button(preset: StringName) -> Button:
	return _presets.get(preset)


#endregion


## Puts every rule back to its default.
func reset_rules() -> void:
	settings.reset_rules()
	refresh()


## Reads every value again, asks the setup whether it may be played and
## shows what it answered.
func refresh() -> void:
	for row: SettingRow in _rule_rows.values():
		row.refresh()
	for row: SettingRow in _session_rows:
		row.refresh()
	var problems: PackedStringArray = settings.issue_texts()
	_start.disabled = not problems.is_empty()
	_start_open.disabled = _start.disabled
	if problems.is_empty():
		_issues.text = "These rules can be played.\n%s" % settings.rules_line()
		_issues.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	else:
		_issues.text = "Cannot start:\n%s" % "\n".join(problems)
		_issues.add_theme_color_override("font_color", TableSkin.worn().accent)


func _rule_row(setting: HeartsSetting) -> SettingRow:
	var row: SettingRow = SettingRow.new()
	row.name = "Rule_%s" % setting.id
	row.title = PlaySettings.label_of(setting)
	row.description = PlaySettings.description_of(setting)
	row.fixed = setting.is_choice() and setting.option_values().size() < 2
	row.value_text = func() -> String:
		return PlaySettings.value_text_of(setting, settings.value(setting))
	row.is_default = settings.is_default.bind(setting)
	row.step = _step_rule.bind(setting)
	return row


func _step_rule(steps: int, setting: HeartsSetting) -> void:
	var current: int = settings.value(setting)
	if setting.is_choice():
		var options: Array[int] = setting.option_values()
		var index: int = posmod(options.find(current) + signi(steps), options.size())
		settings.values[setting.id] = options[index]
	else:
		settings.values[setting.id] = clampi(current + steps, setting.minimum, setting.maximum)


func _build_session() -> void:
	var length: SettingRow = _session_row("Match length", "Chosen before the first deal.")
	length.value_text = func() -> String: return LENGTH_TEXTS[settings.length_kind]
	length.is_default = func() -> bool: return settings.length_kind == MatchLength.Kind.ONE_HAND
	length.step = func(steps: int) -> void:
		var kinds: Array[MatchLength.Kind] = []
		kinds.assign(MatchLength.Kind.values())
		var index: int = posmod(kinds.find(settings.length_kind) + signi(steps), kinds.size())
		settings.length_kind = kinds[index]
	var hands: SettingRow = _session_row(
		"Number of hands", "Used when the match is a number of hands."
	)
	hands.value_text = func() -> String: return str(settings.hand_count)
	hands.is_default = func() -> bool: return settings.hand_count == 4
	hands.step = func(steps: int) -> void:
		settings.hand_count = clampi(
			settings.hand_count + steps, PlaySettings.MIN_HANDS, PlaySettings.MAX_HANDS
		)
	var speed: SettingRow = _session_row("Speed", "How briskly the other seats play. F changes it.")
	speed.value_text = func() -> String: return "Fast" if settings.fast else "Normal"
	speed.is_default = func() -> bool: return not settings.fast
	speed.step = func(_steps: int) -> void: settings.fast = not settings.fast
	_build_teaching()
	var y: float = TOP
	for row: SettingRow in _session_rows:
		_place(row, RIGHT, y, RIGHT_WIDTH)
		y += ROW_HEIGHT
	_build_seed(y)
	_issues = ExampleStyle.label("", 15)
	_issues.name = "Issues"
	_issues.position = Vector2(RIGHT, y + ROW_HEIGHT)
	_issues.size = Vector2(RIGHT_WIDTH, 84.0)
	_issues.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_issues)
	_start = _start_button("Start", "Play a normal hand", RIGHT, Hearts.Visibility.CONCEALED)
	_start.accessibility_description = "Hands face down. You see only your own cards."
	_start_open = _start_button(
		"StartOpen", "Play with hands face up", RIGHT + 219.0, Hearts.Visibility.OPEN
	)
	_start_open.accessibility_description = "Every hand is shown."
	_back = ExampleStyle.button("Back to menu (Esc)", 17)
	_back.position = Vector2(RIGHT, 671.0)
	_back.pressed.connect(back_requested.emit)
	add_child(_back)


## Named rule sets beside the button that puts the standard ones back. Each
## fills in the rows above it, where the choice can be read and changed.
func _build_presets(y: float) -> void:
	var x: float = LEFT + 262.0
	for preset: StringName in HeartsPresets.ids():
		if preset == HeartsPresets.STANDARD:
			continue
		var made: Button = ExampleStyle.button(HeartsPresets.LABELS[preset], 17)
		made.name = "Preset_%s" % preset
		made.position = Vector2(x, y)
		made.pressed.connect(_use_preset.bind(preset))
		add_child(made)
		x += made.get_combined_minimum_size().x + 10.0
		_presets[preset] = made


## A target score means nothing to a match of one hand, so the short match
## is also played to its target.
func _use_preset(preset: StringName) -> void:
	settings.values.merge(HeartsPresets.values(preset), true)
	if preset == HeartsPresets.SHORT:
		settings.length_kind = MatchLength.Kind.TO_TARGET
	refresh()


## One of the two buttons that start a hand with the chosen values.
func _start_button(key: String, text: String, x: float, shown: Hearts.Visibility) -> Button:
	var made: Button = ExampleStyle.button(text, 17)
	made.name = key
	made.position = Vector2(x, 624.0)
	made.custom_minimum_size = Vector2(211.0, 0.0)
	made.pressed.connect(start_requested.emit.bind(shown))
	add_child(made)
	return made


## How much the table says, who plays how and what earns praise.
func _build_teaching() -> void:
	var talk: SettingRow = _session_row(
		"Commentary", "How much the table explains. C changes it during play."
	)
	talk.value_text = func() -> String: return PlaySettings.COMMENTARY_TEXTS[settings.commentary]
	talk.is_default = func() -> bool: return settings.commentary == Commentary.Level.FULL
	talk.step = func(steps: int) -> void:
		var levels: Array[Commentary.Level] = Commentary.levels()
		var index: int = posmod(levels.find(settings.commentary) + signi(steps), levels.size())
		settings.commentary = levels[index]
	var bots: SettingRow = _session_row(
		"Other seats", "Teaching: each plays in their own way. Casual: all alike."
	)
	bots.value_text = func() -> String: return PlaySettings.BOTS_TEXTS[settings.bots]
	bots.is_default = func() -> bool: return settings.bots == PlaySettings.Bots.TEACHING
	bots.step = func(_steps: int) -> void:
		var teaching: bool = settings.bots == PlaySettings.Bots.TEACHING
		settings.bots = PlaySettings.Bots.ALL_CASUAL if teaching else PlaySettings.Bots.TEACHING
	var praise: SettingRow = _session_row(
		"Praise from", "Points a play of yours must avoid to be praised. 0 is never."
	)
	praise.value_text = func() -> String:
		if settings.standout_in_force() == 0:
			return "Never"
		return HeartsRuleText.points_text(settings.standout_in_force())
	praise.is_default = func() -> bool:
		return settings.standout_in_force() == CueThresholds.DEFAULT_STANDOUT_POINTS
	# From never to the whole of a hand at the point values chosen above.
	praise.step = func(steps: int) -> void:
		settings.standout_points = clampi(
			settings.standout_in_force() + steps, 0, settings.max_standout_points()
		)
	var lessons: SettingRow = _session_row(
		"Lessons", "Each idea is explained once. Change this to hear them again."
	)
	lessons.value_text = func() -> String:
		var had: int = settings.introduced.size()
		return "All to come" if had == 0 else "%d explained" % had
	lessons.is_default = func() -> bool: return settings.introduced.is_empty()
	lessons.step = func(_steps: int) -> void: settings.introduced.clear()


func _session_row(title: String, description: String) -> SettingRow:
	var row: SettingRow = SettingRow.new()
	row.title = title
	row.description = description
	row.value_width = 176.0
	row.show_note = false
	row.changed.connect(refresh)
	_session_rows.append(row)
	return row


## The seed is typed. Empty means a new random deal each time.
func _build_seed(y: float) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "SeedRow"
	var box: StyleBoxFlat = ExampleStyle.panel_box(1)
	box.bg_color = Color(0.05, 0.07, 0.09, 0.6)
	box.content_margin_top = SettingRow.PAD_TOP
	box.content_margin_bottom = SettingRow.PAD_BOTTOM
	box.content_margin_left = SettingRow.PAD_LEFT
	box.content_margin_right = SettingRow.PAD_RIGHT
	box.border_color = Color(TableSkin.worn().panel_border, 0.35)
	panel.add_theme_stylebox_override("panel", box)
	panel.position = Vector2(RIGHT, y)
	panel.custom_minimum_size = Vector2(RIGHT_WIDTH, ROW_HEIGHT - ROW_GAP)
	panel.size = panel.custom_minimum_size
	var row: HBoxContainer = HBoxContainer.new()
	panel.add_child(row)
	var words: VBoxContainer = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	words.add_child(ExampleStyle.label("Seed of the deal", 17, true))
	var about: Label = ExampleStyle.label("Empty deals at random. Shown with the score.", 13)
	about.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	words.add_child(about)
	_seed = LineEdit.new()
	_seed.name = "Seed"
	_seed.placeholder_text = "random"
	_seed.max_length = 6
	_seed.text = settings.seed_text
	_seed.custom_minimum_size = Vector2(120.0, 0.0)
	_seed.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_seed.add_theme_font_override("font", TableSkin.worn().interface_bold_font)
	_seed.add_theme_font_size_override("font_size", 18)
	var field: StyleBoxFlat = ExampleStyle.panel_box(1)
	field.bg_color = Color(0.17, 0.22, 0.28)
	field.set_content_margin_all(4)
	field.content_margin_left = 8
	_seed.add_theme_stylebox_override("normal", field)
	var lit: StyleBoxFlat = field.duplicate()
	lit.border_color = TableSkin.worn().focus
	lit.set_border_width_all(3)
	_seed.add_theme_stylebox_override("focus", lit)
	_seed.accessibility_name = "Seed of the deal"
	_seed.text_changed.connect(_on_seed_changed)
	row.add_child(_seed)
	add_child(panel)


func _on_seed_changed(text: String) -> void:
	var digits: String = ""
	for character: String in text:
		if character.is_valid_int():
			digits += character
	if digits != text:
		var caret: int = _seed.caret_column
		_seed.text = digits
		_seed.caret_column = mini(caret, digits.length())
	settings.seed_text = digits
	refresh()


func _place(row: SettingRow, x: float, y: float, width: float) -> SettingRow:
	row.position = Vector2(x, y)
	row.custom_minimum_size = Vector2(width, ROW_HEIGHT - ROW_GAP)
	row.size = row.custom_minimum_size
	if not row.changed.is_connected(refresh):
		row.changed.connect(refresh)
	add_child(row)
	return row


func _heading(text: String, x: float, note: String) -> void:
	var title: Label = ExampleStyle.title(text, 28)
	title.position = Vector2(x, 6.0)
	add_child(title)
	var hint: Label = ExampleStyle.label(note, 15)
	hint.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	hint.position = Vector2(x + 100.0, 20.0)
	add_child(hint)
