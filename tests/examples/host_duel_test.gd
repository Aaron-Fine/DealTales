# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The cribbage story around a two-player table: a word after every deal,
## a match stored as plain data and gone on with, and an ending that knows
## how it went.

const SCENE_PATH: String = "res://examples/host/host_duel.tscn"
const FILE: String = "user://host_duel_test.json"

var _story: HostDuelStory
var _said: Array[String] = []


func before_test() -> void:
	_said = []


func after_test() -> void:
	if is_instance_valid(_story):
		_story.free()
	_story = null
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
	await get_tree().process_frame


func test_a_match_in_a_story_goes_as_it_does_without_one() -> void:
	await _open({})
	assert_str(_said[0]).contains("last train")
	assert_str(_said[2]).contains("First to 61")
	var twin: DuelSession = DuelSession.new(HostDuelStory.make_setup(24))
	var deals: int = 0
	while deals < 30:
		var table: DuelStage = _story.stage
		assert_bool(table.hosted).is_true()
		# The other hand stays hidden, and the story never shows the seed.
		assert_array(table.session.view().shown).is_empty()
		_play_deal()
		deals += 1
		if table.result_panel != null:
			break
		assert_str(table.action_texts()[0]).contains("Continue")
		var scores: Array[int] = table.session.scores()
		table.press_action(&"next")
		assert_object(_story.stage).is_null()
		assert_int(_story.beat).is_equal(HostDuelStory.Beat.BETWEEN)
		assert_str(str(_story.story_state()["learner_total"])).is_equal(str(scores[0]))
		assert_int(_story.story_state()["told"]).is_equal(deals)
		# Plain data a host could write to a file and read back.
		_story.stored = JSON.parse_string(JSON.stringify(_story.stored))
		await _hear_out()
		await get_tree().process_frame
		assert_bool(is_instance_valid(table)).is_false()
		_story.go_button().pressed.emit()
	assert_int(deals).is_greater(1)
	_finish(twin)
	assert_array(_story.stage.session.scores()).is_equal(twin.scores())
	assert_object(_story.stage.result_panel.leave_button()).is_null()
	var spoken: int = _said.size()
	_story.stage.result_panel.first_button().pressed.emit()
	assert_int(_story.beat).is_equal(HostDuelStory.Beat.ENDING)
	assert_array(_story.result.scores).is_equal(twin.scores())
	assert_bool(_story.stored.is_empty()).is_true()
	await _hear_out()
	assert_str(_said[spoken]).contains(str(twin.scores()[0]))
	assert_int(_story.beat).is_equal(HostDuelStory.Beat.ENDED)
	# Standing alone, it has nowhere to leave to.
	assert_object(_story.stop_button()).is_null()
	for line: String in _said:
		assert_str(line).not_contains("{{")


func test_the_match_is_put_away_in_the_middle_of_a_deal_and_taken_out_again() -> void:
	await _open({})
	var player: DuelTablePlayer = DuelTablePlayer.new(_story.stage)
	player.to_turn()
	var hand: Array[PlayingCard] = _story.stage.session.view().hand.duplicate()
	player.make(_story.stage.session.advise().move)
	_story.stage.exit_requested.emit()
	assert_int(_story.beat).is_equal(HostDuelStory.Beat.PUT_AWAY)
	await _hear_out()
	var kept: Dictionary = JSON.parse_string(JSON.stringify(_story.stored))
	var lessons: Array[StringName] = _story.lessons.duplicate()
	assert_array(lessons).contains([&"cribbage_intro"])
	_story.free()
	_said = []
	# Another evening: the same cards, and no lesson twice.
	await _open(kept)
	assert_str(_said[0]).contains("just as we left it")
	DuelTablePlayer.new(_story.stage).to_turn()
	assert_array(_story.stage.session.view().hand).is_equal(hand)
	assert_int(_count(_story.stage.session.introduced, &"cribbage_intro")).is_equal(1)


func test_going_on_at_once_after_putting_it_away() -> void:
	await _open({})
	DuelTablePlayer.new(_story.stage).to_turn()
	_story.stage.exit_requested.emit()
	await _hear_out()
	_story.go_button().pressed.emit()
	await _hear_out()
	assert_str(_said[-1]).contains("just as we left it")
	assert_object(_story.stage).is_not_null()


func test_data_that_is_damaged_or_not_ours_starts_a_new_match() -> void:
	var other: DuelSetup = DuelSetup.of(Duel.GameId.GIN, 3)
	other.mark = DuelMark.new()
	var no_mark: DuelSetup = HostDuelStory.make_setup(3)
	for data: Dictionary in [
		{"match": "gone"},
		{"told": 2},
		{"match": other.to_data(), "told": 1},
		{"match": no_mark.to_data(), "told": 1},
		{"match": no_mark.to_data(), "told": []},
	]:
		_said = []
		await _open(data)
		assert_str(_said[0]).contains("all over the floor")
		assert_int(_story.stage.setup.seed_value).is_equal(24)
		assert_object(_story.stage.setup.mark).is_null()
		_story.free()


