# SPDX-License-Identifier: MPL-2.0
extends "res://tests/examples/host_hand_base.gd"


## V1 of the v0.3 review: the stored snapshot is hand one's while hand two
## is left unfinished, so its cue ledger does not know what hand two paid.
## The host does: a biscuit it has handed out is not handed out again.
func test_a_hand_left_and_resumed_again_earns_no_second_biscuit() -> void:
	var whole: MatchResult = _headless(BOTS_TAKE_BOTH)
	assert_bool(Hearts.is_learner(whole.cues_of(NarrativeCue.QUEEN_TAKEN)[1].recipient)).is_false()
	await _open(BOTS_TAKE_BOTH)
	_driver.todo = StandoutScript.learner_actions(whole)
	assert_bool(await _driver.play_to_score()).is_true()
	await _driver.answer_score()
	assert_int(_story.biscuits).is_equal(1)
	await _to_choice()
	await _driver.press(KEY_ENTER)
	assert_bool(await _driver.until(func() -> bool: return _said.size() == 5)).is_true()
	await _driver.press(KEY_ENTER)
	assert_bool(await _driver.until(func() -> bool: return _story.stage != null)).is_true()
	var second: Array[HandAction] = _driver.todo.duplicate()
	assert_bool(await _driver.play_to_score()).is_true()
	assert_int(_story.biscuits).is_equal(2)
	# Esc at the score: hand two was never added to the match.
	await _driver.press(KEY_ESCAPE)
	assert_object(_story.stage).is_null()
	assert_int(HandBoundary.from_data(_story.stored).next_hand_number).is_equal(2)
	_story.resume_match()
	assert_object(_story.stage).is_not_null()
	_driver.todo = second
	assert_bool(await _driver.play_to_score()).is_true()
	assert_int(_story.biscuits).is_equal(2)


## V6: a reward is owed to the cue, not to its kind. The learner takes the
## queen, deals the hand again and a bot takes it in another trick: that
## cue is new, the biscuit is given and the line that promises it is true.
func test_a_redeal_in_which_a_bot_takes_the_queen_instead_earns_its_biscuit() -> void:
	var whole: MatchResult = _headless(BOTS_TAKE_BOTH)
	await _open(BOTS_TAKE_BOTH)
	var queens: Array[NarrativeCue] = []
	var note: Callable = func(beat: CueBeat) -> void:
		for cue: NarrativeCue in beat.cues:
			if cue.kind == NarrativeCue.QUEEN_TAKEN:
				queens.append(cue)
	_story.stage.session.cues_released.connect(note)
	# The learner plays the highest card every time and is caught.
	var guard: int = 0
	while guard < 60 and await _driver.to_input():
		guard += 1
		if _driver.phase() == HandObservation.Phase.HAND_RESULT_LINE:
			break
		if _driver.phase() == HandObservation.Phase.LEARNER_INPUT:
			var legal: Array[PlayingCard] = _story.stage.session.observe().legal_cards
			await _driver.pick(HandSceneDriver.highest(legal, 1)[0])
		else:
			await _driver.act()
	assert_int(queens.size()).is_equal(1)
	assert_bool(Hearts.is_learner(queens[0].recipient)).is_true()
	assert_int(_story.biscuits).is_equal(0)
	await _driver.press(KEY_R)
	_driver.todo = StandoutScript.learner_actions(whole)
	assert_bool(await _driver.play_to_score()).is_true()
	assert_int(queens.size()).is_equal(2)
	assert_bool(Hearts.is_learner(queens[1].recipient)).is_false()
	assert_str(String(queens[1].id)).is_not_equal(String(queens[0].id))
	assert_int(_story.biscuits).is_equal(1)
	await _driver.answer_score()
	assert_bool(_story.story_state()["queen_fresh"]).is_true()
	assert_bool(await _driver.until(func() -> bool: return _said.size() == 3)).is_true()
	assert_str(_said[2]).contains("Have a biscuit")
	assert_int(_story.story_state()["biscuits"]).is_equal(1)
