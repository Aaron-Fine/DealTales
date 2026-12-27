# SPDX-License-Identifier: MPL-2.0
extends "drive_kit.gd"
## Scripted rendered run of the front door and the three two-player tables.
## Started by tools/drive/driver.gd for `--scene=duel`. The route is the
## game: cassino, cribbage or gin. Each run comes in by the front door,
## looks at the lobby, plays a short match to its end with real key or mouse
## events and goes back out. The learner follows Emily's advice, and the
## same match is played without a table beside it: both must agree.
##
## The fourth route is the story: the cribbage lobby opens it, William talks
## between the deals, the board is put away in the middle of one and taken
## out again, and the match is played to its last word.
##
## The front door keeps nothing on disk in these runs.

const CHECKS: int = 40
const SEEDS: Dictionary[String, int] = {"cassino": 21, "cribbage": 22, "gin": 23}
const GAMES: Dictionary[String, Duel.GameId] = {
	"cassino": Duel.GameId.CASSINO,
	"cribbage": Duel.GameId.CRIBBAGE,
	"gin": Duel.GameId.GIN,
}
const STORY: String = "story"
const STORY_SEED: int = 24
## A moment for the snow to stand still at.
const SNOW_MOMENT: float = 3.0
## Keyboard focus moves over at most this many cards and buttons.
const MOST_STEPS: int = 40

var _pointer: bool = true
var _door: FrontDoor
var _stage: DuelStage
var _tale: HostDuelStory
var _said: Array[String] = []
var _done: Dictionary[String, bool] = {}
var _turns: int = 0


func _ready() -> void:
	super()
	_run.call_deferred()


func _run() -> void:
	var route: String = _arguments.get("route", "cassino")
	var method: String = _arguments.get("input", "pointer")
	_pointer = method == "pointer"
	_check(GAMES.has(route) or route == STORY, "unknown route %s" % route)
	_announce("duel", route, method)
	_door = FrontDoor.new()
	_door.store = FrontStore.new("")
	_door.next_seed = SEEDS.get(route, STORY_SEED)
	get_tree().root.add_child(_door)
	await _pause(0.5)
	await _shot("00-front-door")
	if route == STORY:
		await _drive_story()
		await _finish(CHECKS)
		return
	await _enter(GAMES[route])
	if _stage != null:
		await _play_match()
		await _leave(GAMES[route])
	await _finish(CHECKS)


## From the four games through the lobby to the table.
func _enter(game: Duel.GameId) -> void:
	var tile: GameTile = _door.tile(Duel.GAME_KEYS[game])
	_check(_door.tile(&"hearts").has_focus(), "the door opens with focus on the first game")
	await _press(tile)
	var lobby: Lobby = _door.current as Lobby
	_check(lobby != null and lobby.game == game, "the tile opens its lobby")
	if lobby == null:
		return
	await _pause(0.3)
	await _shot("01-lobby")
	for row: SettingRow in lobby.rows():
		_check(_on_screen(row), "%s is on screen" % row.title)
	if game == Duel.GameId.CRIBBAGE:
		await _practice(lobby)
		lobby = _door.current as Lobby
	if game == Duel.GameId.GIN:
		await _practice_discards(lobby)
		lobby = _door.current as Lobby
	await _press(lobby.button(&"rules"))
	_check(_door.current is RulesScreen, "the lobby opens the rules")
	await _pause(0.3)
	await _shot("02-rules")
	await _key(KEY_ESCAPE)
	lobby = _door.current as Lobby
	_check(lobby != null, "Esc comes back to the lobby")
	# The shortest match, so that the end is reached. The bot is William,
	# and in Cribbage the learner counts first.
	var table: DuelSetup = _door.store.table(game)
	table.opponent = Duel.Character.WILLIAM
	var length: DuelOption = table.rules.options()[0]
	var shortest: int = length.values[0]
	for value: int in length.values:
		shortest = mini(shortest, value)
	table.rules.choose(length.id, shortest)
	if game == Duel.GameId.CRIBBAGE:
		table.rules.choose(CribbageGame.COUNTING, CribbageGame.YOU_COUNT)
	await _press(lobby.button(&"play"))
	_stage = _door.current as DuelStage
	_check(_stage != null, "New match opens a table")


