# SPDX-License-Identifier: MPL-2.0
extends "drive_kit.gd"
## Scripted rendered run of the menu, the settings chooser and the full
## hand. Started by tools/drive/driver.gd for `--scene=menu` and
## `--scene=play`.
##
## Routes of `--scene=play`:
##   open, concealed  one hand from a fixed seed with every check: the deal,
##                    the pass, a refused offer and a refused card, a double
##                    press, a drag, a skip and a restart in mid-flight
##   moon             the first seed on which the headless runner finds a
##                    moon, played with the runner's own learner cards
##   match            two hands under changed rules, then "Play again"
## Every route chooses from the typed observation, never from pixels, and
## ends by comparing the scene's result with [HeartsRunner] on the same
## setup and learner actions. It prints one outcome line. tools/dev.py
## requires the open and the concealed run to print the same one.

const MENU_PATH: String = "res://examples/menu/menu.tscn"
const PLAY_PATH: String = "res://examples/play/play.tscn"
const BOTS: Array[Hearts.Seat] = [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]
const MINIMUM_CHECKS: Dictionary[String, int] = {
	"tour": 40, "open": 150, "concealed": 150, "moon": 30, "match": 40
}
const HAND_SEED: int = 11
const MOON_SEEDS: int = 400

var _stage: HandStage
var _pointer: bool = false
var _concealed: bool = false
## Cards the audience has seen: every card the learner has held and every
## card played. In a concealed run nothing else may be named anywhere.
var _seen: Dictionary[StringName, bool] = {}
var _results: Array[MatchResult] = []
var _done: Dictionary[String, bool] = {}
var _settled: int = 0


func _ready() -> void:
	super()
	_run.call_deferred()


func _run() -> void:
	var scene_name: String = _arguments.get("scene", "play")
	var route: String = _arguments.get("route", "open")
	var method: String = _arguments.get("input", "pointer")
	_pointer = method == "pointer"
	_check(method in ["pointer", "keyboard"], "--input is pointer or keyboard, not %s" % method)
	_check(MINIMUM_CHECKS.has(route), "unknown route %s" % route)
	_announce(scene_name, route, method)
	if scene_name == "menu":
		await _drive_menu()
	elif route == "moon":
		await _drive_moon()
	elif route == "match":
		await _drive_match()
	else:
		_concealed = route == "concealed"
		await _drive_hand()
	var minimum: int = MINIMUM_CHECKS.get(route, 1000)
	await _finish(minimum)


#region Menu and settings


func _drive_menu() -> void:
	var menu: MainMenu = _open(MENU_PATH) as MainMenu
	await _pause(0.4)
	_check(menu.button(&"play").has_focus(), "the menu opens with focus on Play a hand")
	for key: StringName in [&"play", &"lesson", &"host", &"settings", &"quit"]:
		_check(menu.button(key) != null and menu.button(key).visible, "the menu offers %s" % key)
	_check(menu.summary_text().contains("Standard rules."), "the menu states the rules in play")
	await _shot("00-menu")
	# Keyboard: down to Rules settings and open it.
	for _index: int in range(3):
		await _key(KEY_DOWN)
	_check(menu.button(&"settings").has_focus(), "Down reaches Rules settings")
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
	var length: SettingRow = screen.session_row(1)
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
	# The sitting: concealed hands by keyboard and a typed seed.
	screen.session_row(0).grab_focus()
	await _key(KEY_RIGHT)
	_check(menu.settings.visibility == Hearts.Visibility.CONCEALED, "hands are set to concealed")
	await _click(screen.seed_field().global_position + screen.seed_field().size * 0.5)
	for keycode: Key in [KEY_4, KEY_X, KEY_2]:
		await _type(keycode)
	_check(
		menu.settings.seed_text == "42", "the seed takes digits only: %s" % screen.seed_field().text
	)
	await _shot("03-settings-changed")
	await _click(screen.start_button().global_position + screen.start_button().size * 0.5)
	var stage: HandStage = menu.current as HandStage
	_check(stage != null, "Play with these opens the table")
	if stage == null:
		return
	await _until(func() -> bool: return _phase(stage) == HandObservation.Phase.PASS_INPUT)
	var rules: HeartsRulesSnapshot = HeartsSetup.snapshot_of(stage.setup.ruleset)
	_check(
		rules.heart_points == 1 and rules.queen_of_spades_points == 0, "the values reach the table"
	)
	_check(stage.setup.seed_value == 42, "the typed seed deals the hand")
	_check(stage.setup.visibility == Hearts.Visibility.CONCEALED, "the table is concealed")
	_check(stage.hud.facts_text().contains("Seed 42"), "the table shows the seed")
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
	await _key(KEY_DOWN)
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


