# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The front door, its lobbies, the file it keeps and the count practice.

const FILE: String = "user://front_door_test.json"

var _door: FrontDoor
var _driver: ExampleDriver


func before_test() -> void:
	_driver = ExampleDriver.new(get_tree())
	_forget()


func after_test() -> void:
	if is_instance_valid(_door):
		_door.free()
	_door = null
	_forget()
	await _driver.frames()


func _forget() -> void:
	for path: String in [FILE, FILE + ".new", FILE + ".old"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _open(store: FrontStore = FrontStore.new("")) -> void:
	_door = FrontDoor.new()
	_door.store = store
	_door.next_seed = 7
	add_child(_door)
	await _driver.frames()


func test_the_door_offers_four_games_and_goes_back_a_step_at_a_time() -> void:
	await _open()
	for key: StringName in [&"hearts", &"cassino", &"cribbage", &"gin"]:
		assert_object(_door.tile(key)).is_not_null()
	_door.tile(&"gin").pressed.emit()
	var lobby: Lobby = _door.current as Lobby
	assert_int(lobby.game).is_equal(Duel.GameId.GIN)
	lobby.button(&"play").pressed.emit()
	var stage: DuelStage = _door.current as DuelStage
	assert_int(stage.setup.rules.game).is_equal(Duel.GameId.GIN)
	assert_int(stage.setup.seed_value).is_equal(7)
	stage.exit_requested.emit()
	assert_bool(_door.current is Lobby).is_true()
	(_door.current as Lobby).back_requested.emit()
	assert_object(_door.current).is_null()
	assert_bool(_door.tile(&"gin").has_focus()).is_true()


## A real key press: one Esc is one step, from the table to its lobby and
## from the lobby to the four games.
func test_one_esc_goes_back_one_step() -> void:
	for key: StringName in [&"cassino", &"cribbage", &"gin"]:
		await _open()
		_door.tile(key).pressed.emit()
		(_door.current as Lobby).button(&"play").pressed.emit()
		await _driver.frames()
		assert_bool(_door.current is DuelStage).is_true()
		await _driver.leave()
		assert_bool(_door.current is Lobby).is_true()
		await _driver.press(KEY_ESCAPE)
		assert_object(_door.current).is_null()
		_door.free()


func test_hearts_opens_the_menu_it_always_had() -> void:
	await _open()
	_door.tile(&"hearts").pressed.emit()
	var menu: MainMenu = _door.current as MainMenu
	assert_object(menu).is_not_null()
	assert_str(menu.button(&"quit").text).is_equal("All games")
	menu.button(&"quit").pressed.emit()
	assert_object(_door.current).is_null()


## Two hands of Hearts: the first is kept with the choices, and another
## visit goes on with the second.
func test_a_hearts_match_goes_on_at_its_next_hand() -> void:
	var store: FrontStore = FrontStore.new(FILE)
	store.hearts.length_kind = MatchLength.Kind.FIXED_HANDS
	store.hearts.hand_count = 2
	store.hearts.values[HeartsSettings.QUEEN_POINTS] = 5
	await _open(store)
	_door.open_hearts()
	var setup: HandSetup = store.hearts.make_setup()
	var runner: HeartsRunner = HeartsRunner.new()
	runner.run(setup)
	var mark: HandBoundary = runner.boundaries[0]
	var menu: MainMenu = _door.current as MainMenu
	menu._keep(mark)
	_door.free()
	await _open(FrontStore.new(FILE))
	assert_str(_door.tile(&"hearts").record_text()).is_equal("A match is waiting")
	assert_int(_door.store.hearts.hand_count).is_equal(2)
	assert_int(_door.store.hearts.values[HeartsSettings.QUEEN_POINTS]).is_equal(5)
	_door.open_hearts()
	menu = _door.current as MainMenu
	assert_bool(menu.button(&"continue").has_focus()).is_true()
	menu.button(&"continue").pressed.emit()
	var stage: HandStage = menu.current as HandStage
	assert_int(stage.session.observe().hand_number).is_equal(2)
	assert_array(stage.session.observe().totals).is_equal(mark.totals)
	assert_int(stage.session.boundary().random_state).is_equal(mark.random_state)
	menu._keep(runner.boundaries[-1])
	assert_object(_door.store.hearts_match).is_null()


func test_a_choice_in_the_lobby_reaches_the_table_and_the_next_visit() -> void:
	await _open(FrontStore.new(FILE))
	_door.open_lobby(Duel.GameId.CRIBBAGE)
	var lobby: Lobby = _door.current as Lobby
	lobby.rows()[0].nudge(1)
	lobby.rows()[1].nudge(1)
	lobby.button(&"play").pressed.emit()
	var stage: DuelStage = _door.current as DuelStage
	assert_int(stage.setup.opponent).is_equal(Duel.Character.WILLIAM)
	assert_int(stage.setup.rules.value(CribbageGame.TARGET)).is_equal(61)
	var again: FrontStore = FrontStore.new(FILE)
	assert_int(again.table(Duel.GameId.CRIBBAGE).opponent).is_equal(Duel.Character.WILLIAM)
	assert_int(again.table(Duel.GameId.CRIBBAGE).rules.value(CribbageGame.TARGET)).is_equal(61)
	assert_int(again.table(Duel.GameId.GIN).opponent).is_equal(Duel.Character.JAMES)


## Left in the second deal, a match goes on from the start of that deal
## with its scores, its dealer and its cards.
func test_a_match_left_in_the_middle_goes_on_from_its_deal() -> void:
	await _open(FrontStore.new(FILE))
	_door.open_table(_door.store.new_match(Duel.GameId.GIN, 7))
	var stage: DuelStage = _door.current as DuelStage
	var player: DuelTablePlayer = DuelTablePlayer.new(stage)
	while player.fault.is_empty() and player.to_turn() and stage.is_choosing():
		player.make(stage.session.advise().move)
	assert_str(player.fault).is_empty()
	player.press_action(&"next")
	player.to_turn()
	var scores: Array[int] = stage.session.scores()
	var hand: String = DuelView.ids(stage.session.view().hand)
	player.make(stage.session.advise().move)
	stage.exit_requested.emit()
	_door.free()
	await _open(FrontStore.new(FILE))
	_door.open_lobby(Duel.GameId.GIN)
	(_door.current as Lobby).button(&"continue").pressed.emit()
	stage = _door.current as DuelStage
	player = DuelTablePlayer.new(stage)
	player.to_turn()
	assert_array(stage.session.scores()).is_equal(scores)
	assert_str(DuelView.ids(stage.session.view().hand)).is_equal(hand)


## Left with a deal counted and the next one not yet dealt, the match keeps
## the points of that deal.
func test_a_match_left_after_a_deal_is_counted_keeps_its_points() -> void:
	for game: Duel.GameId in Duel.games():
		await _open()
		_door.open_table(_door.store.new_match(game, 7))
		var stage: DuelStage = _door.current as DuelStage
		var player: DuelTablePlayer = DuelTablePlayer.new(stage)
		while player.fault.is_empty() and player.to_turn() and stage.is_choosing():
			player.make(stage.session.advise().move)
		assert_str(player.fault).is_empty()
		var scores: Array[int] = stage.session.scores()
		assert_int(scores[0] + scores[1]).is_greater(0)
		stage.exit_requested.emit()
		var later: DuelSetup = _door.store.stored_match(game)
		assert_array(later.mark.scores).is_equal(scores)
		assert_int(later.mark.deal_number).is_equal(2)
		_door.free()


## Leaving a table before its first card must not cost the match on file.
func test_a_match_opened_and_left_at_once_still_waits() -> void:
	await _open()
	var store: FrontStore = _door.store
	var session: DuelSession = DuelSession.new(store.new_match(Duel.GameId.GIN, 7))
	session.next()
	store.keep_match(Duel.GameId.GIN, session.to_resume())
	_door.open_table(store.stored_match(Duel.GameId.GIN))
	(_door.current as DuelStage).exit_requested.emit()
	assert_object(store.stored_match(Duel.GameId.GIN)).is_not_null()


## A new match takes the place of the waiting one, so it is asked twice.
func test_a_new_match_asks_before_it_drops_the_one_that_waits() -> void:
	await _open()
	var store: FrontStore = _door.store
	var session: DuelSession = DuelSession.new(store.new_match(Duel.GameId.GIN, 7))
	session.next()
	store.keep_match(Duel.GameId.GIN, session.to_resume())
	_door.open_lobby(Duel.GameId.GIN)
	var fresh: Button = (_door.current as Lobby).button(&"play")
	fresh.pressed.emit()
	assert_bool(_door.current is Lobby).is_true()
	assert_str(fresh.text).is_equal(Lobby.SURE)
	assert_object(store.stored_match(Duel.GameId.GIN)).is_not_null()
	fresh.pressed.emit()
	assert_bool(_door.current is DuelStage).is_true()


func test_sound_and_motion_are_one_choice_for_every_game() -> void:
	var store: FrontStore = FrontStore.new("")
	store.muted = true
	store.reduced_motion = true
	await _open(store)
	_door.open_hearts()
	var menu: MainMenu = _door.current as MainMenu
	menu.open_normal_hand()
	var table: HandStage = menu.current as HandStage
	assert_bool(table.muted).is_true()
	assert_bool(table.reduced_motion).is_true()
	table.muted = false
	menu.close_current()
	menu.leave_requested.emit()
	assert_bool(store.muted).is_false()
	assert_bool(store.reduced_motion).is_true()


## Dealing the last hand again ends the same match a second time.
func test_a_hearts_match_is_counted_once_however_often_it_ends() -> void:
	await _open()
	_door.open_hearts()
	var menu: MainMenu = _door.current as MainMenu
	menu.open_normal_hand()
	var table: HandStage = menu.current as HandStage
	var setup: HandSetup = PlaySettings.plain().make_setup()
	var result: MatchResult = HeartsRunner.new().run(setup)
	var won: int = 1 if result.winners.has(Hearts.Seat.LEARNER) else 0
	for _time: int in range(2):
		table.match_finished.emit(result)
	assert_int(_door.store.hearts_played).is_equal(1)
	assert_int(_door.store.hearts_won).is_equal(won)
	table.begin()
	table.match_finished.emit(result)
	assert_int(_door.store.hearts_played).is_equal(2)


func test_a_finished_match_is_counted_and_no_longer_waits() -> void:
	var store: FrontStore = FrontStore.new("")
	assert_str(store.record_text(Duel.GameId.CASSINO)).is_equal("Not played yet")
	var session: DuelSession = DuelSession.new(store.new_match(Duel.GameId.CASSINO, 5))
	store.keep_match(Duel.GameId.CASSINO, session.to_resume())
	while not session.is_match_over():
		if session.next() != null:
			continue
		if session.is_learners_turn():
			session.offer(session.advise().move)
		elif session.is_deal_over():
			session.deal_next()
	store.record(session.result())
	var won: int = 1 if session.result().learner_won() else 0
	assert_str(store.record_text(Duel.GameId.CASSINO)).is_equal("Won %d of 1" % won)
	assert_object(store.stored_match(Duel.GameId.CASSINO)).is_null()


func test_save_failure_preserves_file_and_warns_until_retry() -> void:
	await _open(FrontStore.new(FILE))
	var warning: Label = _door.get_node("Games/SaveWarning") as Label
	assert_bool(_door.store.save()).is_true()
	var saved: String = FileAccess.get_file_as_string(FILE)
	# Block the temporary file without changing real permissions or filling the disk.
	assert_int(DirAccess.make_dir_absolute(FILE + ".new")).is_equal(OK)
	_door.store.fast = true
	assert_bool(_door.store.save()).is_false()
	assert_bool(warning.is_visible_in_tree()).is_true()
	assert_str(FileAccess.get_file_as_string(FILE)).is_equal(saved)
	assert_int(DirAccess.remove_absolute(FILE + ".new")).is_equal(OK)
	assert_bool(_door.store.save()).is_true()
	assert_bool(warning.visible).is_false()
	assert_bool(FrontStore.new(FILE).fast).is_true()


func test_motion_and_sound_apply_and_persist_before_leaving_the_door() -> void:
	await _open(FrontStore.new(FILE))
	await _driver.press(KEY_V)
	await _driver.press(KEY_M)
	var saved: FrontStore = FrontStore.new(FILE)
	assert_bool(saved.muted and saved.reduced_motion).is_true()
	for key: StringName in [&"hearts", &"cassino", &"cribbage", &"gin"]:
		assert_bool(_door.tile(key)._still).is_true()
	_door.open_settings()
	var page: TableSettings = _door.current as TableSettings
	page.row(&"motion").nudge(1)
	assert_bool(FrontStore.new(FILE).reduced_motion).is_false()
	assert_bool(_door.tile(&"hearts")._still).is_false()


func test_a_damaged_file_costs_only_its_damaged_part() -> void:
	for text: String in ["", "not json", "[]", '{"schema": 99, "muted": true}', "null"]:
		_write(text)
		var empty: FrontStore = FrontStore.new(FILE)
		assert_bool(empty.muted).is_false()
		assert_str(FileAccess.get_file_as_string(FILE + ".old")).is_equal(text)
		assert_int(empty.table(Duel.GameId.GIN).opponent).is_equal(Duel.Character.JAMES)
	var store: FrontStore = FrontStore.new("")
	store.muted = true
	store.table(Duel.GameId.GIN).opponent = Duel.Character.EMILY
	var data: Dictionary = store.to_data()
	var games: Dictionary = data["games"]
	var gin: Dictionary = games["gin"]
	gin["match"] = {"schema": 1, "game": "gin"}
	gin["played"] = "many"
	gin["lessons"] = [4, "no_such_lesson"]
	games["cassino"] = 12
	data["hearts"] = {"settings": {"bots": 77}, "match": "gone", "played": -3}
	_write(JSON.stringify(data))
	var read: FrontStore = FrontStore.new(FILE)
	assert_bool(read.muted).is_true()
	assert_int(read.table(Duel.GameId.GIN).opponent).is_equal(Duel.Character.EMILY)
	assert_object(read.stored_match(Duel.GameId.GIN)).is_null()
	assert_array(read.lessons(Duel.GameId.GIN)).is_empty()
	assert_str(read.record_text(Duel.GameId.GIN)).is_equal("Not played yet")


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_the_practice_counts_a_right_answer_and_starts_over_on_a_wrong_one() -> void:
	var practice: CountPractice = CountPractice.new()
	practice.seed_value = 3
	practice.reduced_motion = true
	practice.muted = true
	add_child(practice)
	for right: bool in [true, true, false]:
		var worth: int = CribbageCount.of(practice.hand, practice.starter, false).total
		practice.say_more(worth if right else worth + 1)
		practice.press()
		for _step: int in range(40):
			practice._process(1.0)
		assert_bool(practice.is_counting()).is_false()
		assert_str(practice.story_text()).contains(str(worth))
		practice.press()
	assert_int(practice.best_streak).is_equal(2)
	assert_int(practice.streak).is_equal(0)
	practice.free()


func test_whole_numbers_and_marked_text_come_back_as_they_were() -> void:
	var data: Dictionary = {
		"state": -9223372036854775807, "text": "#5", "list": [1, "two", true, {"deep": 0}]
	}
	var text: String = JSON.stringify(WholeNumbers.pack(data))
	assert_that(WholeNumbers.unpack(JSON.parse_string(text))).is_equal(data)


## Cards face down is how the games are played. Face up is a choice.
func test_every_way_into_a_game_starts_with_the_other_cards_hidden() -> void:
	var hidden: Hearts.Visibility = Hearts.Visibility.CONCEALED
	assert_int(HandSetup.new().visibility).is_equal(hidden)
	assert_int(PlaySettings.new().visibility).is_equal(hidden)
	assert_int(PlaySettings.plain().visibility).is_equal(hidden)
	var story: PackedScene = load("res://examples/host/host_hand.tscn")
	var host: HostHandStory = auto_free(story.instantiate())
	add_child(host)
	assert_int(host.visibility).is_equal(hidden)
	for game: Duel.GameId in Duel.games():
		assert_bool(DuelSetup.of(game, 1).face_up).is_false()
