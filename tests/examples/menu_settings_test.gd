# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The main menu and the settings chooser of the example project.

var _driver: ExampleDriver
var _menu: MainMenu
var _screen: SettingsScreen


func before_test() -> void:
	_driver = ExampleDriver.new(get_tree())


func after_test() -> void:
	for node: Node in [_menu, _screen]:
		if is_instance_valid(node):
			node.free()
	_menu = null
	_screen = null
	await _driver.frames()


func test_the_chooser_has_one_row_per_catalog_setting() -> void:
	_open_screen(PlaySettings.plain())
	var catalog: Array[HeartsSetting] = HeartsSettings.catalog()
	assert_int(_screen.rule_ids().size()).is_equal(catalog.size())
	for setting: HeartsSetting in catalog:
		var row: SettingRow = _screen.rule_row(setting.id)
		assert_object(row).is_not_null()
		assert_str(row.title).is_equal(HeartsSettingsText.label(setting))
		assert_str(row.description).is_equal(HeartsSettingsText.description(setting))
		assert_str(row.shown_value()).is_equal(
			HeartsSettingsText.value_text(setting, setting.default_value)
		)
		assert_str(row.note_text()).is_equal(
			"only one" if setting.option_values().size() == 1 else "default"
		)
	assert_bool(_screen.can_start()).is_true()


func test_a_setting_added_to_the_catalog_gets_a_row_of_its_own() -> void:
	var catalog: Array[HeartsSetting] = HeartsSettings.catalog()
	var fake: HeartsSetting = HeartsSetting.new(&"house_rule", Hearts.RuleId.PENALTIES, 1)
	fake.choosing({"PLAIN": 1, "FANCY_DRESS": 2})
	catalog.append(fake)
	catalog.append(HeartsSetting.new(&"house_number", Hearts.RuleId.PENALTIES, 5).ranging(1, 9))
	var settings: PlaySettings = PlaySettings.plain(catalog)
	_open_screen(settings)
	assert_int(_screen.rule_ids().size()).is_equal(HeartsSettings.catalog().size() + 2)
	var row: SettingRow = _screen.rule_row(&"house_rule")
	assert_object(row).is_not_null()
	assert_str(row.title).is_equal("House Rule")
	assert_str(row.shown_value()).is_equal("Plain")
	row.grab_focus()
	await _driver.press(KEY_RIGHT)
	assert_int(settings.values[&"house_rule"]).is_equal(2)
	assert_str(row.shown_value()).is_equal("Fancy Dress")
	assert_str(row.note_text()).is_equal("changed")
	var number: SettingRow = _screen.rule_row(&"house_number")
	number.grab_focus()
	for _index: int in range(6):
		await _driver.press(KEY_RIGHT)
	assert_int(settings.values[&"house_number"]).is_equal(9)
	assert_str(number.shown_value()).is_equal("9")


func test_every_row_is_reached_and_changed_by_keyboard() -> void:
	var settings: PlaySettings = PlaySettings.plain()
	_open_screen(settings)
	await _driver.frames(4)
	var first: HeartsSetting = settings.catalog[0]
	assert_bool(_screen.rule_row(first.id).has_focus()).is_true()
	for index: int in range(1, settings.catalog.size()):
		await _driver.press(KEY_DOWN)
		assert_bool(_screen.rule_row(settings.catalog[index].id).has_focus()).is_true()
	for setting: HeartsSetting in settings.catalog:
		var row: SettingRow = _screen.rule_row(setting.id)
		row.grab_focus()
		# A number that starts at the top of its range steps down first.
		var up: bool = setting.is_choice() or setting.default_value < setting.maximum
		await _driver.press(KEY_RIGHT if up else KEY_LEFT)
		if setting.is_choice() and setting.option_values().size() == 1:
			assert_int(settings.value(setting)).is_equal(setting.default_value)
			continue
		assert_bool(settings.is_default(setting)).is_false()
		assert_bool(setting.accepts(settings.value(setting))).is_true()
		assert_str(row.shown_value()).is_equal(
			HeartsSettingsText.value_text(setting, settings.value(setting))
		)
		await _driver.press(KEY_LEFT if up else KEY_RIGHT)
		assert_bool(settings.is_default(setting)).is_true()