func _first_choice() -> HeartsSetting:
	for setting: HeartsSetting in HeartsSettings.catalog():
		if setting.is_choice() and setting.option_values().size() > 1:
			return setting
	return null


#endregion

#region One hand with every check


func _drive_hand() -> void:
	var settings: PlaySettings = PlaySettings.new()
	settings.seed_text = str(HAND_SEED)
	if _concealed:
		settings.visibility = Hearts.Visibility.CONCEALED
	_start(settings)
	_check(_stage.board.dealing, "the deal is still arriving")
	await _pause(0.3)
	await _shot("00-deal")
	_check(_stage.board.focused_card_id() == &"", "no card takes focus during the deal")
	await _key(KEY_ENTER)
	_check(_stage.board.selected_ids().is_empty(), "a press during the deal chooses nothing")
	await _to_input()
	_check_table("the deal")
	await _pass(true)
	var turn: int = 0
	while await _to_input() and _phase(_stage) == HandObservation.Phase.LEARNER_INPUT:
		turn += 1
		await _take_turn(turn)
		if not _done.has("restart") and turn == 5:
			_done["restart"] = true
			await _restart_in_flight()
			turn = 0
	await _score_and_compare("open" if not _concealed else "concealed")


## The pass: two cards, a refused offer, a card put back, then three.
func _pass(thorough: bool) -> void:
	var board: HandBoard = _stage.board
	var plan: Array[StringName] = _highest(_learner_cards(), 3)
	_check(_phase(_stage) == HandObservation.Phase.PASS_INPUT, "the hand opens on the pass")
	_check_before_exchange("the pass prompt")
	_check(board.input_mode == HandBoard.Mode.PASS, "the table takes a pass")
	if not thorough:
		for card_id: StringName in plan:
			await _pick(card_id)
		await _confirm_pass()
		return
	await _shot("01-pass-prompt")
	var before: String = _digest()
	await _pick(plan[0])
	await _pick(plan[1])
	_check(
		board.selected_ids() == plan.slice(0, 2),
		"two cards are chosen: %s" % str(board.selected_ids())
	)
	var face: LessonCardFace = board.card_node(plan[0]).get_layout() as LessonCardFace
	_check(face.tag == HandBoard.TAG_PASS, "a chosen card is tagged in words")
	await _shot("02-pass-two-chosen")
	await _confirm_pass()
	await _pause(0.4)
	var after: HandObservation = _stage.session.observe()
	_check(after.phase == HandObservation.Phase.PASS_INPUT, "two cards are not a pass")
	_check(_digest() == before and after.refusal_count == 1, "the refused offer changes nothing")
	var wanted: String = (
		HandText.PASS_REFUSALS[Hearts.RuleReason.PASS_WRONG_COUNT] % HeartsPolicies.PASS_COUNT
	)
	_check(_stage.hud.line_text() == wanted, "the refusal says why: %s" % _stage.hud.line_text())
	_check_before_exchange("the refused pass")
	_check(board.selected_ids().size() == 2, "the chosen cards stay chosen")
	await _shot("03-pass-refused")
	await _pick(plan[1])
	_check(board.selected_ids() == plan.slice(0, 1), "choosing a card again puts it back")
	await _pick(plan[1])
	await _pick(plan[2])
	_check(board.selected_ids() == plan, "three cards are chosen")
	await _shot("04-pass-three-chosen")
	await _confirm_pass()
	_check(_phase(_stage) != HandObservation.Phase.PASS_INPUT, "three cards are accepted")
	_check(_digest() != before, "the exchange changed the hands")
	await _pause(0.12)
	await _shot("05-pass-exchange")
	await _until(func() -> bool: return not _tagged(HandBoard.TAG_NEW).is_empty())
	_check(_tagged(HandBoard.TAG_NEW).size() == 3, "three received cards are marked")
	for card_id: StringName in plan:
		_check(not _learner_ids().has(card_id), "%s left the hand" % card_id)
	await _shot("06-received")
	_check_table("the pass")


