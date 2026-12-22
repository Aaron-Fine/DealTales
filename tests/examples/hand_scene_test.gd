# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The full-hand scene, played by keyboard from the typed observation.
## Covers POC-P10 and the v0.2 interaction checks of docs/verification.md.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER

var _driver: HandSceneDriver
var _stage: HandStage


func before_test() -> void:
	_driver = HandSceneDriver.new(get_tree())


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await _driver.frames()


func test_the_table_shows_the_facts_of_the_hand() -> void:
	_start(_settings(7, Hearts.Visibility.OPEN))
	await _driver.to_input()
	var prompt: LessonLine = _driver.lines.back()
	assert_str(String(prompt.key)).is_equal(String(LessonLine.PROMPT_PASS))
	assert_str(_stage.hud.line_text()).is_equal(HandText.pass_prompt(prompt.pass_request))
	assert_str(_stage.hud.facts_text()).contains("Seed 7  ·  hands face up")
	assert_str(_stage.hud.score_seed_text).is_empty()
	assert_str(_stage.hud.facts_text()).contains("One hand")
	assert_str(_stage.hud.facts_text()).contains("Pass 3 to the left, to James")
	assert_str(_stage.hud.facts_text()).contains("Hearts not broken yet")
	assert_str(_stage.hud.rules_text()).contains(HeartsRuleText.goal_reminder(1, 13))
	assert_str(_stage.hud.rules_text()).contains("Standard rules.")
	# Nobody is marked as playing before the exchange is done.
	for seat: Hearts.Seat in Hearts.seats():
		assert_str(_stage.hud.plate_text(seat)).not_contains("turn")
		assert_str(_stage.hud.plate_text(seat)).not_contains("playing")
	await _driver.act()
	await _driver.to_input()
	assert_str(_stage.hud.plate_text(LEARNER)).contains("your turn")


func test_the_pass_is_chosen_put_back_and_confirmed_by_keyboard() -> void:
	_start(_settings(7, Hearts.Visibility.OPEN))
	await _driver.to_input()
	var board: HandBoard = _stage.board
	var button: Button = board.get_node("PassButton") as Button
	assert_bool(button.disabled).is_true()
	assert_str(button.text).is_equal("0 of 3 chosen")
	var plan: Array[StringName] = HandSceneDriver.highest(_driver.learner_cards(), 3)
	var held: Array[StringName] = board.hand_card_ids(LEARNER)
	await _driver.pick(plan[0])
	var earlier: String = _stage.session.state_digest()
	await _driver.press(KEY_P)
	var refusal: LessonLine = _driver.lines.back()
	assert_int(refusal.pass_result.reason).is_equal(Hearts.RuleReason.PASS_WRONG_COUNT)
	assert_str(_stage.hud.line_text()).is_equal(HandText.pass_refusal(refusal.pass_result))
	assert_str(_stage.session.state_digest()).is_equal(earlier)
	assert_array(board.selected_ids()).is_equal([plan[0]])
	assert_str(_stage.hud.caption_text()).contains("Chosen to pass")
	await _driver.pick(plan[0])
	assert_array(board.selected_ids()).is_empty()
	await _driver.pick(plan[0])
	await _driver.pick(plan[1])
	# Space chooses as Enter does.
	await _driver.focus(plan[2])
	await _driver.press(KEY_SPACE)
	assert_array(board.selected_ids()).is_equal(plan)
	assert_bool(button.disabled).is_false()
	assert_str(button.text).is_equal("Pass 3 chosen (P)")
	assert_array(board.hand_card_ids(LEARNER)).is_equal(held)
	await _driver.press(KEY_P)
	await _driver.to_phase(HandObservation.Phase.LEARNER_INPUT)
	if _stage.session.observe().trick.is_empty():
		await _driver.act()
		await _driver.to_input()
	var turn: HandObservation = _stage.session.observe()
	_stage.hud.show_view(turn.table)
	var trick: Array[TrickPlay] = turn.trick
	assert_array(trick).is_not_empty()
	var led: String = HeartsRuleText.suit_name(trick[0].card.suit)
	assert_str(_stage.hud.facts_text()).contains(led.capitalize() + " led")
	var high: TrickPlay = HeartsRules.current_winner(trick)
	for play: TrickPlay in trick:
		var face: LessonCardFace = board.card_node(play.card.id).get_layout() as LessonCardFace
		assert_bool(face.winner).is_equal(play == high)
		assert_str(face.tag).is_equal("HIGH" if play == high else "")
	var winning: LessonCardFace = board.card_node(high.card.id).get_layout() as LessonCardFace
	winning.tag = ""
	winning.winner = false
	board.cancel_motion()
	assert_str(winning.tag).is_equal("HIGH")
	assert_bool(winning.winner).is_true()
	var now: Array[StringName] = board.hand_card_ids(LEARNER)
	assert_int(now.size()).is_equal(13 - _stage.session.observe().tricks_settled)
	for card_id: StringName in plan:
		assert_bool(now.has(card_id)).is_false()
	assert_array(board.selected_ids()).is_empty()