func _practice(lobby: Lobby) -> void:
	await _press(lobby.button(&"practice"))
	var practice: CountPractice = _door.current as CountPractice
	_check(practice != null, "the lobby opens the count practice")
	if practice == null:
		return
	var worth: int = CribbageCount.of(practice.hand, practice.starter, false).total
	for _index: int in range(worth):
		await _key(KEY_RIGHT)
	_check(practice.said() == worth, "Right counts up")
	await _pause(0.3)
	await _shot("03-practice")
	await _key(KEY_ENTER)
	await _pause(0.9)
	await _until(func() -> bool: return not practice.is_counting())
	_check(practice.streak == 1, "a right count is a streak of one")
	await _pause(0.4)
	await _shot("04-practice-counted")
	await _key(KEY_ESCAPE)


## One right answer after a hint, one plain wrong one and one right.
func _practice_discards(lobby: Lobby) -> void:
	await _press(lobby.button(&"practice"))
	var practice: DiscardPractice = _door.current as DiscardPractice
	_check(practice != null, "the lobby opens the discard practice")
	if practice == null:
		return
	await _pause(0.5)
	await _shot("03-practice")
	await _press(practice.hint_button())
	_check(practice.prompt_text() == practice.drill.idea.idea, "the hint names the idea")
	await _pause(0.3)
	await _shot("04-practice-hint")
	await _let_go(practice, practice.drill.best_card())
	_check(practice.streak == 0, "a hinted answer adds nothing")
	await _press(practice.go_button())
	var wrong: PlayingCard = null
	for card: PlayingCard in practice.drill.seen.hand:
		if practice.drill.discard(card) != null and not practice.drill.right_cards().has(card):
			wrong = card
	await _let_go(practice, wrong)
	_check(practice.streak == 0, "a worse card is no right answer")
	await _pause(0.5)
	await _shot("05-practice-worse")
	await _press(practice.go_button())
	await _let_go(practice, practice.drill.best_card())
	_check(practice.streak == 1, "the best card is")
	await _pause(1.6)
	await _shot("06-practice-right")
	await _key(KEY_ESCAPE)
	_check(_door.store.best_discards == 1, "the best row is kept")


func _let_go(practice: DiscardPractice, card: PlayingCard) -> void:
	await _pause(0.4)
	if _pointer:
		await _click(practice.card_node(card).get_global_transform() * Vector2(10.0, 60.0))
	else:
		await _press(practice.card_node(card))
	await _press(practice.go_button())
	_check(practice.answered == card, "%s goes" % card.id)


func _play_match() -> void:
	var twin: DuelSession = DuelSession.new(DuelSetup.from_data(_stage.setup.to_data()))
	await _key(KEY_F)
	_check(_stage.fast, "F makes the table fast")
	while _stage.result_panel == null and _turns < 200 and _failures.is_empty():
		await _until(func() -> bool: return _stage.is_waiting())
		if _stage.balloon.is_waiting():
			await _read()
		elif _stage.is_choosing():
			await _take_turn()
		elif _stage.action_button(&"next") != null:
			await _pause(0.5)
			if _once("deal"):
				await _shot("20-deal-over")
			await _press(_stage.action_button(&"next"))
	_check(_stage.result_panel != null, "the match comes to its end")
	await _pause(1.2)
	await _shot("30-result")
	_finish_twin(twin)
	_check(twin.scores() == _stage.session.scores(), "the table and the bare session agree")
	print(
		(
			"drive: duel outcome route=%s scores=%s turns=%d runner=%s"
			% [
				_arguments.get("route", ""),
				_stage.session.scores(),
				_turns,
				"same" if twin.scores() == _stage.session.scores() else "different"
			]
		)
	)


func _read() -> void:
	var kind: String = "line" if _stage.balloon.speaker_text() == "Table" else "praise"
	if _once(kind):
		await _pause(0.4)
		await _shot("10-%s" % kind)
	_check(_on_screen(_stage.balloon), "the line is on screen")
	if _pointer:
		await _click(_stage.balloon.get_global_rect().get_center())
	else:
		await _key(KEY_ENTER)
	await _pause(0.1)