func _confirm_pass() -> void:
	if _pointer:
		var button: Button = _stage.board.find_child("PassButton", true, false) as Button
		await _click(button.global_position + button.size * 0.5)
	else:
		await _key(KEY_P)


func _take_turn(turn: int) -> void:
	var board: HandBoard = _stage.board
	var observation: HandObservation = _stage.session.observe()
	var chosen: StringName = _lowest(observation.legal_cards)
	var held: int = _learner_ids().size()
	_check(board.input_mode == HandBoard.Mode.PLAY, "turn %d: the table takes a play" % turn)
	_check(_ids(board.trick_card_ids()) == _play_ids(observation.trick), "turn %d: trick" % turn)
	_check(
		_sorted(board.highlighted_ids()) == _sorted(_card_ids(observation.legal_cards)),
		"turn %d: exactly the legal cards are raised" % turn
	)
	_check(
		_stage.hud.plate_text(Hearts.Seat.LEARNER).contains("your turn"), "turn %d: marked" % turn
	)
	_check_table("turn %d" % turn)
	if _once("turn"):
		await _pause(0.3)
		await _shot("07-learner-turn")
		await _inspect(observation)
	if not observation.trick.is_empty() and _once("mid-trick"):
		await _shot("09-mid-trick")
	for option: RuleResult in observation.options:
		if not option.allowed and _once("refused"):
			await _refuse(option)
	if _pointer and turn == 3 and _once("drag"):
		await _drag_away(chosen)
	var before: String = _digest()
	await _pick(chosen)
	if turn == 2:
		# A second press right away must not play another card.
		await _pick_again(chosen)
	await _until(func() -> bool: return _phase(_stage) != HandObservation.Phase.LEARNER_INPUT)
	_check(_digest() != before, "turn %d: the legal card is committed" % turn)
	if turn == 4:
		await _key(KEY_S)
		_check(_stage.board.skipping or _at_input(), "S skips to the learner's turn")
	if not _done.has("collect"):
		await _until(func() -> bool: return _collecting_or_input())
		if _phase(_stage) == HandObservation.Phase.COLLECTING and _once("collect"):
			await _pause(0.3)
			await _shot("10-trick-collection")
	await _to_input()
	_check(_learner_ids().size() == held - 1, "turn %d: exactly one card left the hand" % turn)


## Keyboard alone: every learner card is reached, named and judged.
func _inspect(observation: HandObservation) -> void:
	var board: HandBoard = _stage.board
	await _key(KEY_HOME)
	for option: RuleResult in observation.options:
		await _focus(option.card.id)
		var wanted: String = HeartsRuleText.card_description(option)
		_check(_stage.hud.caption_text() == wanted, "focus reads '%s'" % _stage.hud.caption_text())
		var node: Card = board.card_node(option.card.id)
		var spoken: String = "%s. %s" % [node.accessibility_name, node.accessibility_description]
		_check(spoken == wanted, "%s is named the same for assistive tools" % option.card.id)
		_check(node.tooltip_text.is_empty(), "%s opens no tooltip" % option.card.id)
		var face: LessonCardFace = node.get_layout() as LessonCardFace
		_check(face.dimmed != option.allowed, "%s is veiled exactly when illegal" % option.card.id)
		_check(face.focus_ring, "%s shows the focus ring" % option.card.id)
		var box: Rect2 = node.get_global_rect()
		_check(
			box.position.y >= 500.0 and box.end.y <= 720.5, "%s is whole on screen" % option.card.id
		)
	await _shot("08-focus-last-card")


func _refuse(option: RuleResult) -> void:
	var before: HandObservation = _stage.session.observe()
	var unchanged: String = _digest()
	var trick: int = _stage.board.trick_card_ids().size()
	await _pick(option.card.id)
	await _pause(0.4)
	var after: HandObservation = _stage.session.observe()
	_check(_digest() == unchanged, "refusing %s changes no state" % option.card.id)
	_check(after.refusal_count == before.refusal_count + 1, "%s is refused" % option.card.id)
	_check(after.phase == HandObservation.Phase.LEARNER_INPUT, "the turn is not forfeited")
	_check(_learner_ids().has(option.card.id), "%s stays in the hand" % option.card.id)
	_check(_stage.board.trick_card_ids().size() == trick, "the trick is unchanged")
	var why: String = HeartsRuleText.restriction_text(option)
	_check(
		_stage.hud.line_text().contains(why), "the refusal explains: %s" % _stage.hud.line_text()
	)
	await _shot("09b-refused-card")


