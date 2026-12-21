# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## What v0.3 adds to the menu and the chooser: the rules page for the
## chosen settings, the second host story, and the choices of commentary,
## bots and praise.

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


func test_a_new_project_talks_and_the_plain_table_does_not() -> void:
	var fresh: HandSetup = PlaySettings.new().make_setup()
	assert_int(fresh.commentary).is_equal(Commentary.Level.FULL)
	assert_str(fresh.profiles.fingerprint()).is_equal(ProfileAssignment.teaching().fingerprint())
	assert_int(fresh.cue_thresholds.standout_points).is_equal(CueThresholds.DEFAULT_STANDOUT_POINTS)
	var plain: HandSetup = PlaySettings.plain().make_setup()
	assert_int(plain.commentary).is_equal(Commentary.Level.OFF)
	assert_str(plain.profiles.fingerprint()).is_equal(ProfileAssignment.all_casual().fingerprint())


func test_commentary_bots_and_praise_are_chosen_in_the_chooser() -> void:
	var settings: PlaySettings = PlaySettings.new()
	_screen = SettingsScreen.new()
	_screen.settings = settings
	add_child(_screen)
	await _driver.frames()
	# Rows 4, 5 and 6 of the sitting: full steps round to off, then on.
	_screen.session_row(4).nudge(1)
	assert_int(settings.commentary).is_equal(Commentary.Level.OFF)
	_screen.session_row(4).nudge(1)
	assert_int(settings.commentary).is_equal(Commentary.Level.RULES)
	_screen.session_row(5).nudge(1)
	assert_int(settings.bots).is_equal(PlaySettings.Bots.ALL_CASUAL)
	_screen.session_row(6).nudge(2)
	assert_int(settings.standout_points).is_equal(5)
	var setup: HandSetup = settings.make_setup()
	assert_int(setup.commentary).is_equal(Commentary.Level.RULES)
	assert_str(setup.profiles.fingerprint()).is_equal(ProfileAssignment.all_casual().fingerprint())
	assert_int(setup.cue_thresholds.standout_points).is_equal(5)
	assert_bool(setup.validate().is_ok()).is_true()
	assert_str(settings.session_line()).contains("commentary rules only")
	assert_str(settings.session_line()).contains("all casual")
	# The threshold stops at never and at a whole hand.
	_screen.session_row(6).nudge(-10)
	assert_int(settings.standout_points).is_equal(0)
	assert_bool(settings.make_setup().validate().is_ok()).is_true()
	_screen.session_row(6).nudge(100)
	assert_int(settings.standout_points).is_equal(PlaySettings.MAX_STANDOUT_POINTS)
	assert_bool(settings.make_setup().validate().is_ok()).is_true()
	assert_bool(_screen.can_start()).is_true()


func test_the_rules_page_from_the_menu_shows_the_chosen_rules() -> void:
	_open_menu()
	await _driver.frames(4)
	_menu.settings.values[HeartsSettings.QUEEN_POINTS] = 7
	_menu.settings.values[HeartsSettings.MOON] = HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	_menu.button(&"rules").pressed.emit()
	await _driver.frames(4)
	var page: RulesScreen = _menu.current as RulesScreen
	assert_object(page).is_not_null()
	var wanted: Array[RuleReferenceEntry] = HeartsRulesReference.entries(
		_menu.settings.validate().rules
	)
	assert_int(page.entries.size()).is_equal(wanted.size())
	var words: String = ""
	for index: int in range(wanted.size()):
		page.select(index)
		await _driver.frames()
		assert_str(page.page_text()).contains(wanted[index].title)
		assert_str(page.page_text()).contains(wanted[index].text)
		assert_array(page.page_cards()).is_equal(RulesScreen.cards_of(wanted[index].example))
		words += page.page_text()
		for face: LessonCardFace in page.page_faces():
			assert_bool(Rect2(0.0, 0.0, 1280.0, 720.0).encloses(face.get_global_rect())).is_true()
	assert_str(words).contains("7 points")
	await _driver.press(KEY_ESCAPE)
	await _driver.frames(4)
	assert_object(_menu.current).is_null()
	assert_array(_menu.find_children("*", "RulesScreen", true, false)).is_empty()
	assert_bool(_menu.button(&"play").has_focus()).is_true()
	# The default again: the page follows the settings, not the first visit.
	_menu.settings.reset_rules()
	_menu.open_rules()
	await _driver.frames(4)
	page = _menu.current as RulesScreen
	var again: String = ""
	for index: int in range(page.entries.size()):
		again += page.entries[index].text
	assert_str(again).contains("13 points")
	assert_str(again).not_contains("7 points")
	page.back_button().pressed.emit()
	await _driver.frames(4)
	assert_object(_menu.current).is_null()


func test_rules_that_cannot_be_played_have_no_page_to_show() -> void:
	_open_menu()
	await _driver.frames(4)
	_menu.settings.values[HeartsSettings.HEART_POINTS] = 0
	_menu.settings.values[HeartsSettings.QUEEN_POINTS] = 0
	_menu.settings.length_kind = MatchLength.Kind.TO_TARGET
	assert_bool(_menu.settings.issue_texts().is_empty()).is_false()
	_menu.open_rules()
	await _driver.frames(4)
	var page: RulesScreen = _menu.current as RulesScreen
	assert_array(page.entries).is_empty()
	assert_str(page.page_text()).contains("cannot be played")
	assert_bool(page.back_button().has_focus()).is_true()
	await _driver.press(KEY_ENTER)
	await _driver.frames(4)
	assert_object(_menu.current).is_null()


func test_the_level_chosen_at_the_table_is_kept_for_the_next_match() -> void:
	_open_menu()
	await _driver.frames(4)
	_menu.settings.seed_text = "6"
	assert_str(_menu.summary_text()).contains("commentary full")
	_menu.open_play()
	var stage: HandStage = _menu.current as HandStage
	await _driver.frames(4)
	await _driver.press(KEY_C)
	assert_int(stage.commentary()).is_equal(Commentary.Level.OFF)
	assert_int(_menu.settings.commentary).is_equal(Commentary.Level.OFF)
	await _driver.press(KEY_ESCAPE)
	await _driver.frames(4)
	assert_str(_menu.summary_text()).contains("commentary off")


func test_the_second_host_story_opens_from_the_menu_and_leaves_nothing() -> void:
	_open_menu()
	await _driver.frames(4)
	_menu.button(&"host_hand").pressed.emit()
	await _driver.frames(4)
	var story: HostHandStory = _menu.current as HostHandStory
	assert_object(story).is_not_null()
	story.balloon.min_read_seconds = 0.0
	await _driver.press(KEY_ENTER)
	await _driver.frames(4)
	await _driver.press(KEY_ENTER)
	assert_bool(await _driver.until(func() -> bool: return story.stage != null)).is_true()
	# Esc at the table ends the story. Esc again is the menu's.
	await _driver.press(KEY_ESCAPE)
	assert_object(story.stage).is_null()
	assert_int(story.beat).is_equal(HostHandStory.Beat.ENDED)
	await _driver.press(KEY_ESCAPE)
	await _driver.frames(4)
	assert_object(_menu.current).is_null()
	assert_array(_menu.find_children("*", "HandStage", true, false)).is_empty()
	assert_array(_menu.find_children("*", "Card", true, false)).is_empty()


func _open_menu() -> void:
	var packed: PackedScene = load("res://examples/menu/menu.tscn")
	_menu = packed.instantiate()
	add_child(_menu)