func _take_turn() -> void:
	_turns += 1
	if _once("turn"):
		await _pause(0.5)
		await _shot("11-turn")
		await _key(KEY_A)
		_check(_stage.balloon.is_waiting(), "A brings advice")
		await _pause(0.4)
		await _shot("12-advice")
		await _read()
		await _key(KEY_H)
		_check(_stage.covers.rules_screen != null, "H opens the rules over the table")
		await _pause(0.3)
		await _shot("13-rules-over")
		await _key(KEY_ESCAPE)
		_check(_stage.covers.rules_screen == null, "Esc closes them and stays at the table")
		await _try_pause()
		await _try_levels()
	var move: DuelMove = _stage.session.advise().move
	await _make(move)
	_check(
		not _stage.is_choosing(), "%s is accepted: %s" % [move.fingerprint(), _stage.story_text()]
	)


## Esc, a look at the rules from there, and back to the table by pointer.
func _try_pause() -> void:
	await _key(KEY_ESCAPE)
	_check(_stage.covers.pause_menu != null, "Esc pauses and does not leave")
	if _stage.covers.pause_menu == null:
		return
	await _pause(0.3)
	await _shot("13d-paused")
	await _key(KEY_H)
	_check(_stage.covers.rules_screen != null, "H opens the rules from the pause")
	await _key(KEY_ESCAPE)
	_check(_stage.covers.pause_menu != null, "Esc leads back to the pause")
	await _press(_stage.covers.pause_menu.button(PauseMenu.RESUME))
	_check(not _stage.is_paused() and _stage.is_choosing(), "Resume goes back to the turn")


## The settings over the table, then the table with less and less help.
func _try_levels() -> void:
	await _key(KEY_O)
	_check(_stage.covers.settings_page != null, "O opens the settings over the table")
	if _stage.covers.settings_page == null:
		return
	await _pause(0.3)
	await _shot("13a-settings")
	for shown: String in ["13b-standard", "13c-clean"]:
		if _stage.covers.settings_page == null:
			await _key(KEY_O)
		await _key(KEY_RIGHT)
		await _key(KEY_ESCAPE)
		_check(_stage.covers.settings_page == null, "Esc goes back to the table")
		await _pause(0.4)
		await _shot(shown)
	_check(_stage.aids.level() == TableAids.Level.CLEAN, "two steps make a clean table")
	await _key(KEY_O)
	await _key(KEY_RIGHT)
	await _key(KEY_ESCAPE)
	_check(_stage.aids.level() == TableAids.Level.GUIDED, "a third step brings all back")


func _make(move: DuelMove) -> void:
	match _stage.setup.rules.game:
		Duel.GameId.CRIBBAGE:
			await _make_cribbage(move)
		Duel.GameId.GIN:
			if move.card != null:
				await _press_card(move.card)
				if _once("discard"):
					await _pause(0.3)
					await _shot("14-discard-chosen")
			await _press(_stage.action_button(move.kind))
		_:
			await _make_cassino(move)


func _make_cribbage(move: DuelMove) -> void:
	match move.kind:
		CribbageGame.LAY_AWAY:
			for card: PlayingCard in move.cards:
				await _press_card(card)
			if _once("away"):
				await _pause(0.3)
				await _shot("14-lay-away")
			await _press(_stage.action_button(&"away"))
		CribbageGame.PLAY:
			if not (_stage.session.view() as CribbageView).laid.is_empty() and _once("peg"):
				await _pause(0.4)
				await _shot("15-pegging")
			await _press_card(move.card)
		_:
			for _index: int in range(move.amount):
				await _key(KEY_RIGHT)
			if _once("count"):
				await _pause(0.3)
				await _shot("16-you-count")
			await _press(_stage.action_button(&"say"))
			if _once("counting"):
				await _pause(1.2)
				await _shot("17-counted-out")


