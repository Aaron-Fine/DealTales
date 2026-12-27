# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Esc pauses a table before it leaves, and R asks before it takes back
## what the learner has played.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER

var _table: Node
var _driver: HandSceneDriver
var _left: int = 0


func before_test() -> void:
	_driver = HandSceneDriver.new(get_tree())
	_left = 0


func after_test() -> void:
	if is_instance_valid(_table):
		_table.free()
	_table = null
	await _driver.frames()


func _count_leaving() -> void:
	_left += 1


func _open_duel(game: Duel.GameId) -> DuelStage:
	var setup: DuelSetup = DuelSetup.of(game, 23)
	setup.commentary = Commentary.Level.OFF
	var stage: DuelStage = DuelTables.make(setup)
	stage.muted = true
	stage.reduced_motion = true
	stage.leave_note = DuelTables.kept_note.bind(stage)
	stage.exit_requested.connect(_count_leaving)
	_table = stage
	add_child(stage)
	DuelTablePlayer.new(stage).to_turn()
	return stage


func _open_hand() -> HandStage:
	var stage: HandStage = _driver.make()
	stage.exit_requested.connect(_count_leaving)
	_table = stage
	add_child(stage)
	stage.begin(
		TeachingTestSupport.setup(
			11, Hearts.Visibility.CONCEALED, Commentary.Level.OFF, MatchLength.one_hand()
		)
	)
	return stage


func test_esc_pauses_a_two_player_table_and_leaves_only_when_told() -> void:
	var stage: DuelStage = _open_duel(Duel.GameId.CASSINO)
	await _driver.press(KEY_ESCAPE)
	assert_object(stage.covers.pause_menu).is_not_null()
	assert_int(_left).is_equal(0)
	assert_str(stage.covers.pause_menu.note_text()).contains("from the start of this deal")
	# No key plays or deals under it.
	var held: Array[PlayingCard] = stage.session.view().hand.duplicate()
	for keycode: Key in [KEY_1, KEY_A, KEY_R, KEY_F, KEY_RIGHT, KEY_LEFT]:
		await _driver.press(keycode)
	assert_array(stage.session.view().hand).is_equal(held)
	assert_object(stage.covers.pause_menu).is_not_null()
	assert_bool(stage.covers.pause_menu.button(PauseMenu.RESUME).has_focus()).is_true()
	await _driver.press(KEY_ENTER)
	assert_bool(stage.is_paused()).is_false()
	assert_bool(stage.is_choosing()).is_true()
	await _driver.leave()
	assert_int(_left).is_equal(1)


func test_a_page_opened_from_the_pause_leads_back_to_it() -> void:
	var stage: DuelStage = _open_duel(Duel.GameId.GIN)
	for keycode: Key in [KEY_H, KEY_O]:
		await _driver.press(KEY_ESCAPE)
		await _driver.press(keycode)
		assert_object(stage.covers.pause_menu).is_null()
		assert_bool(stage.is_paused()).is_true()
		await _driver.press(KEY_ESCAPE)
		assert_object(stage.covers.pause_menu).is_not_null()
		await _driver.press(KEY_ESCAPE)
		assert_bool(stage.is_paused()).is_false()
	# Opened from the table, the same page leads back to the table.
	await _driver.press(KEY_H)
	await _driver.press(KEY_ESCAPE)
	assert_bool(stage.is_paused()).is_false()