func test_a_number_stays_inside_its_range() -> void:
	var settings: PlaySettings = PlaySettings.plain()
	_open_screen(settings)
	for setting: HeartsSetting in settings.catalog:
		if setting.is_choice():
			continue
		var row: SettingRow = _screen.rule_row(setting.id)
		row.nudge(-100000)
		assert_int(settings.value(setting)).is_equal(setting.minimum)
		row.nudge(100000)
		assert_int(settings.value(setting)).is_equal(setting.maximum)
	_screen.reset_rules()
	for setting: HeartsSetting in settings.catalog:
		assert_bool(settings.is_default(setting)).is_true()
		assert_str(_screen.rule_row(setting.id).note_text()).is_not_equal("changed")


func test_an_invalid_combination_shows_the_typed_issue_and_blocks_the_start() -> void:
	var settings: PlaySettings = PlaySettings.plain()
	_open_screen(settings)
	var started: Array[Hearts.Visibility] = []
	_screen.start_requested.connect(func(shown: Hearts.Visibility) -> void: started.append(shown))
	settings.values[HeartsSettings.HEART_POINTS] = 0
	settings.values[HeartsSettings.QUEEN_POINTS] = 0
	settings.length_kind = MatchLength.Kind.TO_TARGET
	_screen.refresh()
	var report: SetupReport = settings.validate()
	assert_bool(report.is_ok()).is_false()
	assert_bool(_screen.can_start()).is_false()
	assert_bool(_screen.start_open_button().disabled).is_true()
	for issue: SetupIssue in report.issues:
		assert_str(_screen.issues_text()).contains(HeartsSettingsText.issue_text(issue))
	# The reason is readable: it stands clear of the buttons it blocks.
	await _driver.frames(2)
	var said: Label = _screen.find_child("Issues", true, false)
	var bottom: float = said.global_position.y + said.get_line_count() * said.get_line_height()
	assert_float(bottom).is_less_equal(_screen.start_button().global_position.y)
	for blocked: Button in [_screen.start_button(), _screen.start_open_button()]:
		blocked.grab_focus()
		await _driver.press(KEY_ENTER)
	assert_array(started).is_empty()
	_screen.reset_rules()
	assert_bool(_screen.can_start()).is_true()
	assert_str(_screen.issues_text()).contains("These rules can be played.")
	# Each button says what the hands show. The screen has no row for it.
	_screen.start_button().grab_focus()
	await _driver.press(KEY_ENTER)
	_screen.start_open_button().grab_focus()
	await _driver.press(KEY_ENTER)
	assert_array(started).is_equal([Hearts.Visibility.CONCEALED, Hearts.Visibility.OPEN])


func test_every_value_of_every_setting_reaches_the_table() -> void:
	var settings: PlaySettings = PlaySettings.plain()
	settings.seed_text = "4"
	var packed: PackedScene = load(HandSceneDriver.PLAY_PATH)
	var stage: HandStage = auto_free(packed.instantiate())
	stage.autostart = false
	stage.settings = settings
	add_child(stage)
	HandSceneDriver.still(stage)
	var checked: int = 0
	for setting: HeartsSetting in settings.catalog:
		var values: Array[int] = setting.option_values()
		if not setting.is_choice():
			values = [setting.minimum, setting.default_value + 1, setting.maximum]
		for value: int in values:
			settings.reset_rules()
			settings.values[setting.id] = value
			if not settings.validate().is_ok():
				continue
			assert_bool(stage.begin().is_ok()).is_true()
			assert_int(setting.value_in(stage.setup.ruleset)).is_equal(value)
			var snapshot: HeartsRulesSnapshot = HeartsSetup.snapshot_of(stage.setup.ruleset)
			assert_int(HeartsSettingsText.value_in_snapshot(setting, snapshot)).is_equal(value)
			var changed: bool = value != setting.default_value
			assert_bool(stage.hud.rules_text().contains("Changed rules.")).is_equal(changed)
			if changed:
				assert_str(stage.hud.rules_text()).contains(
					(
						"%s: %s"
						% [
							HeartsSettingsText.label(setting),
							HeartsSettingsText.value_text(setting, value)
						]
					)
				)
			checked += 1
	assert_int(checked).is_greater(20)