## A drag has no drop target. It must move nothing and commit nothing.
func _drag_away(card_id: StringName) -> void:
	var before: String = _digest()
	var home: Vector2 = _stage.board.card_node(card_id).position
	await _drag(_strip(card_id), HandBoard.TRICK_CENTER)
	await _pause(0.3)
	_check(_digest() == before, "a drag commits nothing")
	_check(_phase(_stage) == HandObservation.Phase.LEARNER_INPUT, "a drag leaves the turn open")
	_check(_learner_ids().has(card_id), "the dragged card stays in the hand")
	_check(_stage.board.trick_card_ids().size() <= 3, "a drag puts no card in the trick")
	await _move(Vector2(640.0, 300.0))
	await _pause(0.3)
	var back: Vector2 = _stage.board.card_node(card_id).position
	_check(absf(back.x - home.x) < 1.0, "the dragged card is back in its place")


func _pick_again(card_id: StringName) -> void:
	if _pointer:
		await _click(_strip_or_center(card_id))
	else:
		await _key(KEY_ENTER)


## R while a bot's card is in the air: the hand is dealt again and nothing
## of the interrupted play is left.
func _restart_in_flight() -> void:
	var observation: HandObservation = _stage.session.observe()
	await _pick(_lowest(observation.legal_cards))
	await _until(func() -> bool: return _phase(_stage) == HandObservation.Phase.ANIMATING)
	await _key(KEY_R)
	_check(_stage.session.observe().tricks_settled == 0, "restart goes back to the deal")
	_check(_stage.session.observe().cue_ids.is_empty(), "restart empties the hand's cues")
	_check(_stage.board.trick_card_ids().is_empty(), "restart clears the trick")
	_check(_stage.board.highlighted_ids().is_empty(), "restart leaves no highlight")
	_check(not _stage.hud.is_score_shown(), "restart shows no score")
	for seat: Hearts.Seat in Hearts.seats():
		_check(_stage.board.hand_nodes(seat).size() == 13, "restart deals 13 to seat %d" % seat)
	await _shot("12-restarted")
	await _to_input()
	_check(
		_phase(_stage) == HandObservation.Phase.PASS_INPUT, "the restarted hand asks for the pass"
	)
	_check(_stage.board.fx.is_idle(), "no effect of the old hand is left")
	_seen.clear()
	await _pass(false)


#endregion

#region Moon and match


func _drive_moon() -> void:
	var settings: PlaySettings = PlaySettings.new()
	var script: Array[HandAction] = []
	for seed_value: int in range(1, MOON_SEEDS):
		settings.seed_text = str(seed_value)
		var found: MatchResult = HeartsRunner.new().run(settings.make_setup())
		if found != null and found.hands[0].score.has_shooter:
			script = _learner_actions(found)
			break
	_check(not script.is_empty(), "the runner finds a moon within %d seeds" % MOON_SEEDS)
	if script.is_empty():
		return
	print("drive: moon seed=%s" % settings.seed_text)
	settings.fast = true
	_start(settings)
	while await _to_input() and _phase(_stage) != HandObservation.Phase.HAND_RESULT_LINE:
		var action: HandAction = script.pop_front()
		var before: String = _digest()
		for card: PlayingCard in action.cards:
			await _pick(card.id)
		if action.kind == HandAction.Kind.PASS:
			await _confirm_pass()
		await _until(func() -> bool: return _digest() != before)
		await _key(KEY_S)
	await _until(_stage.hud.is_score_shown)
	await _pause(0.45)
	_check(_stage.board.fx.count_of(TableFx.Kind.MOON) == 1, "the moon has its own effect")
	_check(_stage.hud.score_text().contains("shot the moon"), "the panel names the moon")
	await _shot("00-moon")
	await _score_and_compare("moon")


