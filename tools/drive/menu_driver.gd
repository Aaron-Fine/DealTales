# SPDX-License-Identifier: MPL-2.0
extends "hand_driver.gd"
## Scripted rendered run of the main menu: a normal hand and a hand with
## every hand face up, each started from its own entry, the settings
## chooser, a table started from it, the lesson, the two host stories and the rules page.
## Started by tools/drive/driver.gd for `--scene=menu`. Its one route is
## `tour`.

const MENU_PATH: String = "res://examples/menu/menu.tscn"
const TOUR_CHECKS: int = 250
## The deal both entries of the menu are started on.
const ENTRY_SEED: int = 11
## The fewest frames of the face-down table the run must have searched. The
## table is up for about a second, and a slow renderer draws few frames in
## it, so this asks only that the search ran.
const MENU_FRAMES: int = 10


func _run() -> void:
	var route: String = _arguments.get("route", "tour")
	var method: String = _arguments.get("input", "pointer")
	_pointer = method == "pointer"
	_check(method in ["pointer", "keyboard"], "--input is pointer or keyboard, not %s" % method)
	_check(route == "tour", "unknown route %s" % route)
	_announce("menu", route, method)
	await _drive_menu()
	await _finish(TOUR_CHECKS)


func _drive_menu() -> void:
	var menu: MainMenu = _open(MENU_PATH) as MainMenu
	await _pause(0.4)
	_check(menu.button(&"play").has_focus(), "the menu opens with focus on Play a normal hand")
	for key: StringName in [
		&"play", &"play_open", &"lesson", &"host", &"host_hand", &"rules", &"settings", &"quit"
	]:
		_check(menu.button(key) != null and menu.button(key).visible, "the menu offers %s" % key)
		_check(_screen().encloses(menu.button(key).get_global_rect()), "%s is on screen" % key)
	_check(menu.button(&"play").text == "Play a normal hand", "the first entry is the normal hand")
	_check(menu.button(&"play_open").text == "Play with hands face up", "the second is face up")
	_check(
		menu.hint_text(&"play").contains("face down"), "the normal hand says hands are face down"
	)
	_check(menu.hint_text(&"play_open").contains("Every hand is shown"), "the other says all show")
	_check(menu.summary_text().contains("Standard rules."), "the menu states the rules in play")
	await _rest()
	await _shot("00-menu")
	# The menu's own settings talk. This run plays the quiet table of v0.2,
	# so it turns the talk off the way a person would, in the chooser.
	_check(menu.summary_text().contains("commentary full"), "a new project talks")
	_check(menu.summary_text().contains("teaching table"), "and seats the teaching bots")
	await _play_both_entries(menu)
	if menu.current != null:
		return
	# Keyboard: down to Settings and open it.
	for _index: int in range(6):
		await _key(KEY_DOWN)
	_check(menu.button(&"settings").has_focus(), "Down reaches Settings")
	await _key(KEY_ENTER)
	var screen: SettingsScreen = menu.current as SettingsScreen
	_check(screen != null, "Enter opens the settings")
	if screen == null:
		return
	await _pause(0.3)
	var catalog: Array[HeartsSetting] = HeartsSettings.catalog()
	_check(screen.rule_ids().size() == catalog.size(), "one row per catalog setting")
	for setting: HeartsSetting in catalog:
		var row: SettingRow = screen.rule_row(setting.id)
		_check(
			row != null and row.title == HeartsSettingsText.label(setting), "row %s" % setting.id
		)
		var shown: String = HeartsSettingsText.value_text(setting, setting.default_value)
		_check(row != null and row.shown_value() == shown, "%s starts at its default" % setting.id)
	_check(screen.can_start(), "the default rules can be played")
	await _rest()
	await _shot("01-settings")
	await _change_rules(menu, screen)