func test_the_sitting_options_shape_the_setup() -> void:
	var settings: PlaySettings = PlaySettings.plain()
	_open_screen(settings)
	# What the hands show is the menu's choice, carried by the settings.
	settings.visibility = Hearts.Visibility.CONCEALED
	_screen.session_row(0).nudge(1)
	_screen.session_row(1).nudge(3)
	_screen.session_row(2).nudge(1)
	assert_int(settings.length().kind).is_equal(MatchLength.Kind.FIXED_HANDS)
	assert_int(settings.length().hand_count).is_equal(7)
	assert_bool(settings.fast).is_true()
	_screen.seed_field().text = "12a3"
	_screen.seed_field().text_changed.emit("12a3")
	assert_str(settings.seed_text).is_equal("123")
	var setup: HandSetup = settings.make_setup()
	assert_int(setup.seed_value).is_equal(123)
	assert_int(setup.visibility).is_equal(Hearts.Visibility.CONCEALED)
	assert_int(settings.last_seed).is_equal(123)
	# An empty seed draws a new one each time and remembers it for display.
	settings.seed_text = ""
	var random: HandSetup = settings.make_setup()
	assert_int(random.seed_value).is_between(1, PlaySettings.MAX_SEED)
	assert_int(settings.last_seed).is_equal(random.seed_value)


func test_a_named_set_fills_in_the_rows_and_reset_takes_it_back() -> void:
	var settings: PlaySettings = PlaySettings.plain()
	_open_screen(settings)
	_screen.preset_button(HeartsPresets.LOOSE).pressed.emit()
	assert_str(_screen.rule_row(HeartsSettings.HEARTS_BREAKING).note_text()).is_equal("changed")
	assert_str(_screen.rule_row(HeartsSettings.FIRST_TRICK).note_text()).is_equal("changed")
	_screen.preset_button(HeartsPresets.SHORT).pressed.emit()
	assert_str(_screen.rule_row(HeartsSettings.HEARTS_BREAKING).note_text()).is_equal("default")
	assert_str(_screen.rule_row(HeartsSettings.TARGET_SCORE).shown_value()).is_equal("50")
	assert_int(settings.length_kind).is_equal(MatchLength.Kind.TO_TARGET)
	assert_bool(_screen.can_start()).is_true()
	_screen.reset_rules()
	assert_str(settings.rules_line()).is_equal("Standard rules.")


func test_the_menu_is_walked_by_keyboard() -> void:
	_open_menu()
	await _driver.frames(4)
	var order: Array[StringName] = [
		&"play", &"play_open", &"lesson", &"host", &"host_hand", &"rules", &"settings", &"quit"
	]
	assert_bool(_menu.button(order[0]).has_focus()).is_true()
	for index: int in range(1, order.size()):
		await _driver.press(KEY_DOWN)
		assert_bool(_menu.button(order[index]).has_focus()).is_true()
	await _driver.press(KEY_UP)
	await _driver.press(KEY_ENTER)
	assert_bool(_menu.current is SettingsScreen).is_true()
	var panel: Control = _menu.find_child("MenuPanel", false, false) as Control
	assert_bool(panel.is_visible_in_tree()).is_false()
	await _driver.press(KEY_ESCAPE)
	await _driver.frames(4)
	assert_object(_menu.current).is_null()
	assert_bool(_menu.button(&"play").has_focus()).is_true()
	assert_array(_menu.find_children("*", "SettingsScreen", true, false)).is_empty()


func test_the_menu_opens_each_scene_and_frees_it_on_the_way_back() -> void:
	_open_menu()
	await _driver.frames(4)
	_menu.settings.seed_text = "6"
	await _driver.press(KEY_ENTER)
	var stage: HandStage = _menu.current as HandStage
	assert_object(stage).is_not_null()
	assert_int(stage.setup.seed_value).is_equal(6)
	assert_int(stage.setup.visibility).is_equal(Hearts.Visibility.CONCEALED)
	assert_object(stage.settings).is_same(_menu.settings)
	await _driver.press(KEY_M)
	await _driver.press(KEY_ESCAPE)
	await _driver.frames(4)
	assert_object(_menu.current).is_null()
	assert_array(_menu.find_children("*", "HandStage", true, false)).is_empty()
	assert_array(_menu.find_children("*", "Card", true, false)).is_empty()
	# The mute carries over to the next scene opened from the menu.
	_menu.open_lesson()
	assert_bool(_menu.current is LessonStage).is_true()
	assert_bool((_menu.current as LessonStage).muted).is_true()
	await _driver.press(KEY_ESCAPE)
	await _driver.frames(4)
	_menu.open_host()
	assert_bool(_menu.current is HostStory).is_true()
	await _driver.press(KEY_ESCAPE)
	await _driver.frames(4)
	assert_object(_menu.current).is_null()
	assert_array(_menu.find_children("*", "LessonStage", true, false)).is_empty()