func _drive_match() -> void:
	var settings: PlaySettings = PlaySettings.new()
	settings.seed_text = "21"
	settings.length_kind = MatchLength.Kind.FIXED_HANDS
	settings.hand_count = 2
	settings.fast = true
	settings.visibility = Hearts.Visibility.CONCEALED
	settings.values[HeartsSettings.FIRST_TRICK] = HeartsPolicies.FirstTrick.ANY_CARD
	settings.values[HeartsSettings.MOON] = HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	settings.values[HeartsSettings.HEARTS_BREAKING] = HeartsPolicies.HeartsBreaking.ANY_TIME
	_start(settings)
	_check(_stage.hud.rules_text().contains("Changed rules."), "the table names the changed rules")
	_check(_stage.hud.facts_text().contains("Hand 1 of 2"), "the table counts the hands")
	await _play_hand_fast()
	await _until(_stage.hud.is_score_ready)
	_check(_stage.hud.score_text().begins_with("Hand 1"), "the first score is a hand's score")
	_check(_results.is_empty(), "no result before the last hand")
	await _pause(0.9)
	await _shot("00-first-hand-score")
	await _key(KEY_ENTER)
	await _to_input()
	_check(_stage.hud.facts_text().contains("Hand 2 of 2"), "Enter deals the second hand")
	_check(not _stage.hud.is_score_shown(), "the score panel is gone")
	await _play_hand_fast()
	await _until(_stage.hud.is_score_ready)
	await _pause(0.9)
	await _shot("01-match-end")
	await _score_and_compare("match")


func _play_hand_fast() -> void:
	while await _to_input() and _phase(_stage) != HandObservation.Phase.HAND_RESULT_LINE:
		var before: String = _digest()
		if _phase(_stage) == HandObservation.Phase.PASS_INPUT:
			await _pass(false)
		else:
			await _pick(_lowest(_stage.session.observe().legal_cards))
		await _until(func() -> bool: return _digest() != before)
		await _key(KEY_S)
		_check_table("a fast hand")


#endregion

#region The score, the runner and the concealed table


## Reads the score panel, answers it and compares the typed result with the
## headless runner on the same setup and learner actions.
func _score_and_compare(route: String) -> void:
	await _until(_stage.hud.is_score_ready)
	var setup: HandSetup = _stage.setup
	_check(_stage.board.highlighted_ids().is_empty(), "no highlight is left at the score")
	_check(_stage.board.trick_card_ids().is_empty(), "the last trick is collected")
	_check_table("the score")
	await _pause(0.9)
	var panel: String = _stage.hud.score_text()
	_check(panel.contains("Match over"), "the last score ends the match")
	if route != "moon":
		await _shot("11-hand-score")
	# Enter on the panel: the match ends with one result and a new one starts.
	await _key(KEY_ENTER)
	await _until(func() -> bool: return not _results.is_empty())
	_check(_results.size() == 1, "one result for the match")
	if _results.is_empty():
		return
	var result: MatchResult = _results[0]
	for seat: Hearts.Seat in Hearts.seats():
		var row: String = panel.split("\n")[seat + 1]
		_check(
			row.begins_with(HandText.seat_name(seat)) and row.ends_with(str(result.totals[seat])),
			"the panel shows the result's total for seat %d: %s" % [seat, row]
		)
	var runner: HeartsRunner = HeartsRunner.new()
	var headless: MatchResult = runner.run(setup, _learner_actions(result))
	_check(runner.failure.is_empty(), "the runner accepts the same actions: %s" % runner.failure)
	var same: bool = headless != null and headless.fingerprint() == result.fingerprint()
	_check(same, "the scene and the headless runner agree on the whole result")
	_check(headless != null and headless.cue_ids == result.cue_ids, "and on the cue IDs")
	var plays: PackedStringArray = PackedStringArray()
	for record: HandRecord in result.hands:
		plays.append(str(record.actions))
		_check(record.tricks.size() == 13, "hand %d has thirteen tricks" % record.hand_number)
	print(
		(
			"drive: hand outcome route=%s seed=%d plays=%s totals=%s cues=%s runner=%s"
			% [
				route,
				setup.seed_value,
				"|".join(plays).sha256_text().left(16),
				str(result.totals),
				str(result.cue_ids),
				"same" if same else "DIFFERENT"
			]
		)
	)
	await _to_input()
	_check(_stage.session.observe().hand_number == 1, "Play again deals a new match")
	_check(not _stage.hud.is_score_shown(), "the score panel is gone after Play again")