func _change_rules(menu: MainMenu, screen: SettingsScreen) -> void:
	# Keyboard on the first row that offers a choice: Right changes it.
	var first: HeartsSetting = _first_choice()
	var row: SettingRow = screen.rule_row(first.id)
	row.grab_focus()
	await _key(KEY_RIGHT)
	var second: int = first.option_values()[1]
	_check(menu.settings.value(first) == second, "Right steps %s by keyboard" % first.id)
	_check(row.shown_value() == HeartsSettingsText.value_text(first, second), "the row shows it")
	_check(row.note_text() == "changed", "a changed row says so")
	await _key(KEY_LEFT)
	_check(menu.settings.is_default(first), "Left steps it back")
	# A combination the setup refuses: a match to a target with no points.
	for setting_id: StringName in [HeartsSettings.HEART_POINTS, HeartsSettings.QUEEN_POINTS]:
		screen.rule_row(setting_id).grab_focus()
		for _index: int in range(2):
			await _key(KEY_PAGEDOWN)
		_check(menu.settings.values[setting_id] == 0, "Page Down takes %s to zero" % setting_id)
	_check(screen.can_start(), "worthless cards alone can still be played for one hand")
	var length: SettingRow = screen.session_row(0)
	var forward: Button = length.find_children("*", "Button", true, false)[1] as Button
	for _index: int in range(2):
		await _click(forward.global_position + forward.size * 0.5)
	_check(menu.settings.length_kind == MatchLength.Kind.TO_TARGET, "the arrow steps by pointer")
	var problems: PackedStringArray = menu.settings.issue_texts()
	_check(problems.size() == 1, "the setup refuses an endless match: %s" % str(problems))
	_check(not screen.can_start(), "an invalid combination blocks the start")
	_check(
		problems.size() == 1 and screen.issues_text().contains(problems[0]),
		"the typed issue is worded on screen: %s" % screen.issues_text()
	)
	await _shot("02-settings-invalid")
	await _click(screen.start_button().global_position + screen.start_button().size * 0.5)
	_check(menu.current == screen, "a blocked start opens nothing")
	screen.rule_row(HeartsSettings.HEART_POINTS).grab_focus()
	await _key(KEY_RIGHT)
	_check(screen.can_start(), "a heart worth a point makes the match playable again")
	# The sitting: a typed seed. What the hands show has no row here.
	_check(
		not _all_text(screen).to_lower().contains("concealed"),
		"the chooser does not offer what the menu's entries decide"
	)
	await _click(screen.seed_field().global_position + screen.seed_field().size * 0.5)
	for keycode: Key in [KEY_4, KEY_X, KEY_2]:
		await _type(keycode)
	_check(
		menu.settings.seed_text == "42", "the seed takes digits only: %s" % screen.seed_field().text
	)
	# The talk: Right on the commentary row steps full round to off.
	_check(screen.session_row(3).shown_value() == "Full", "the chooser offers the commentary")
	_check(screen.session_row(4).shown_value() == "Teaching table", "and the bots")
	_check(screen.session_row(5).shown_value() == "3 points", "and what earns praise")
	await _shot("03-settings-changed")
	screen.session_row(3).grab_focus()
	await _key(KEY_RIGHT)
	_check(menu.settings.commentary == Commentary.Level.OFF, "Right turns the commentary off")
	_check(screen.session_row(3).shown_value() == "Off", "the row shows it")
	await _click(screen.start_button().global_position + screen.start_button().size * 0.5)
	var stage: HandStage = menu.current as HandStage
	_check(stage != null, "Play a normal hand opens the table from the chooser")
	if stage == null:
		return
	await _until(func() -> bool: return _phase(stage) == HandObservation.Phase.PASS_INPUT)
	var rules: HeartsRulesSnapshot = HeartsSetup.snapshot_of(stage.setup.ruleset)
	_check(
		rules.heart_points == 1 and rules.queen_of_spades_points == 0, "the values reach the table"
	)
	_check(stage.setup.seed_value == 42, "the typed seed deals the hand")
	_check(stage.setup.visibility == Hearts.Visibility.CONCEALED, "the table is face down")
	for seat: Hearts.Seat in BOTS:
		_check(stage.board.hand_card_ids(seat).is_empty(), "seat %d shows no face" % seat)
	_check(stage.commentary() == Commentary.Level.OFF, "the table is as quiet as chosen")
	_check(stage.hud.tools.text().contains("Commentary: off"), "and says so on its button")
	_check(stage.hud.facts_text().contains("Hands face down"), "the table says so")
	_check(
		not _all_text(stage).contains("Seed"),
		"a concealed table does not show the seed during play"
	)
	_check(
		stage.hud.rules_text().contains("Points for the queen of spades: 0"),
		"the table names the changed rule: %s" % stage.hud.rules_text()
	)
	await _pause(0.9)
	await _shot("04-table-from-settings")
	await _key(KEY_ESCAPE)
	await _pause(0.3)
	_check(menu.current == null, "Esc at the table comes back to the menu")
	_check(
		get_tree().root.find_children("*", "HandStage", true, false).is_empty(), "no table is left"
	)
	_check(menu.summary_text().contains("Changed rules."), "the menu states the changed rules")
	await _shot("05-menu-changed")
	for _index: int in range(2):
		await _key(KEY_DOWN)
	_check(menu.button(&"lesson").has_focus(), "Down twice reaches Teaching trick")
	await _key(KEY_ENTER)
	_check(menu.current is LessonStage, "Teaching trick opens the lesson")
	await _pause(0.5)
	await _shot("06-lesson-from-menu")
	await _key(KEY_ESCAPE)
	_check(menu.current == null, "Esc leaves the lesson")
	await _click(menu.button(&"host").global_position + Vector2(40.0, 20.0))
	_check(menu.current is HostStory, "Host story opens by pointer")
	await _pause(0.5)
	await _key(KEY_ESCAPE)
	await _pause(0.3)
	_check(menu.current == null and menu.button(&"play").has_focus(), "the menu is back with focus")
	_check(
		get_tree().root.find_children("*", "LessonStage", true, false).is_empty(),
		"no lesson is left"
	)
	await _tour_rules(menu)
	await _click(menu.button(&"host_hand").global_position + Vector2(40.0, 16.0))
	_check(menu.current is HostHandStory, "the second host story opens by pointer")
	await _pause(0.5)
	await _key(KEY_ESCAPE)
	await _pause(0.3)
	_check(menu.current == null and menu.button(&"play").has_focus(), "and Esc leaves it")
	_check_frames(MENU_FRAMES)