func _make_cassino(move: DuelMove) -> void:
	var seen: CassinoView = _stage.session.view() as CassinoView
	await _press_card(move.card)
	for card: PlayingCard in move.cards:
		await _press_card(card)
	for number: int in move.builds:
		await _press_card(seen.build(number).cards()[0])
	if move.kind == CassinoGame.TAKE and _once("take"):
		await _pause(0.3)
		await _shot("14-take-chosen")
	if move.kind == CassinoGame.BUILD and _once("build"):
		await _pause(0.3)
		await _shot("15-build-chosen")
	var key: StringName = move.kind
	if key == CassinoGame.BUILD:
		key = StringName("build_%d" % move.amount)
	await _press(_stage.action_button(key))


func _press_card(card: PlayingCard) -> void:
	var node: DuelCard = _stage.field.card_node(card)
	_check(node != null and not node.disabled, "%s can be pressed" % card.id)
	if node == null:
		return
	if _pointer:
		# Cards still on their way are where they are going a moment later.
		await _pause(0.3)
		# The strip on the left shows when the next card covers the rest.
		await _click(node.get_global_transform() * Vector2(10.0, 60.0))
	else:
		await _walk_to(node)
		await _key(KEY_ENTER)


func _press(control: Control) -> void:
	_check(control != null, "there is something to press")
	if control == null:
		return
	if _pointer:
		await _click(control.get_global_rect().get_center())
	else:
		await _walk_to(control)
		await _key(KEY_ENTER)


## Reaches a control with the arrow keys and Tab, as a person would.
func _walk_to(control: Control) -> void:
	for step: int in range(MOST_STEPS):
		if control.has_focus():
			return
		await _key(KEY_RIGHT if step < 8 else KEY_TAB)
	_check(false, "the keyboard never reached %s" % control.name)


func _leave(game: Duel.GameId) -> void:
	await _press(_stage.result_panel.leave_button())
	_check(_door.current is Lobby, "leaving the table comes back to the lobby")
	_check(_door.store.record_text(game).ends_with("of 1"), "the match is on the record")
	_check(_door.store.stored_match(game) == null, "a finished match does not wait")
	await _key(KEY_ESCAPE)
	_check(_door.current == null, "Esc comes back to the four games")
	await _pause(0.3)
	await _shot("31-front-door-after")
	if game == Duel.GameId.CASSINO and _pointer:
		await _review_deal()


## Follow the finished match into its own progress tab and practice drill.
func _review_deal() -> void:
	await _press(_door.get_node("Games/Study") as Button)
	var page: StudyRoom = _door.current as StudyRoom
	_check(page != null, "the study opens")
	if page == null:
		return
	await _press(page._column.get_node("Progress") as Button)
	await _press(page._column.get_node("Tabs/cassino") as Button)
	await _pause(0.2)
	await _shot("32-progress")
	var drill: Button = page._column.get_node("Drill%d" % CardExercise.Topic.CAPTURE) as Button
	_check(_on_screen(drill), "the matching drill fits")
	await _press(drill)
	_check(page.topic == CardExercise.Topic.CAPTURE, "the Cassino tab leads to capture practice")
	await _key(KEY_A)
	await _pause(0.2)
	await _shot("33-explanation")
	_check(_on_screen(page._hint), "the next hand is reachable")
	await _key(KEY_ESCAPE)
	_check(page._return_game == "cassino" and page.exercise == null, "back to Cassino progress")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	_check(_door.current == null, "back to all games")


func _finish_twin(twin: DuelSession) -> void:
	for _step: int in range(100000):
		if twin.next() != null:
			continue
		if twin.is_match_over():
			return
		if twin.is_learners_turn():
			twin.offer(twin.advise().move)
		else:
			twin.deal_next()


#region The story


