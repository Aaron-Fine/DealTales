# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The settings all games share: the three levels, the single aids and how
## each table follows them while it is played.

const CLEAN: TableAids.Level = TableAids.Level.CLEAN

var _table: Node
var _driver: ExampleDriver


func before_test() -> void:
	_driver = ExampleDriver.new(get_tree())


func after_test() -> void:
	if is_instance_valid(_table):
		_table.free()
	_table = null
	await _driver.frames()


func _open(game: Duel.GameId, aids: TableAids) -> DuelStage:
	if is_instance_valid(_table):
		_table.free()
	var setup: DuelSetup = DuelSetup.of(game, 23)
	setup.commentary = Commentary.Level.OFF
	var stage: DuelStage = DuelTables.make(setup)
	stage.muted = true
	stage.reduced_motion = true
	stage.aids = aids
	_table = stage
	add_child(stage)
	DuelTablePlayer.new(stage).to_turn()
	return stage


func test_three_levels_set_the_aids_and_a_change_makes_a_mix() -> void:
	for level: TableAids.Level in TableAids.levels():
		assert_int(TableAids.of(level).level()).is_equal(level)
	var aids: TableAids = TableAids.of(CLEAN)
	assert_bool(aids.shows(TableAids.CARD_MAP)).is_false()
	assert_bool(aids.shows(TableAids.MELDS)).is_true()
	aids.switch(TableAids.CARD_MAP, true)
	assert_int(aids.level()).is_equal(TableAids.Level.OWN)
	aids.switch(TableAids.CARD_MAP, false)
	assert_int(aids.level()).is_equal(CLEAN)


func test_a_save_keeps_the_mix_and_drops_what_it_does_not_know() -> void:
	var aids: TableAids = TableAids.new()
	aids.switch(TableAids.TALLY, false)
	var read: TableAids = TableAids.new()
	read.read(aids.to_data())
	assert_array(read.to_data()).is_equal(["tally"])
	read.read(["tally", "no such aid", 7, "tally"])
	assert_array(read.to_data()).is_equal(["tally"])
	read.read("nonsense")
	assert_int(read.level()).is_equal(TableAids.Level.GUIDED)


func test_the_page_steps_through_the_levels_and_switches_one_aid() -> void:
	var page: TableSettings = TableSettings.new()
	_table = page
	add_child(page)
	page.row(&"level").nudge(1)
	assert_str(page.row(&"level").shown_value()).is_equal("Standard")
	page.row(&"level").nudge(1)
	assert_str(page.row(TableAids.DEADWOOD).shown_value()).is_equal("Off")
	page.row(TableAids.DEADWOOD).nudge(1)
	assert_str(page.row(&"level").shown_value()).is_equal("Your own mix")
	assert_str(page.about_text()).is_equal(TableAids.LEVEL_TEXTS[TableAids.Level.OWN])
	page.row(&"level").nudge(1)
	assert_int(page.aids.level()).is_equal(TableAids.Level.GUIDED)
	for key: StringName in [&"sound", &"motion", &"speed"]:
		page.row(key).nudge(1)
	assert_bool(page.muted and page.reduced_motion and page.fast).is_true()


func test_both_toolbars_explain_the_difference_between_hints_and_advice() -> void:
	var stage: DuelStage = _open(Duel.GameId.GIN, TableAids.new())
	var tools: TableTools = TableTools.new()
	for key: StringName in [&"hint", &"advice", &"notes", &"pause", &"settings", &"rules", &"talk"]:
		var words: String = stage.tool_button(key).tooltip_text
		assert_str(words).is_not_empty()
		assert_str(tools.button(key).tooltip_text).is_equal(words)
		assert_str(tools.button(key).accessibility_description).is_equal(words)
		assert_str(stage.tool_button(key).accessibility_description).is_equal(words)
	assert_str(tools.button(&"hint").tooltip_text).contains("clue")
	assert_str(tools.button(&"advice").tooltip_text).contains("suggested move")
	tools.free()


func test_a_clean_gin_table_shows_no_count_and_no_map() -> void:
	var aids: TableAids = TableAids.of(CLEAN)
	var stage: GinStage = _open(Duel.GameId.GIN, aids) as GinStage
	assert_bool(stage.sheet.visible).is_false()
	assert_bool(stage.tool_button(&"advice").visible).is_false()
	assert_bool(stage.tool_button(&"menu").visible).is_true()
	assert_str(" ".join(stage.marks.texts())).not_contains("deadwood")
	stage.advise()
	assert_bool(stage.balloon.is_waiting()).is_false()
	# To the discard, where the words about a card may name its cost.
	if stage.session.view().phase != GinGame.DISCARD:
		stage.press_action(&"pass")
		DuelTablePlayer.new(stage).to_turn()
		if stage.session.view().phase == GinGame.DRAW:
			stage.press_action(&"stock")
			DuelTablePlayer.new(stage).to_turn()
	stage._on_card(stage.session.view().hand[0])
	assert_str(stage.prompt_text()).starts_with("Discard ")
	aids.use(TableAids.Level.GUIDED)
	assert_str(stage.prompt_text()).contains("your deadwood is")
	assert_bool(stage.sheet.visible).is_true()
	assert_bool(stage.tool_button(&"advice").visible).is_true()