## Every way the story can put it, with nothing left unsaid.
func test_every_line_can_be_said() -> void:
	var words: DialogueResource = load(HostDuelStory.STORY_PATH)
	var state: Dictionary = {
		"target": "61",
		"learner_total": "40",
		"other_total": "30",
		"lead": 10,
		"told": 1,
		"moment": "",
		"learner_deals": true,
		"result": "won",
		"skunk": false,
		"close": false,
	}
	var heard: Dictionary[String, bool] = {}
	for lead: int in [10, 3, 0, -3, -10]:
		for moment: String in ["", "big_hand_learner", "big_hand_self", "empty_hand_self"]:
			for told: int in [1, 2, 3, 4]:
				state["lead"] = lead
				state["moment"] = moment
				state["told"] = told
				state["learner_deals"] = told % 2 == 0
				var lines: Array[String] = await _lines(words, "between", state)
				assert_int(lines.size()).is_equal(3 if told < 4 else 2)
				for line: String in lines:
					heard[line] = true
	# Five standings, three moments, three memories and whose deal it is.
	assert_int(heard.size()).is_equal(13)
	heard.clear()
	for ended: String in ["won", "lost"]:
		for how: Array in [[true, false], [false, true], [false, false]]:
			state["result"] = ended
			state["skunk"] = how[0]
			state["close"] = how[1]
			var lines: Array[String] = await _lines(words, "ending", state)
			assert_int(lines.size()).is_equal(2)
			for line: String in lines:
				heard[line] = true
	assert_int(heard.size()).is_equal(8)


func test_the_cribbage_lobby_opens_it_and_keeps_its_match_apart() -> void:
	var door: FrontDoor = auto_free(FrontDoor.new())
	door.store = FrontStore.new(FILE)
	door.store.muted = true
	door.store.reduced_motion = true
	door.next_seed = 24
	add_child(door)
	door.open_lobby(Duel.GameId.GIN)
	assert_object((door.current as Lobby).button(&"story")).is_null()
	door.open_lobby(Duel.GameId.CRIBBAGE)
	(door.current as Lobby).button(&"story").pressed.emit()
	_story = door.current as HostDuelStory
	await _settle_story()
	DuelTablePlayer.new(_story.stage).to_turn()
	_story.stage.exit_requested.emit()
	await _hear_out()
	_story.stop_button().pressed.emit()
	assert_bool(door.current is Lobby).is_true()
	assert_object(door.store.stored_match(Duel.GameId.CRIBBAGE)).is_null()
	assert_str(door.store.record_text(Duel.GameId.CRIBBAGE)).is_equal("Not played yet")
	assert_array(door.store.lessons(Duel.GameId.CRIBBAGE)).contains([&"cribbage_intro"])
	# Another visit finds it in the file.
	door.store = FrontStore.new(FILE)
	assert_bool(door.store.story.is_empty()).is_false()
	door.open_lobby(Duel.GameId.CRIBBAGE)
	(door.current as Lobby).button(&"story").pressed.emit()
	_story = door.current as HostDuelStory
	await _until(_story.balloon.is_waiting)
	assert_str(_story.balloon.line_text()).contains("just as we left it")
	_story = null


func _open(stored: Dictionary) -> void:
	_story = (load(SCENE_PATH) as PackedScene).instantiate() as HostDuelStory
	_story.match_seed = 24
	_story.muted = true
	_story.reduced_motion = true
	_story.stored = stored
	_story.line_shown.connect(_said.append)
	add_child(_story)
	await _settle_story()


func _settle_story() -> void:
	await _hear_out()
	assert_object(_story.stage).is_not_null()


## Reads on until there is a choice or a table.
func _hear_out() -> void:
	for _line: int in range(12):
		var settled: Callable = func() -> bool:
			return _story.stage != null or _story.go_button() != null or _story.balloon.is_waiting()
		await _until(settled)
		if _story.stage != null or not _story.balloon.is_waiting():
			return
		_story.balloon.clear()
		_story.balloon.advance_requested.emit()
	fail("the story never stopped talking")


func _until(met: Callable) -> void:
	for _frame: int in range(300):
		if met.call():
			return
		await get_tree().process_frame
	fail("the story came to a halt")


func _play_deal() -> void:
	var player: DuelTablePlayer = DuelTablePlayer.new(_story.stage)
	for _turn: int in range(60):
		player.to_turn()
		if not _story.stage.is_choosing() or not player.fault.is_empty():
			break
		player.make(_story.stage.session.advise().move)
	assert_str(player.fault).is_empty()


func _finish(twin: DuelSession) -> void:
	for _step: int in range(20000):
		if twin.next() != null:
			continue
		if twin.is_match_over():
			return
		if twin.is_learners_turn():
			twin.offer(twin.advise().move)
		else:
			twin.deal_next()


func _lines(words: DialogueResource, cue: String, state: Dictionary) -> Array[String]:
	var found: Array[String] = []
	var line: DialogueLine = await DialogueManager.get_next_dialogue_line(words, cue, [state])
	while line != null:
		found.append(line.text)
		line = await DialogueManager.get_next_dialogue_line(words, line.next_id, [state])
	return found


func _count(keys: Array[StringName], key: StringName) -> int:
	return keys.count(key)