func _drive_story() -> void:
	await _press(_door.tile(&"cribbage"))
	var lobby: Lobby = _door.current as Lobby
	_check(_on_screen(lobby.button(&"back")), "every button of the lobby is on screen")
	await _press(lobby.button(&"story"))
	_tale = _door.current as HostDuelStory
	_check(_tale != null, "the lobby opens the story")
	if _tale == null:
		return
	_tale.snow.held_at = SNOW_MOMENT
	_tale.line_shown.connect(_said.append)
	await _until(_tale.balloon.is_waiting)
	await _pause(0.5)
	await _shot("01-intro")
	await _hear_out()
	var twin: DuelSession = DuelSession.new(HostDuelStory.make_setup(STORY_SEED))
	_check(_stage != null and _stage.hosted, "the story opens a table of its own")
	_check(_stage.session.view().shown.is_empty(), "with William's cards face down")
	await _key(KEY_F)
	await _play_deal()
	await _pause(0.4)
	await _shot("02-deal-over")
	_check(_stage.action_texts()[0].ends_with("Continue"), "the way on is the story's")
	await _press(_stage.action_button(&"next"))
	_check(_tale.stage == null, "the table is gone")
	await _until(_tale.balloon.is_waiting)
	await _pause(0.4)
	await _shot("03-between")
	await _hear_out()
	await _pause(0.3)
	await _shot("04-choice")
	await _press(_tale.go_button())
	_stage = _tale.stage
	await _put_away_and_back()
	for _deal: int in range(20):
		await _play_deal()
		if _stage.result_panel != null or not _failures.is_empty():
			break
		await _press(_stage.action_button(&"next"))
		await _hear_out()
		await _press(_tale.go_button())
		_stage = _tale.stage
	if _stage.result_panel == null:
		_check(false, "the match comes to its end")
		return
	await _pause(1.2)
	await _shot("07-result")
	var scores: Array[int] = _stage.session.scores()
	_finish_twin(twin)
	_check(twin.scores() == scores, "the interrupted match ends as the whole one does")
	print(
		(
			"drive: duel outcome route=story scores=%s turns=%d runner=%s"
			% [scores, _turns, "same" if twin.scores() == scores else "different"]
		)
	)
	await _press(_stage.result_panel.first_button())
	await _until(_tale.balloon.is_waiting)
	_check(_said[-1].contains(str(scores[0])), "the ending knows the score: %s" % _said[-1])
	await _pause(0.4)
	await _shot("08-ending")
	await _hear_out()
	_check(_tale.stored.is_empty(), "a finished match does not wait")
	await _pause(0.3)
	await _shot("09-after")
	await _press(_tale.stop_button())
	_check(_door.current is Lobby, "leaving the story comes back to the lobby")


## Esc in the middle of a deal, out to the lobby, and in again.
func _put_away_and_back() -> void:
	await _until(func() -> bool: return _stage.is_waiting())
	await _leave_by_key()
	_check(_tale.stage == null, "Esc puts the board away")
	await _until(_tale.balloon.is_waiting)
	await _pause(0.4)
	await _shot("05-put-away")
	await _hear_out()
	await _press(_tale.stop_button())
	var lobby: Lobby = _door.current as Lobby
	_check(lobby != null and not _door.store.story.is_empty(), "the match waits at the door")
	await _press(lobby.button(&"story"))
	_tale = _door.current as HostDuelStory
	_tale.snow.held_at = SNOW_MOMENT
	_tale.line_shown.connect(_said.append)
	await _until(_tale.balloon.is_waiting)
	await _pause(0.4)
	await _shot("06-resumed")
	await _hear_out()


## Reads on until the story offers a choice or opens a table.
func _hear_out() -> void:
	for _line: int in range(8):
		await _until(
			func() -> bool:
				return (
					_tale.stage != null or _tale.balloon.is_waiting() or _tale.go_button() != null
				)
		)
		if not _tale.balloon.is_waiting() or _tale.stage != null:
			break
		_check(_on_screen(_tale.balloon), "the line is on screen")
		await _pause(0.3)
		await _key(KEY_ENTER)
	_stage = _tale.stage


func _play_deal() -> void:
	while _stage.result_panel == null and _turns < 200 and _failures.is_empty():
		await _until(func() -> bool: return _stage.is_waiting())
		if _stage.balloon.is_waiting():
			await _key(KEY_ENTER)
			await _pause(0.1)
		elif _stage.is_choosing():
			_turns += 1
			await _make(_stage.session.advise().move)
		elif _stage.action_button(&"next") != null:
			return


#endregion


func _on_screen(control: Control) -> bool:
	return get_viewport().get_visible_rect().grow(1.0).encloses(control.get_global_rect())


func _once(key: String) -> bool:
	if _done.has(key):
		return false
	_done[key] = true
	return true