## What must hold of the table at any moment, and in a concealed run the
## whole of P10: card backs only, and no word about a card nobody has seen.
func _check_table(when: String) -> void:
	for card: PlayingCard in _learner_cards():
		_seen[card.id] = true
	if not _concealed:
		return
	for seat: Hearts.Seat in BOTS:
		for node: Card in _stage.board.hand_nodes(seat):
			_check(node is CardTable.CardBack, "%s: seat %d holds only card backs" % [when, seat])
			_check(node.card_data == null, "%s: a card back carries no card" % when)
			_check(node.accessibility_name == "Face-down card", "%s: a back is named as one" % when)
		_check(
			_stage.board.hand_card_ids(seat).is_empty(), "%s: seat %d shows no face" % [when, seat]
		)
	var words: String = _all_text(_stage)
	for card: PlayingCard in PlayingCard.deck():
		if _seen.has(card.id):
			continue
		var named: bool = words.contains(HeartsRuleText.card_label(card))
		named = named or words.contains(HeartsRuleText.card_name(card))
		if not card.is_queen_of_spades():
			# The rules name the queen of spades. Any other card is named only
			# when it is in view.
			named = named or words.to_lower().contains(HeartsRuleText.card_name(card).to_lower())
		_check(not named, "%s: nothing names the unseen %s" % [when, card.id])
	for found: Node in _stage.find_children("*", "Card", true, false):
		var data: LessonCardData = (found as Card).card_data as LessonCardData
		if data != null and data.playing_card != null:
			_check(_seen.has(data.playing_card.id), "%s: no unseen card exists as a node" % when)


## Until the pass is shown nobody may know who leads, and the table is
## never given the seed or the deal's own ID. The strip shows the seed
## because the host knows it.
func _check_before_exchange(when: String) -> void:
	var view: TableSnapshot = _stage.session.observe().table
	_check(not view.has_leader, "%s: the table is given no leader" % when)
	for seat: Hearts.Seat in Hearts.seats():
		for mark: String in HandHud.TURN_TEXTS.values():
			_check(
				not _stage.hud.plate_text(seat).contains(mark),
				"%s: no seat is marked as playing" % when
			)
	var public_id: String = String(view.fixture_id)
	_check(
		public_id == "%s/hand%d" % [_stage.setup.match_id, view.hand_number],
		"%s: the hand is named by the match, not the deal: %s" % [when, public_id]
	)
	var seed_text: String = str(_stage.setup.seed_value)
	var words: String = _all_text(_stage).replace(_stage.hud.facts_text(), "")
	_check(not words.contains("Seed %s" % seed_text), "%s: only the strip shows the seed" % when)
	_check(not _all_text(_stage).contains("hearts.seed"), "%s: nothing names the deal" % when)