func test_every_card_of_the_hand_is_reached_by_keyboard() -> void:
	_start(_settings(7, Hearts.Visibility.OPEN))
	await _driver.to_input()
	var board: HandBoard = _stage.board
	var order: Array[StringName] = board.hand_card_ids(LEARNER)
	await _driver.press(KEY_HOME)
	for index: int in range(order.size()):
		assert_str(String(board.focused_card_id())).is_equal(String(order[index]))
		var node: Card = board.card_node(order[index])
		# The focused card stands highest and is whole on the 720-line screen.
		assert_float(node.position_offset.y).is_equal(HandBoard.RAISE_FOCUS)
		assert_bool((node.get_layout() as LessonCardFace).focus_ring).is_true()
		await _driver.press(KEY_RIGHT)
	await _driver.press(KEY_HOME)
	assert_str(String(board.focused_card_id())).is_equal(String(order[0]))
	await _driver.press(KEY_END)
	assert_str(String(board.focused_card_id())).is_equal(String(order[12]))
	assert_array(board.selected_ids()).is_empty()


func test_an_illegal_card_changes_nothing_and_explains_the_rule() -> void:
	_start(_settings(7, Hearts.Visibility.OPEN))
	await _driver.to_input()
	await _driver.act()
	var refused: int = 0
	while await _driver.to_input() and _driver.phase() == HandObservation.Phase.LEARNER_INPUT:
		var earlier: HandObservation = _stage.session.observe()
		var unchanged: String = _stage.session.state_digest()
		for option: RuleResult in earlier.options:
			if option.allowed or refused >= 3:
				continue
			refused += 1
			var trick: Array[StringName] = _stage.board.trick_card_ids()
			var started: int = _driver.plays_started.size()
			await _driver.pick(option.card.id)
			var later: HandObservation = _stage.session.observe()
			assert_str(_stage.session.state_digest()).is_equal(unchanged)
			assert_int(later.refusal_count).is_equal(earlier.refusal_count + 1)
			assert_int(later.phase).is_equal(HandObservation.Phase.LEARNER_INPUT)
			assert_array(_stage.board.trick_card_ids()).is_equal(trick)
			assert_int(_driver.plays_started.size()).is_equal(started)
			assert_bool(_stage.board.hand_card_ids(LEARNER).has(option.card.id)).is_true()
			await _driver.until(
				func() -> bool: return _stage.hud.line_text().contains("cannot be played")
			)
			assert_str(_stage.hud.line_text()).contains(HeartsRuleText.restriction_text(option))
			assert_str(_stage.hud.caption_text()).is_equal(HeartsRuleText.card_description(option))
			earlier = later
		await _driver.act()
	assert_int(refused).is_equal(3)
	var score: String = _stage.hud.score_text()
	assert_str(score).starts_with("Hand over")
	assert_str(score.split("\n")[LEARNER + 1]).is_equal("You 7")
	assert_str(score).contains("You placed 3rd of 4.")
	assert_str(score).contains(
		"Your 7 points: trick 5 (2), trick 7 (1), trick 10 (2), trick 11 (1), trick 13 (1)."
	)
	await _driver.until(_stage.hud.is_score_ready)
	await _driver.press(KEY_LEFT)
	var focused: Control = get_viewport().gui_get_focus_owner()
	await _driver.press(KEY_V)
	assert_int(_stage.review_panel.index).is_equal(4)
	await _driver.press(KEY_TAB)
	assert_bool(_stage.review_panel.pips[0].has_focus()).is_true()
	await _driver.press(KEY_ENTER)
	assert_int(_stage.review_panel.index).is_equal(0)
	await _driver.press(KEY_END)
	assert_int(_stage.review_panel.index).is_equal(12)
	await _driver.press(KEY_ESCAPE)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(focused)
	await _driver.press(KEY_V)
	await _driver.press(KEY_R)
	assert_bool(_stage.is_overlay_open()).is_false()
	assert_object(_stage.session.review()).is_null()


func test_legal_cards_are_told_apart_without_colour() -> void:
	_start(_settings(7, Hearts.Visibility.OPEN))
	await _driver.to_input()
	await _driver.act()
	await _driver.to_input()
	var observation: HandObservation = _stage.session.observe()
	for option: RuleResult in observation.options:
		var node: Card = _stage.board.card_node(option.card.id)
		var face: LessonCardFace = node.get_layout() as LessonCardFace
		assert_bool(face.dimmed).is_equal(not option.allowed)
		assert_bool(face.highlighted).is_equal(option.allowed)
		assert_bool(node.position_offset.y < 0.0).is_equal(option.allowed)
		assert_str("%s. %s" % [node.accessibility_name, node.accessibility_description]).is_equal(
			HeartsRuleText.card_description(option)
		)