func test_cassino_grays_nothing_when_asked_not_to_and_hides_the_count() -> void:
	var aids: TableAids = TableAids.new()
	var stage: CassinoStage = _open(Duel.GameId.CASSINO, aids) as CassinoStage
	stage._on_card(stage.session.view().hand[0])
	var grayed: Callable = func(spot: DuelSpot) -> bool: return spot.dimmed
	assert_bool(stage._spots().any(grayed)).is_true()
	aids.switch(TableAids.DIMMING, false)
	assert_bool(stage._spots().any(grayed)).is_false()
	aids.switch(TableAids.TALLY, false)
	assert_bool(stage.sheet._tally_part.visible).is_false()
	assert_bool(stage.sheet._map_part.visible).is_true()


func test_the_table_opens_the_page_and_waits_under_it() -> void:
	var stage: DuelStage = _open(Duel.GameId.CRIBBAGE, TableAids.of(CLEAN))
	await _driver.press(KEY_O)
	assert_bool(stage.is_paused()).is_true()
	await _driver.press(KEY_F)
	assert_bool(stage.fast).is_true()
	await _driver.press(KEY_ESCAPE)
	# One Esc closes the page and leaves the table where it is.
	assert_object(stage.covers.settings_page).is_null()
	assert_bool(stage.is_paused()).is_false()
	assert_bool(stage.is_choosing()).is_true()
	assert_bool(stage.tool_button(&"rules").visible).is_false()
	stage.tool_button(&"menu").pressed.emit()
	assert_bool(stage.tool_button(&"rules").visible).is_true()
	assert_bool(stage.tool_button(&"advice").visible).is_false()


func test_a_hearts_table_follows_the_page_in_the_middle_of_a_hand() -> void:
	var driver: HandSceneDriver = HandSceneDriver.new(get_tree())
	var stage: HandStage = driver.make()
	_table = stage
	add_child(stage)
	stage.begin(
		TeachingTestSupport.setup(
			11, Hearts.Visibility.CONCEALED, Commentary.Level.OFF, MatchLength.one_hand()
		)
	)
	assert_bool(await driver.to_phase(HandObservation.Phase.PASS_INPUT)).is_true()
	var goal: Label = stage.hud.find_child("GoalReminder", true, false) as Label
	assert_bool(goal.visible).is_true()
	await _driver.press(KEY_O)
	assert_bool(stage.is_overlay_open()).is_true()
	stage.settings_page.row(&"level").nudge(-1)
	await _driver.press(KEY_ESCAPE)
	assert_bool(stage.is_overlay_open()).is_false()
	assert_bool(goal.visible).is_false()
	assert_bool(stage.hud.tools.button(&"advice").visible).is_false()
	assert_bool(stage.hud.tools.button(&"rules").visible).is_false()
	await _driver.press(KEY_QUESTION)
	assert_bool(stage.hud.tools.button(&"rules").visible).is_true()
	await _driver.press(KEY_QUESTION)
	assert_bool(stage.hud.tools.button(&"rules").visible).is_false()


func test_one_choice_reaches_every_game_and_the_file() -> void:
	var door: FrontDoor = FrontDoor.new()
	door.store = FrontStore.new("")
	_table = door
	add_child(door)
	door.open_settings()
	var page: TableSettings = door.current as TableSettings
	page.row(&"level").nudge(-1)
	page.row(&"speed").nudge(1)
	await _driver.press(KEY_ESCAPE)
	assert_object(door.current).is_null()
	var written: Dictionary = door.store.to_data()
	assert_array(written["aids_off"]).has_size(TableAids.LEFT_OUT[CLEAN].size())
	door.open_hearts()
	var menu: MainMenu = door.current as MainMenu
	assert_int(menu.aids.level()).is_equal(CLEAN)
	assert_bool(menu.settings.fast).is_true()
	door.open_lobby(Duel.GameId.GIN)
	(door.current as Lobby).button(&"settings").pressed.emit()
	(door.current as TableSettings).back_requested.emit()
	assert_int((door.current as Lobby).game).is_equal(Duel.GameId.GIN)
	(door.current as Lobby).button(&"play").pressed.emit()
	assert_int((door.current as DuelStage).aids.level()).is_equal(CLEAN)