## Every text a person or an assistive tool could read under a node.
func _all_text(top: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for node: Node in top.find_children("*", "", true, false):
		parts.append(String(node.name))
		var control: Control = node as Control
		if control == null:
			continue
		parts.append(control.tooltip_text)
		parts.append(control.accessibility_name)
		parts.append(control.accessibility_description)
		for property: String in ["text", "placeholder_text"]:
			if property in control:
				parts.append(str(control.get(property)))
	return "\n".join(parts)


#endregion

#region Reading and playing the table


func _start(settings: PlaySettings) -> void:
	var packed: PackedScene = load(PLAY_PATH) as PackedScene
	_stage = packed.instantiate() as HandStage
	_stage.autostart = false
	_stage.settings = settings
	get_tree().root.add_child(_stage)
	get_tree().current_scene = _stage
	_stage.match_finished.connect(_results.append)
	_stage.board.card_played.connect(_on_card_played)
	_stage.hud.hearts_broke.connect(_on_hearts_broke)
	_check(_stage.begin().is_ok(), "the setup is accepted")
	_check(
		_stage.hud.facts_text().contains("Seed %d" % _stage.setup.seed_value), "the seed is shown"
	)
	_check(not _stage.hud.rules_text().is_empty(), "the goal and the rules are shown")


func _on_card_played(card_id: StringName, _seat: Hearts.Seat) -> void:
	_seen[card_id] = true


func _on_hearts_broke() -> void:
	if _once("hearts"):
		await _pause(0.3)
		_check(
			_stage.hud.facts_text().contains("Hearts are broken"),
			"the table says hearts are broken"
		)
		await _shot("10b-hearts-broken")


func _once(what: String) -> bool:
	if _done.has(what):
		return false
	_done[what] = true
	return true


func _phase(stage: HandStage) -> HandObservation.Phase:
	return stage.session.observe().phase


func _digest() -> String:
	return _stage.session.state_digest()


func _at_input() -> bool:
	var phase: HandObservation.Phase = _phase(_stage)
	if phase == HandObservation.Phase.HAND_RESULT_LINE or phase == HandObservation.Phase.FINISHED:
		return true
	if _stage.board.dealing:
		return false
	return phase == HandObservation.Phase.PASS_INPUT or phase == HandObservation.Phase.LEARNER_INPUT


func _collecting_or_input() -> bool:
	return _phase(_stage) == HandObservation.Phase.COLLECTING or _at_input()


## Waits until the learner must act or the score is up. True when it is.
func _to_input() -> bool:
	await _until(_at_input)
	var settled: int = _stage.session.observe().tricks_settled
	_check(settled - _settled <= 1 or settled == 0, "at most one trick between two turns")
	_settled = settled
	return _at_input()


func _learner_cards() -> Array[PlayingCard]:
	return _stage.session.observe().table.seats[Hearts.Seat.LEARNER].cards


func _learner_ids() -> Array[StringName]:
	return _stage.board.hand_card_ids(Hearts.Seat.LEARNER)


func _tagged(tag: String) -> Array[StringName]:
	var found: Array[StringName] = []
	for node: Card in _stage.board.hand_nodes(Hearts.Seat.LEARNER):
		if (node.get_layout() as LessonCardFace).tag == tag:
			found.append(node.card_id)
	return found


## A point on the strip of a learner card that no neighbour covers.
func _strip(card_id: StringName) -> Vector2:
	return _stage.board.card_node(card_id).global_position + Vector2(22.0, 70.0)


func _strip_or_center(card_id: StringName) -> Vector2:
	var node: Card = _stage.board.card_node(card_id)
	if node == null or not _learner_ids().has(card_id):
		return Vector2(640.0, 660.0)
	return _strip(card_id)


func _pick(card_id: StringName) -> void:
	if _pointer:
		await _click(_strip(card_id))
	else:
		await _focus(card_id)
		await _key(KEY_ENTER)


func _focus(card_id: StringName) -> void:
	var board: HandBoard = _stage.board
	var order: Array[StringName] = _learner_ids()
	if board.focused_card_id() == &"":
		await _key(KEY_LEFT)
	var guard: int = 0
	while board.focused_card_id() != card_id and guard < 2 * order.size():
		var at: int = order.find(board.focused_card_id())
		await _key(KEY_RIGHT if order.find(card_id) > at else KEY_LEFT)
		guard += 1
	_check(board.focused_card_id() == card_id, "the keyboard reaches %s" % card_id)


func _type(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.unicode = keycode if pressed else 0
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame


func _highest(cards: Array[PlayingCard], count: int) -> Array[StringName]:
	var sorted: Array[PlayingCard] = cards.duplicate()
	sorted.sort_custom(PlayingCard.sorts_before)
	sorted.reverse()
	return _card_ids(sorted.slice(0, count))


func _lowest(cards: Array[PlayingCard]) -> StringName:
	var sorted: Array[PlayingCard] = cards.duplicate()
	sorted.sort_custom(PlayingCard.sorts_before)
	return sorted[0].id


func _card_ids(cards: Array[PlayingCard]) -> Array[StringName]:
	var ids: Array[StringName] = []
	for card: PlayingCard in cards:
		ids.append(card.id)
	return ids


func _play_ids(plays: Array[TrickPlay]) -> Array[String]:
	var ids: Array[String] = []
	for play: TrickPlay in plays:
		ids.append(String(play.card.id))
	return ids


func _sorted(card_ids: Array[StringName]) -> Array[String]:
	var texts: Array[String] = _ids(card_ids)
	texts.sort()
	return texts


func _learner_actions(result: MatchResult) -> Array[HandAction]:
	var actions: Array[HandAction] = []
	for record: HandRecord in result.hands:
		for action: HandAction in record.actions:
			if action.seat == Hearts.Seat.LEARNER:
				actions.append(action)
	return actions

#endregion