func test_one_press_commits_one_card_at_fast_speed_and_with_skips() -> void:
	var baseline: Array[Tween] = get_tree().get_processed_tweens()
	_start(_settings(9, Hearts.Visibility.CONCEALED))
	_stage.fast = true
	await _driver.to_input()
	await _driver.act()
	var turns: int = 0
	while await _driver.to_input() and _driver.phase() == HandObservation.Phase.LEARNER_INPUT:
		turns += 1
		var held: int = _stage.board.hand_card_ids(LEARNER).size()
		var settled: int = _stage.session.observe().tricks_settled
		var started: int = _driver.plays_started.size()
		var chosen: StringName = HandSceneDriver.lowest(_stage.session.observe().legal_cards)
		await _driver.focus(chosen)
		# The learner's own card is held in the air, so every further press
		# arrives while its play is still being shown.
		_stage.board.move_seconds = ExampleDriver.LONG_FLIGHT
		# A press with a held key. A card is played when the key comes up.
		await _driver.key_down(KEY_ENTER)
		await _driver.key_echo(KEY_ENTER)
		await _driver.key_up(KEY_ENTER)
		assert_int(_driver.phase()).is_equal(HandObservation.Phase.ANIMATING)
		assert_str(String(_stage.board.flying_card_id)).is_equal(String(chosen))
		var committed: String = _stage.session.state_digest()
		# Two more presses, another held key and the skip key, all during
		# that play.
		await _driver.press(KEY_ENTER)
		await _driver.key_down(KEY_ENTER)
		await _driver.key_echo(KEY_ENTER)
		await _driver.key_up(KEY_ENTER)
		await _driver.press(KEY_SPACE)
		await _driver.press(KEY_S)
		await _driver.press(KEY_S)
		assert_int(_driver.phase()).is_equal(HandObservation.Phase.ANIMATING)
		assert_str(String(_stage.board.flying_card_id)).is_equal(String(chosen))
		assert_str(_stage.session.state_digest()).is_equal(committed)
		assert_int(_driver.plays_started.size()).is_equal(started + 1)
		assert_int(_stage.board.hand_card_ids(LEARNER).size()).is_equal(held - 1)
		# The card lands and the other seats play at once.
		_stage.board.move_seconds = 0.0
		_driver.finish_tweens(baseline)
		await _driver.to_input()
		assert_int(_stage.board.hand_card_ids(LEARNER).size()).is_equal(held - 1)
		assert_int(_stage.session.observe().tricks_settled - settled).is_less_equal(1)
		assert_int(_count(_driver.plays_started, chosen)).is_equal(1)
	assert_int(turns).is_equal(13)
	assert_int(_driver.plays_started.size()).is_equal(52)
	assert_int(_stage.session.observe().phase).is_equal(HandObservation.Phase.HAND_RESULT_LINE)


func test_the_turn_after_a_held_play_takes_one_press_for_one_card() -> void:
	var baseline: Array[Tween] = get_tree().get_processed_tweens()
	_start(_settings(9, Hearts.Visibility.OPEN))
	await _driver.to_input()
	await _driver.act()
	await _driver.to_input()
	_stage.board.move_seconds = ExampleDriver.LONG_FLIGHT
	var earlier: int = _driver.plays_started.size()
	await _driver.pick(HandSceneDriver.lowest(_stage.session.observe().legal_cards))
	await _driver.press(KEY_ENTER)
	assert_int(_driver.plays_started.size()).is_equal(earlier + 1)
	_stage.board.move_seconds = 0.0
	_driver.finish_tweens(baseline)
	# The next turn is a turn like any other: one press plays one card.
	await _driver.to_input()
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.LEARNER_INPUT)
	var held: int = _stage.board.hand_card_ids(LEARNER).size()
	var started: int = _driver.plays_started.size()
	var next: StringName = HandSceneDriver.lowest(_stage.session.observe().legal_cards)
	await _driver.pick(next)
	await _driver.to_input()
	assert_int(_stage.board.hand_card_ids(LEARNER).size()).is_equal(held - 1)
	assert_int(_count(_driver.plays_started, next)).is_equal(1)
	assert_bool(_driver.plays_started.size() > started).is_true()