## The first entry is the ordinary game. The other seats hold card backs
## and the table is searched for a hidden card at every turn of a hand.
func test_the_first_entry_plays_a_normal_hand_with_the_other_hands_face_down() -> void:
	_open_menu()
	await _driver.frames(4)
	_quiet("11")
	assert_str(_menu.button(&"play").text).is_equal("Play a normal hand")
	assert_str(_menu.hint_text(&"play")).contains("face down")
	assert_bool(_menu.button(&"play").has_focus()).is_true()
	await _driver.press(KEY_ENTER)
	var stage: HandStage = _menu.current as HandStage
	assert_object(stage).is_not_null()
	var table: HandSceneDriver = HandSceneDriver.new(get_tree())
	table.adopt(stage)
	assert_bool(await table.to_input()).is_true()
	assert_int(stage.setup.visibility).is_equal(Hearts.Visibility.CONCEALED)
	assert_int(_menu.settings.visibility).is_equal(Hearts.Visibility.CONCEALED)
	assert_str(stage.hud.facts_text()).contains("Hands face down")
	assert_str(HandSceneDriver.all_text(stage).to_lower()).not_contains("concealed")
	assert_str(HandSceneDriver.all_text(stage)).not_contains("Seed")
	for seat: Hearts.Seat in [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]:
		var nodes: Array[Card] = stage.board.hand_nodes(seat)
		assert_int(nodes.size()).is_equal(13)
		for node: Card in nodes:
			assert_bool(node is CardTable.CardBack).is_true()
			assert_object(node.card_data).is_null()
		assert_array(stage.board.hand_card_ids(seat)).is_empty()
	assert_int(stage.board.hand_card_ids(Hearts.Seat.LEARNER).size()).is_equal(13)
	var points: int = 0
	while await table.to_input() and table.results.is_empty():
		points += 1
		assert_array(table.leaks()).is_empty()
		await table.act()
	assert_array(table.leaks()).is_empty()
	assert_int(points).is_equal(15)
	# Play again keeps what the entry chose.
	assert_int(table.results.size()).is_equal(1)
	await table.answer_score()
	assert_bool(await table.to_input()).is_true()
	assert_int(stage.setup.visibility).is_equal(Hearts.Visibility.CONCEALED)
	assert_array(stage.board.hand_card_ids(Hearts.Seat.EMILY)).is_empty()
	assert_array(table.leaks()).is_empty()


func test_the_second_entry_plays_with_every_hand_face_up() -> void:
	_open_menu()
	await _driver.frames(4)
	_quiet("11")
	assert_str(_menu.button(&"play_open").text).is_equal("Play with hands face up")
	assert_str(_menu.hint_text(&"play_open")).contains("Every hand is shown")
	await _driver.press(KEY_DOWN)
	assert_bool(_menu.button(&"play_open").has_focus()).is_true()
	await _driver.press(KEY_ENTER)
	var stage: HandStage = _menu.current as HandStage
	assert_object(stage).is_not_null()
	var table: HandSceneDriver = HandSceneDriver.new(get_tree())
	table.adopt(stage)
	assert_bool(await table.to_input()).is_true()
	assert_int(stage.setup.visibility).is_equal(Hearts.Visibility.OPEN)
	assert_str(stage.hud.facts_text()).contains("Seed 11  ·  hands face up")
	for seat: Hearts.Seat in [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]:
		assert_int(stage.board.hand_card_ids(seat).size()).is_equal(13)
		for node: Card in stage.board.hand_nodes(seat):
			assert_bool(node is CardTable.CardBack).is_false()
	# Play again keeps what the entry chose here too.
	assert_object(await table.play_out()).is_not_null()
	await table.answer_score()
	assert_bool(await table.to_input()).is_true()
	assert_int(stage.setup.visibility).is_equal(Hearts.Visibility.OPEN)
	assert_int(stage.board.hand_card_ids(Hearts.Seat.EMILY).size()).is_equal(13)