## The two entries that start a hand, each by keyboard. The first is the
## normal hand: the other seats hold card backs and the table is searched
## for a hidden card, at once and on every frame until it is left. The
## second shows every hand. Each starts a new table and frees the last.
func _play_both_entries(menu: MainMenu) -> void:
	menu.settings.seed_text = str(ENTRY_SEED)
	await _key(KEY_ENTER)
	var normal: HandStage = menu.current as HandStage
	_check(normal != null, "Enter on the first entry opens a table")
	if normal == null:
		return
	_adopt(normal)
	await _until(_dealt.bind(normal))
	_check(normal.setup.visibility == Hearts.Visibility.CONCEALED, "a normal hand is face down")
	_check(normal.setup.seed_value == ENTRY_SEED, "it is dealt from the seed chosen")
	_check(normal.hud.facts_text().contains("Hands face down"), "and the table says so")
	_check(not _all_text(normal).to_lower().contains("concealed"), "in the words of the menu")
	for seat: Hearts.Seat in BOTS:
		_check(normal.board.hand_nodes(seat).size() == 13, "seat %d holds thirteen backs" % seat)
		_check(normal.hud.plate_text(seat).contains("0 pts"), "seat %d has no points yet" % seat)
	_check(_shown_ids().size() == 13, "the learner sees their own thirteen cards")
	await _pause(0.9)
	_check_table("the normal hand from the menu")
	await _rest()
	await _shot("00a-normal-hand")
	await _key(KEY_ESCAPE)
	await _pause(0.3)
	_check(menu.current == null and menu.button(&"play").has_focus(), "Esc comes back to the menu")
	_check(
		get_tree().root.find_children("*", "HandStage", true, false).is_empty(),
		"the normal table is gone"
	)
	await _key(KEY_DOWN)
	_check(menu.button(&"play_open").has_focus(), "Down reaches Play with hands face up")
	await _key(KEY_ENTER)
	var open: HandStage = menu.current as HandStage
	_check(open != null and open != normal, "Enter on the second entry opens a new table")
	if open == null:
		return
	_adopt(open)
	await _until(_dealt.bind(open))
	_check(open.setup.visibility == Hearts.Visibility.OPEN, "the second entry shows every hand")
	_check(open.setup.seed_value == ENTRY_SEED, "the same deal, as the settings say")
	_check(
		open.hud.facts_text().contains("Seed %d  ·  hands face up" % ENTRY_SEED),
		"the table says so: %s" % open.hud.facts_text()
	)
	for seat: Hearts.Seat in BOTS:
		_check(open.board.hand_card_ids(seat).size() == 13, "seat %d shows thirteen faces" % seat)
		for node: Card in open.board.hand_nodes(seat):
			_check(not node is CardTable.CardBack, "seat %d holds no card back" % seat)
	await _pause(0.9)
	await _shot("00b-face-up-hand")
	await _key(KEY_ESCAPE)
	await _pause(0.3)
	_check(menu.current == null and menu.button(&"play").has_focus(), "Esc comes back again")
	_check(
		get_tree().root.find_children("*", "HandStage", true, false).is_empty(),
		"the open table is gone"
	)
	menu.settings.seed_text = ""