func test_a_match_of_four_hands_holds_on_the_fourth_and_can_be_played_again() -> void:
	var settings: PlaySettings = _settings(3, Hearts.Visibility.CONCEALED)
	settings.length_kind = MatchLength.Kind.FIXED_HANDS
	settings.hand_count = 4
	_start(settings)
	var passes: Array[int] = []
	var first_score: Array[String] = []
	var note: Callable = func(_step_id: int, line: LessonLine) -> void:
		if line.score_board != null and line.score_board.hand_number == 1:
			first_score.append(_stage.hud.score_text())
		if line.key == LessonLine.PROMPT_PASS:
			passes.append(_stage.session.observe().hand_number)
	_stage.lines.line_shown.connect(note)
	var result: MatchResult = await _driver.play_out()
	assert_object(result).is_not_null()
	assert_int(result.hands_played).is_equal(4)
	assert_int(first_score.size()).is_equal(1)
	assert_str(first_score[0]).contains("You are 2nd of 4.")
	assert_array(passes).is_equal([2, 3])
	assert_str(_stage.hud.facts_text()).contains("Hand 4 of 4")
	assert_str(_stage.hud.facts_text()).contains("No pass this hand")
	assert_str(_stage.hud.score_text()).contains("Match over")
	assert_str(_stage.hud.score_text()).contains(HandText.match_result(_last_board()))
	for seat: Hearts.Seat in Hearts.seats():
		assert_str(_stage.hud.score_text().split("\n")[seat + 1]).ends_with(
			str(result.totals[seat])
		)
		assert_str(_stage.hud.score_totals[seat]).is_equal(str(result.totals[seat]))
	# Enter on the last score starts a new match from the same settings.
	await _driver.press(KEY_ENTER)
	await _driver.to_input()
	assert_int(_stage.session.observe().hand_number).is_equal(1)
	assert_bool(_stage.hud.is_score_shown()).is_false()
	assert_int(_driver.results.size()).is_equal(1)


func test_reduced_motion_still_runs_every_step_in_order() -> void:
	_start(_settings(5, Hearts.Visibility.OPEN))
	_stage.reduced_motion = true
	_stage.board.move_seconds = 0.3
	_stage.board.sweep_seconds = 0.3
	var result: MatchResult = await _driver.play_out()
	assert_object(result).is_not_null()
	assert_int(_driver.plays_started.size()).is_equal(52)
	assert_bool(result.hands[0].score.has_shooter).is_true()
	assert_str(_stage.hud.score_text()).contains("William shot the moon")
	assert_str(_stage.hud.score_text()).contains("You tied for 2nd of 4.")
	assert_bool(_stage.board.fx.is_idle()).is_true()


func test_mute_speed_and_motion_keys_change_only_presentation() -> void:
	_start(_settings(7, Hearts.Visibility.OPEN))
	await _driver.to_input()
	var earlier: String = _stage.session.state_digest()
	await _driver.press(KEY_M)
	await _driver.press(KEY_V)
	await _driver.press(KEY_F)
	assert_bool(_stage.muted).is_true()
	assert_bool(_stage.reduced_motion).is_true()
	assert_bool(_stage.fast).is_true()
	assert_bool(_stage.board.fast).is_true()
	assert_str(_stage.session.state_digest()).is_equal(earlier)
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.PASS_INPUT)


func test_a_remark_outlasts_collection_when_the_learner_leads_next() -> void:
	var settings: PlaySettings = _settings(7, Hearts.Visibility.CONCEALED)
	settings.commentary = Commentary.Level.FULL
	_start(settings)
	# Pass the three highest, then play the lowest legal card each time.
	for index: int in range(300):
		if _driver.phase() == HandObservation.Phase.LEARNER_INPUT:
			if _stage.session.observe().tricks_settled == 5:
				break
		await _driver.act()
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.LEARNER_INPUT)
	assert_int(_stage.session.previous_trick().result.winner).is_equal(LEARNER)
	assert_int(_driver.lines[-2].kind).is_equal(LessonLine.Kind.REMARK)
	var bubble: Control = _stage.hud.get_node("RemarkBubble") as Control
	assert_bool(bubble.visible).is_true()
	await get_tree().create_timer(2.5).timeout
	assert_bool(bubble.visible).is_true()
	_stage.set_commentary(Commentary.Level.RULES)
	assert_bool(bubble.visible).is_false()


func _last_board() -> ScoreBoard:
	for index: int in range(_driver.lines.size() - 1, -1, -1):
		if _driver.lines[index].score_board != null:
			return _driver.lines[index].score_board
	return null


func _count(card_ids: Array[StringName], card_id: StringName) -> int:
	return card_ids.count(card_id)


func _settings(seed_value: int, visibility: Hearts.Visibility) -> PlaySettings:
	var settings: PlaySettings = PlaySettings.plain()
	settings.seed_text = str(seed_value)
	settings.visibility = visibility
	return settings


func _start(settings: PlaySettings) -> void:
	_stage = _driver.make(settings)
	add_child(_stage)
	assert_bool(_stage.begin().is_ok()).is_true()