## From one entry to the other and back, by Esc and after a finished
## match: each visit is a new table that shows what its entry says, and
## nothing of the last one is left.
func test_the_other_entry_starts_cleanly_after_a_hand_in_either_mode() -> void:
	_open_menu()
	await _driver.frames(4)
	_quiet("11")
	var wanted: Array[Hearts.Visibility] = [
		Hearts.Visibility.OPEN,
		Hearts.Visibility.CONCEALED,
		Hearts.Visibility.OPEN,
		Hearts.Visibility.CONCEALED,
	]
	var plays: Array[String] = []
	var last: HandStage = null
	for round_index: int in range(wanted.size()):
		var normal: bool = wanted[round_index] == Hearts.Visibility.CONCEALED
		_menu.button(&"play" if normal else &"play_open").pressed.emit()
		var stage: HandStage = _menu.current as HandStage
		assert_object(stage).is_not_null()
		assert_object(stage).is_not_same(last)
		last = stage
		var table: HandSceneDriver = HandSceneDriver.new(get_tree())
		table.adopt(stage)
		assert_bool(await table.to_input()).is_true()
		assert_int(stage.setup.visibility).is_equal(wanted[round_index])
		assert_int(stage.setup.seed_value).is_equal(11)
		assert_int(stage.board.hand_card_ids(Hearts.Seat.LEARNER).size()).is_equal(13)
		assert_int(stage.board.hand_card_ids(Hearts.Seat.JAMES).size()).is_equal(
			0 if normal else 13
		)
		assert_str(stage.hud.facts_text()).contains("ands face %s" % ("down" if normal else "up"))
		if normal:
			assert_array(table.leaks()).is_empty()
		# The first two visits are left mid-hand by Esc, the last two after
		# the match has ended and its score is on screen.
		if round_index >= 2:
			var result: MatchResult = await table.play_out()
			assert_object(result).is_not_null()
			plays.append(str(result.totals))
			if normal:
				assert_array(table.leaks()).is_empty()
		await _driver.press(KEY_ESCAPE)
		await _driver.frames(4)
		assert_object(_menu.current).is_null()
		assert_array(_menu.find_children("*", "HandStage", true, false)).is_empty()
		assert_array(_menu.find_children("*", "Card", true, false)).is_empty()
		assert_bool(_menu.button(&"play").has_focus()).is_true()
	# The same seed and the same choices: what is shown changes no play.
	assert_int(plays.size()).is_equal(2)
	assert_str(plays[0]).is_equal(plays[1])


## Eight entries and two hints on a 720-line screen: every one whole, none
## over another, and no hint running into the cards beside the column.
func test_the_menu_entries_and_their_hints_fit_the_screen() -> void:
	_open_menu()
	await _driver.frames(4)
	var screen: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)
	var boxes: Array[Rect2] = []
	for key: StringName in [
		&"play", &"play_open", &"lesson", &"host", &"host_hand", &"rules", &"settings", &"quit"
	]:
		boxes.append(_menu.button(key).get_global_rect())
	for key: StringName in [&"play", &"play_open"]:
		var hint: Label = _menu.hint_label(key)
		assert_bool(hint.is_visible_in_tree()).is_true()
		assert_bool(hint.get_global_rect().end.x < 590.0).is_true()
		boxes.append(hint.get_global_rect())
	var summary: Control = _menu.find_child("Summary", true, false) as Control
	boxes.append(Rect2(summary.global_position, Vector2(600.0, 50.0)))
	for index: int in range(boxes.size()):
		assert_bool(screen.encloses(boxes[index])).is_true()
		for other: int in range(index):
			(
				assert_bool(boxes[index].intersects(boxes[other]))
				. override_failure_message("boxes %d and %d overlap" % [index, other])
				. is_false()
			)


func test_the_chooser_starts_a_table_with_the_chosen_rules() -> void:
	_open_menu()
	await _driver.frames(4)
	_menu.open_settings()
	var screen: SettingsScreen = _menu.current as SettingsScreen
	_menu.settings.values[HeartsSettings.MOON] = HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	_menu.settings.seed_text = "9"
	screen.refresh()
	screen.start_button().grab_focus()
	await _driver.press(KEY_ENTER)
	await _driver.frames(4)
	var stage: HandStage = _menu.current as HandStage
	assert_object(stage).is_not_null()
	assert_int(stage.setup.visibility).is_equal(Hearts.Visibility.CONCEALED)
	var rules: HeartsRulesSnapshot = HeartsSetup.snapshot_of(stage.setup.ruleset)
	assert_int(rules.policies.moon).is_equal(HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER)
	assert_str(stage.hud.rules_text()).contains("Changed rules. Shooting the moon")
	assert_array(_menu.find_children("*", "SettingsScreen", true, false)).is_empty()


