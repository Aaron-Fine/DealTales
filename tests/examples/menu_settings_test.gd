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
	var started: Array[bool] = []
	_screen.start_requested.connect(func() -> void: started.append(true))
	settings.values[HeartsSettings.HEART_POINTS] = 0
	settings.values[HeartsSettings.QUEEN_POINTS] = 0
	settings.length_kind = MatchLength.Kind.TO_TARGET
	_screen.refresh()
	var report: SetupReport = settings.validate()
	assert_bool(report.is_ok()).is_false()
	assert_bool(_screen.can_start()).is_false()
	for issue: SetupIssue in report.issues:
		assert_str(_screen.issues_text()).contains(HeartsSettingsText.issue_text(issue))
	_screen.start_button().grab_focus()
	await _driver.press(KEY_ENTER)
	assert_array(started).is_empty()
	_screen.reset_rules()
	assert_bool(_screen.can_start()).is_true()
	assert_str(_screen.issues_text()).contains("These rules can be played.")
	_screen.start_button().grab_focus()
	await _driver.press(KEY_ENTER)
	assert_array(started).is_equal([true])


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
	_screen.session_row(0).nudge(1)
	assert_int(settings.visibility).is_equal(Hearts.Visibility.CONCEALED)
	_screen.session_row(1).nudge(1)
	_screen.session_row(2).nudge(3)
	_screen.session_row(3).nudge(1)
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


func test_the_menu_is_walked_by_keyboard() -> void:
	_open_menu()
	await _driver.frames(4)
	var order: Array[StringName] = [
		&"play", &"lesson", &"host", &"host_hand", &"rules", &"settings", &"quit"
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
	assert_str(_menu.summary_text()).contains("Cannot play these rules")
	_menu.open_play()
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
	for index: int in range(7):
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


func _open_screen(settings: PlaySettings) -> void:
	_screen = SettingsScreen.new()
	_screen.settings = settings
	add_child(_screen)


func _open_menu() -> void:
	var packed: PackedScene = load("res://examples/menu/menu.tscn")
	_menu = packed.instantiate()
	add_child(_menu)