## The cards are down and the table waits for the learner: to answer its
## first line, as a new project's talking table does, or to pass.
func _dealt(stage: HandStage) -> bool:
	var waiting: Array[HandObservation.Phase] = [
		HandObservation.Phase.TEACHING_LINE, HandObservation.Phase.PASS_INPUT
	]
	return waiting.has(_phase(stage)) and not stage.board.dealing


## Takes a table the menu made as the one this run reads and searches.
func _adopt(stage: HandStage) -> void:
	_stage = stage
	_seen.clear()
	_concealed = stage.setup != null and stage.setup.visibility == Hearts.Visibility.CONCEALED
	_watch_frames()


## The rules page from the menu: the rules as the chooser left them, each
## with its example, walked by keyboard.
func _tour_rules(menu: MainMenu) -> void:
	await _click(menu.button(&"rules").global_position + Vector2(40.0, 16.0))
	var page: RulesScreen = menu.current as RulesScreen
	_check(page != null, "Rules reference opens by pointer")
	if page == null:
		return
	await _pause(0.4)
	var fresh: Array[RuleReferenceEntry] = HeartsRulesReference.entries(
		menu.settings.validate().rules
	)
	_check(page.entries.size() == fresh.size() and fresh.size() >= 8, "one page per rule")
	_check(page.entry_button(0).has_focus(), "the first rule has focus")
	var words: String = ""
	for index: int in range(fresh.size()):
		_check(page.selected_index() == index, "Down reaches rule %d" % index)
		_check(page.strays(fresh).is_empty(), "rule %d is the rules' own" % index)
		for face: LessonCardFace in page.page_faces():
			_check(_screen().encloses(face.get_global_rect()), "its cards are on screen")
		words += page.page_text()
		if page.selected_key() in [&"follow_suit", &"trick_winner", &"penalties"]:
			await _rest()
			await _shot("07-rules-%s" % page.selected_key())
		await _key(KEY_DOWN)
	# The chooser set the queen to nothing and a heart to one point.
	_check(
		words.contains("the queen of spades costs 0 points"),
		"the page states the chosen value of the queen"
	)
	_check(not words.contains("costs 13 points"), "and not the default")
	await _key(KEY_ESCAPE)
	await _pause(0.3)
	_check(menu.current == null and menu.button(&"play").has_focus(), "Esc leaves the rules page")


func _first_choice() -> HeartsSetting:
	for setting: HeartsSetting in HeartsSettings.catalog():
		if setting.is_choice() and setting.option_values().size() > 1:
			return setting
	return null