func test_the_menu_will_not_play_rules_that_cannot_be_played() -> void:
	_open_menu()
	await _driver.frames(4)
	_menu.settings.values[HeartsSettings.HEART_POINTS] = 0
	_menu.settings.values[HeartsSettings.QUEEN_POINTS] = 0
	_menu.settings.length_kind = MatchLength.Kind.TO_TARGET
	_menu.open_settings()
	await _driver.press(KEY_ESCAPE)
	await _driver.frames(4)
	assert_bool(_menu.button(&"play").disabled).is_true()
	assert_bool(_menu.button(&"play_open").disabled).is_true()
	assert_str(_menu.summary_text()).contains("Cannot play these rules")
	_menu.open_normal_hand()
	assert_object(_menu.current).is_null()
	_menu.open_face_up_hand()
	assert_object(_menu.current).is_null()


func test_no_row_of_the_chooser_touches_its_border_or_its_neighbour() -> void:
	var settings: PlaySettings = PlaySettings.plain()
	_open_screen(settings)
	await _driver.frames(4)
	# Every value of every setting in turn, so the longest label is tried.
	for setting: HeartsSetting in settings.catalog:
		var values: Array[int] = [setting.minimum, setting.maximum]
		if setting.is_choice():
			values = setting.option_values()
		for value: int in values:
			settings.values[setting.id] = value
			_screen.refresh()
			await _driver.frames()
			_check_row(_screen.rule_row(setting.id), SettingsScreen.LEFT_WIDTH)
	for index: int in range(6):
		for _step: int in range(3):
			_screen.session_row(index).nudge(1)
			await _driver.frames()
			_check_row(_screen.session_row(index), SettingsScreen.RIGHT_WIDTH)
	_check_row(_screen.find_child("SeedRow", true, false) as Control, SettingsScreen.RIGHT_WIDTH)
	# No row reaches into the next and everything is on the 720-line screen.
	var boxes: Array[Rect2] = []
	for found: Node in _screen.find_children("*", "PanelContainer", true, false):
		boxes.append((found as Control).get_global_rect())
	assert_int(boxes.size()).is_equal(settings.catalog.size() + 8)
	assert_array(_screen.find_children("*", "Button", false, false)).contains(
		[_screen.start_button(), _screen.start_open_button()]
	)
	for found: Node in _screen.find_children("*", "Button", false, false):
		boxes.append((found as Control).get_global_rect())
	for index: int in range(boxes.size()):
		assert_bool(Rect2(0.0, 0.0, 1280.0, 720.0).encloses(boxes[index])).is_true()
		for other: int in range(index):
			assert_bool(boxes[index].intersects(boxes[other])).is_false()


## A row keeps the size it was given, and every word and button in it
## lies inside its border with room to spare, whole and on one line.
func _check_row(row: Control, width: float) -> void:
	assert_float(row.size.x).is_equal(width)
	assert_float(row.size.y).is_equal(SettingsScreen.ROW_HEIGHT - SettingsScreen.ROW_GAP)
	var inside: Rect2 = row.get_global_rect().grow(-3.0)
	var parts: Array[Node] = row.find_children("*", "Label", true, false)
	parts.append_array(row.find_children("*", "Button", true, false))
	parts.append_array(row.find_children("*", "LineEdit", true, false))
	for part: Node in parts:
		var control: Control = part as Control
		if not control.is_visible_in_tree():
			continue
		assert_bool(inside.encloses(control.get_global_rect())).is_true()
		var label: Label = control as Label
		if label == null or label.text.is_empty():
			continue
		var font: Font = label.get_theme_font(&"font")
		var font_size: int = label.get_theme_font_size(&"font_size")
		var wide: float = (
			font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		)
		assert_bool(wide <= label.size.x).is_true()
		assert_bool(font.get_height(font_size) <= label.size.y).is_true()


func test_the_chooser_has_no_row_for_what_the_hands_show() -> void:
	_open_screen(PlaySettings.plain())
	await _driver.frames(2)
	var words: String = HandSceneDriver.all_text(_screen).to_lower()
	assert_str(words).not_contains("hands shown")
	assert_str(words).not_contains("concealed")
	assert_str(_screen.start_button().text).is_equal("Play a normal hand")
	assert_str(_screen.start_open_button().text).is_equal("Play with hands face up")


## The quiet table on a known deal, so a hand needs no line answered.
func _quiet(seed_text: String) -> void:
	_menu.settings.seed_text = seed_text
	_menu.settings.commentary = Commentary.Level.OFF
	_menu.settings.bots = PlaySettings.Bots.ALL_CASUAL


func _open_screen(settings: PlaySettings) -> void:
	_screen = SettingsScreen.new()
	_screen.settings = settings
	add_child(_screen)


func _open_menu() -> void:
	var packed: PackedScene = load("res://examples/menu/menu.tscn")
	_menu = packed.instantiate()
	add_child(_menu)