func test_r_asks_only_once_something_would_be_lost() -> void:
	var stage: DuelStage = _open_duel(Duel.GameId.CASSINO)
	var player: DuelTablePlayer = DuelTablePlayer.new(stage)
	var dealt: Array[PlayingCard] = stage.session.view().hand.duplicate()
	await _driver.press(KEY_R)
	assert_object(stage.covers.pause_menu).is_null()
	player.to_turn()
	player.make(stage.session.advise().move)
	player.to_turn()
	var held: Array[PlayingCard] = stage.session.view().hand.duplicate()
	assert_int(held.size()).is_less(dealt.size())
	await _driver.press(KEY_R)
	assert_str(stage.covers.pause_menu.title_text()).is_equal("Deal again?")
	await _driver.press(KEY_ENTER)
	assert_object(stage.covers.pause_menu).is_null()
	assert_array(stage.session.view().hand).is_equal(held)
	await _driver.deal_again()
	player.to_turn()
	assert_array(_ids(stage.session.view().hand)).is_equal(_ids(dealt))
	# The new deal is untouched again.
	await _driver.press(KEY_R)
	assert_object(stage.covers.pause_menu).is_null()


func test_a_finished_match_is_left_at_once() -> void:
	var stage: DuelStage = _open_duel(Duel.GameId.CASSINO)
	var player: DuelTablePlayer = DuelTablePlayer.new(stage)
	var guard: int = 0
	while stage.result_panel == null and guard < 900:
		guard += 1
		player.to_turn()
		if stage.is_choosing():
			player.make(stage.session.advise().move)
		elif stage.action_button(&"next") != null:
			player.press_action(&"next")
	assert_object(stage.result_panel).is_not_null()
	await _driver.press(KEY_ESCAPE)
	assert_object(stage.covers.pause_menu).is_null()
	assert_int(_left).is_equal(1)


func test_a_paused_hearts_hand_stands_still_and_goes_on() -> void:
	var stage: HandStage = _open_hand()
	assert_bool(await _driver.to_phase(HandObservation.Phase.PASS_INPUT)).is_true()
	stage.board.sweep_seconds = 0.4
	for card_id: StringName in HandSceneDriver.highest(_driver.learner_cards(), 3):
		await _driver.pick(card_id)
	# Pause before a slow display can finish the half-second exchange.
	await _driver.press_in_frame([KEY_P, KEY_ESCAPE])
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.PASS_ANIMATING)
	assert_object(stage.pause_menu).is_not_null()
	await get_tree().create_timer(0.9).timeout
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.PASS_ANIMATING)
	# The settings opened from here keep it still, and lead back.
	await _driver.press(KEY_O)
	assert_object(stage.settings_page).is_not_null()
	await get_tree().create_timer(0.6).timeout
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.PASS_ANIMATING)
	await _driver.press(KEY_ESCAPE)
	assert_object(stage.pause_menu).is_not_null()
	await _driver.press(KEY_ESCAPE)
	assert_bool(stage.is_overlay_open()).is_false()
	assert_bool(await _driver.to_phase(HandObservation.Phase.LEARNER_INPUT)).is_true()
	assert_str(String(stage.board.focused_card_id())).is_not_empty()


func test_hearts_asks_before_it_deals_a_begun_hand_again() -> void:
	var stage: HandStage = _open_hand()
	assert_bool(await _driver.to_phase(HandObservation.Phase.PASS_INPUT)).is_true()
	await _driver.press(KEY_R)
	assert_object(stage.pause_menu).is_null()
	assert_bool(await _driver.to_phase(HandObservation.Phase.PASS_INPUT)).is_true()
	await _driver.act()
	assert_bool(await _driver.to_phase(HandObservation.Phase.LEARNER_INPUT)).is_true()
	await _driver.press(KEY_R)
	assert_object(stage.pause_menu).is_not_null()
	await _driver.press(KEY_ESCAPE)
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.LEARNER_INPUT)
	await _driver.deal_again()
	assert_bool(await _driver.to_phase(HandObservation.Phase.PASS_INPUT)).is_true()
	assert_int(stage.board.hand_card_ids(LEARNER).size()).is_equal(13)
	await _driver.leave()
	assert_int(_left).is_equal(1)


func _ids(cards: Array[PlayingCard]) -> Array[String]:
	var found: Array[String] = []
	for card: PlayingCard in cards:
		found.append(String(card.id))
	found.sort()
	return found
