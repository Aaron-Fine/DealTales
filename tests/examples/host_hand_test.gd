# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## I02 on the rendered tree: a host story with a whole hand between two
## beats. The story chooses its line from the cues of the hand, keeps the
## snapshot as plain data, frees the table and resumes the match from the
## data on a new one.

const SCENE_PATH: String = "res://examples/host/host_hand.tscn"
const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER
## A bot takes the queen in both hands when the learner plays the
## stand-in's cards, and the learner takes it in hand one by playing the
## highest card every time.
const BOTS_TAKE_BOTH: int = 15

var _driver: HandSceneDriver
var _story: HostHandStory
var _said: Array[String] = []


func before_test() -> void:
	_driver = HandSceneDriver.new(get_tree())
	_said = []


func after_test() -> void:
	if is_instance_valid(_story):
		_story.free()
	_story = null
	await _driver.frames()


func test_i02_a_hand_between_two_beats_is_stored_and_resumed() -> void:
	var seed_value: int = _seed_where_a_bot_takes_the_queen()
	var whole: MatchResult = _headless(seed_value)
	var todo: Array[HandAction] = StandoutScript.learner_actions(whole)
	await _open(seed_value)
	assert_int(_story.beat).is_equal(HostHandStory.Beat.HAND)
	assert_int(_story.hands_started).is_equal(1)
	assert_bool(_story.stage.hosted).is_true()
	assert_int(_story.stage.commentary()).is_equal(Commentary.Level.FULL)
	_driver.todo = todo
	var first: HandStage = _story.stage
	assert_bool(await _driver.play_to_score()).is_true()
	assert_bool(_objective_lines() > 0).is_true()
	# Nothing is stored until the learner has answered the score.
	assert_bool(_story.stored.is_empty()).is_true()
	await _driver.answer_score()
	# The table is gone and the snapshot is plain data in the host's hands.
	assert_object(_story.stage).is_null()
	# Gone means freed, not set aside: a table out of the tree but alive
	# would still hold its session and its cards.
	await _driver.frames(3)
	assert_bool(is_instance_valid(first)).is_false()
	assert_array(get_tree().root.find_children("*", "Card", true, false)).is_empty()
	assert_int(_story.beat).is_equal(HostHandStory.Beat.BETWEEN)
	var copied: Dictionary = str_to_var(var_to_str(_story.stored))
	var mark: HandBoundary = HandBoundary.from_data(copied)
	assert_array(mark.problems).is_empty()
	assert_int(mark.hands_played).is_equal(1)
	assert_int(mark.next_hand_number).is_equal(2)
	assert_bool(mark.match_over).is_false()
	assert_array(mark.introduced_concepts).contains([LessonLine.CONCEPT_OBJECTIVE])
	# The beat is chosen from the cue: who took the queen in hand 1.
	var queen: NarrativeCue = whole.cues_of(NarrativeCue.QUEEN_TAKEN)[0]
	var state: Dictionary = _story.story_state()
	assert_str(str(state["queen_taker"])).is_equal(String(Hearts.seat_key(queen.recipient)))
	assert_bool(state["queen_fresh"]).is_true()
	assert_int(_story.biscuits).is_equal(1)
	assert_bool(await _driver.until(func() -> bool: return _said.size() == 3)).is_true()
	assert_str(_said[2]).contains(HandText.seat_name(queen.recipient))
	assert_str(_said[2]).contains("biscuit")
	assert_str(_said[2]).contains(HeartsRuleText.points_text(mark.totals[LEARNER]))
	# On to the choice, and from the stored data to a second table.
	await _driver.press(KEY_ENTER)
	await _driver.press(KEY_ENTER)
	assert_bool(await _driver.until(_story.is_choice_shown)).is_true()
	await _driver.press(KEY_ENTER)
	assert_bool(await _driver.until(func() -> bool: return _said.size() == 5)).is_true()
	await _driver.press(KEY_ENTER)
	var shown: int = _driver.lines.size()
	assert_bool(await _driver.until(func() -> bool: return _story.stage != null)).is_true()
	assert_int(_story.hands_started).is_equal(2)
	assert_int(_story.stage.setup.first_hand_number).is_equal(2)
	assert_array(_story.stage.setup.starting_totals).is_equal(mark.starting_totals)
	assert_bool(await _driver.play_to_score()).is_true()
	# What the learner was taught came along: the aim is not said again.
	for line: LessonLine in _driver.lines.slice(shown):
		assert_str(String(line.key)).is_not_equal(String(LessonLine.INTRO_OBJECTIVE))
	await _driver.answer_score()
	# The rest of the match went as the uninterrupted one does.
	assert_object(_story.result).is_not_null()
	assert_array(_story.result.totals).is_equal(whole.totals)
	assert_array(_story.result.winners).is_equal(whole.winners)
	assert_str(_story.result.hands[0].fingerprint()).is_equal(whole.hands[1].fingerprint())
	assert_object(_story.stage).is_null()
	assert_int(_story.beat).is_equal(HostHandStory.Beat.ENDING)
	assert_bool(HandBoundary.from_data(_story.stored).match_over).is_true()
	assert_bool(await _driver.until(func() -> bool: return _said.size() == 6)).is_true()
	assert_str(_said[5]).contains(HeartsRuleText.points_text(whole.totals[LEARNER]))
	await _driver.press(KEY_ENTER)
	(
		assert_bool(
			await _driver.until(func() -> bool: return _story.beat == HostHandStory.Beat.ENDED)
		)
		. is_true()
	)
	# A match that is over is not resumed.
	_story.resume_match()
	assert_object(_story.stage).is_null()


func test_a_hand_played_again_earns_no_second_biscuit() -> void:
	var seed_value: int = _seed_where_a_bot_takes_the_queen()
	var whole: MatchResult = _headless(seed_value)
	await _open(seed_value)
	_driver.todo = StandoutScript.learner_actions(whole)
	assert_bool(await _driver.play_to_score()).is_true()
	assert_int(_story.biscuits).is_equal(1)
	# R deals the same hand again. The cue comes again and is not fresh.
	await _driver.deal_again()
	_driver.todo = StandoutScript.learner_actions(whole)
	assert_bool(await _driver.play_to_score()).is_true()
	assert_int(_story.biscuits).is_equal(1)
	await _driver.answer_score()
	var state: Dictionary = _story.story_state()
	# The story still tells what happened. It rewards it once.
	var queen: NarrativeCue = whole.cues_of(NarrativeCue.QUEEN_TAKEN)[0]
	assert_str(str(state["queen_taker"])).is_equal(String(Hearts.seat_key(queen.recipient)))
	assert_int(state["biscuits"]).is_equal(1)


func test_leaving_at_the_table_or_at_the_choice_ends_the_story_cleanly() -> void:
	await _open(3)
	var table: HandStage = _story.stage
	assert_bool(await _driver.to_input()).is_true()
	await _driver.leave()
	assert_object(_story.stage).is_null()
	assert_int(_story.beat).is_equal(HostHandStory.Beat.ENDED)
	await _driver.frames(3)
	assert_bool(is_instance_valid(table)).is_false()
	assert_bool(_story.stored.is_empty()).is_true()
	# Nothing answers a key once the story has ended.
	await _driver.press(KEY_ENTER)
	assert_object(_story.stage).is_null()


## V14 of the v0.3 review: the other way out, the button at the choice,
## pressed as a person presses it after a whole hand.
func test_the_leave_button_at_the_choice_ends_the_story_with_the_match_stored() -> void:
	var whole: MatchResult = _headless(BOTS_TAKE_BOTH)
	await _open(BOTS_TAKE_BOTH)
	var table: HandStage = _story.stage
	_driver.todo = StandoutScript.learner_actions(whole)
	assert_bool(await _driver.play_to_score()).is_true()
	await _driver.answer_score()
	await _to_choice()
	await _driver.frames(3)
	assert_bool(is_instance_valid(table)).is_false()
	var next: Button = _story.find_child("NextHand", true, false) as Button
	var leave: Button = _story.find_child("LeaveTable", true, false) as Button
	assert_bool(next.has_focus()).is_true()
	await _driver.press(KEY_RIGHT)
	assert_bool(leave.has_focus()).is_true()
	var ended: Array[bool] = []
	_story.story_ended.connect(func() -> void: ended.append(true))
	await _driver.press(KEY_ENTER)
	assert_int(ended.size()).is_equal(1)
	assert_int(_story.beat).is_equal(HostHandStory.Beat.ENDED)
	assert_bool(_story.is_choice_shown()).is_false()
	assert_object(_story.stage).is_null()
	assert_int(_story.hands_started).is_equal(1)
	# The host keeps what it stored: leaving is not losing the match.
	var kept: HandBoundary = HandBoundary.from_data(_story.stored)
	assert_object(kept).is_not_null()
	assert_int(kept.next_hand_number).is_equal(2)
	# Nothing answers a key once the story has ended, and no table opens.
	await _driver.press(KEY_ENTER)
	await _driver.frames(3)
	assert_object(_story.stage).is_null()
	assert_int(ended.size()).is_equal(1)


func test_a_snapshot_that_cannot_be_read_starts_nothing() -> void:
	await _open(3)
	_story.stage.session.close()
	_story.remove_child(_story.stage)
	_story.stage.free()
	_story.stage = null
	_story.stored = {"schema": 99}
	_story.resume_match()
	assert_object(_story.stage).is_null()
	assert_str(_story.refusal).is_equal("the stored match cannot be read")
	assert_int(_story.hands_started).is_equal(1)


func _headless(seed_value: int) -> MatchResult:
	return StandoutScript.headless(HostHandStory.make_setup(seed_value, OPEN))


## The first seed whose first hand ends with the queen of spades in a
## bot's tricks without triggering the separate moon dialogue.
func _seed_where_a_bot_takes_the_queen() -> int:
	for seed_value: int in range(1, 60):
		var played: MatchResult = _headless(seed_value)
		if played.has_cue(NarrativeCue.MOON_SHOT):
			continue
		var cues: Array[NarrativeCue] = played.cues_of(NarrativeCue.QUEEN_TAKEN)
		if cues.size() == 2 and not Hearts.is_learner(cues[0].recipient):
			return seed_value
	fail("no seed under 60 gives a bot the queen in the first hand")
	return 1


## Adds the story and reads its opening lines until the table is up.
func _open(seed_value: int) -> void:
	var packed: PackedScene = load(SCENE_PATH)
	_story = packed.instantiate() as HostHandStory
	_story.match_seed = seed_value
	_story.reduced_motion = true
	_story.muted = true
	_story.line_shown.connect(_said.append)
	_story.hand_started.connect(_driver.adopt)
	add_child(_story)
	_story.balloon.min_read_seconds = 0.0
	assert_bool(await _driver.until(func() -> bool: return _said.size() == 1)).is_true()
	await _driver.press(KEY_ENTER)
	assert_bool(await _driver.until(func() -> bool: return _said.size() == 2)).is_true()
	await _driver.press(KEY_ENTER)
	assert_bool(await _driver.until(func() -> bool: return _story.stage != null)).is_true()


func _objective_lines() -> int:
	var count: int = 0
	for line: LessonLine in _driver.lines:
		count += 1 if line.key == LessonLine.INTRO_OBJECTIVE else 0
	return count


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
	await _driver.leave()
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
	await _driver.deal_again()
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


## V4: a snapshot that reads back but may not be resumed opens no table.
func test_a_snapshot_that_may_not_be_resumed_opens_no_table() -> void:
	var whole: MatchResult = _headless(BOTS_TAKE_BOTH)
	await _open(BOTS_TAKE_BOTH)
	_driver.todo = StandoutScript.learner_actions(whole)
	assert_bool(await _driver.play_to_score()).is_true()
	await _driver.answer_score()
	_story.stored["resumable"] = false
	assert_array(HandBoundary.from_data(_story.stored).problems).is_empty()
	var opened: Array[HandStage] = []
	_story.hand_started.connect(opened.append)
	_story.resume_match()
	await _driver.frames()
	assert_object(_story.stage).is_null()
	assert_str(_story.refusal).is_not_empty()
	assert_int(_story.hands_started).is_equal(1)
	assert_array(opened).is_empty()
	assert_int(_story.beat).is_not_equal(HostHandStory.Beat.HAND)


## V5: "Play the next hand" on data that cannot be read, pressed as a
## person presses it. The story says so and still offers the way out.
func test_the_choice_to_play_on_with_unreadable_data_leaves_a_way_out() -> void:
	for broken: Dictionary in [{"schema": 99}, {}]:
		var whole: MatchResult = _headless(BOTS_TAKE_BOTH)
		_said = []
		await _open(BOTS_TAKE_BOTH)
		_driver.todo = StandoutScript.learner_actions(whole)
		assert_bool(await _driver.play_to_score()).is_true()
		await _driver.answer_score()
		await _to_choice()
		_story.stored = broken
		var said: int = _said.size()
		await _driver.press(KEY_ENTER)
		assert_bool(await _driver.until(func() -> bool: return _said.size() > said)).is_true()
		# The host does not pretend the sheet is as it was left.
		assert_str(_said.back()).not_contains("just as we left it")
		assert_str(_story.refusal).is_not_empty()
		await _driver.press(KEY_ENTER)
		assert_bool(await _driver.until(_story.is_choice_shown)).is_true()
		assert_object(_story.stage).is_null()
		assert_int(_story.hands_started).is_equal(1)
		var next: Button = _story.find_child("NextHand", true, false) as Button
		var leave: Button = _story.find_child("LeaveTable", true, false) as Button
		assert_bool(next.disabled).is_true()
		assert_bool(leave.has_focus()).is_true()
		await _driver.press(KEY_ENTER)
		assert_int(_story.beat).is_equal(HostHandStory.Beat.ENDED)
		_story.free()
		await _driver.frames()


## V7, I02: a second match on the same host starts from nothing.
func test_a_new_match_on_the_same_host_keeps_nothing_of_the_last() -> void:
	var whole: MatchResult = _headless(BOTS_TAKE_BOTH)
	await _open(BOTS_TAKE_BOTH)
	_driver.todo = StandoutScript.learner_actions(whole)
	assert_bool(await _driver.play_to_score()).is_true()
	await _driver.answer_score()
	assert_int(_story.biscuits).is_equal(1)
	assert_bool(_story.stored.is_empty()).is_false()
	assert_str(str(_story.story_state()["queen_taker"])).is_not_empty()
	await _to_choice()
	await _driver.press(KEY_RIGHT)
	await _driver.press(KEY_ENTER)
	assert_int(_story.beat).is_equal(HostHandStory.Beat.ENDED)
	_story.start_match()
	assert_object(_story.stage).is_not_null()
	assert_bool(_story.stored.is_empty()).is_true()
	assert_object(_story.result).is_null()
	assert_int(_story.biscuits).is_equal(0)
	assert_str(_story.refusal).is_empty()
	assert_str(str(_story.story_state()["queen_taker"])).is_empty()
	assert_int(_story.story_state()["biscuits"]).is_equal(0)
	assert_int(_story.stage.setup.first_hand_number).is_equal(1)
	# The same hand of the new match earns its biscuit: nothing was paid yet.
	_driver.todo = StandoutScript.learner_actions(whole)
	assert_bool(await _driver.play_to_score()).is_true()
	assert_int(_story.biscuits).is_equal(1)
	await _driver.answer_score()
	assert_int(HandBoundary.from_data(_story.stored).next_hand_number).is_equal(2)


## Reads the host's lines after a hand until the choice is offered.
func _to_choice() -> void:
	var guard: int = 0
	while guard < 6 and not _story.is_choice_shown():
		guard += 1
		await _driver.press(KEY_ENTER)
		await _driver.frames(4)
	assert_bool(_story.is_choice_shown()).is_true()


## V13: the rain is drawn from its time alone, and a capture can hold it.
func test_the_rain_can_be_held_still_for_a_capture() -> void:
	var packed: PackedScene = load(SCENE_PATH)
	_story = packed.instantiate() as HostHandStory
	_story.muted = true
	_story.rain.held_at = 2.0
	add_child(_story)
	var drops: Node2D = _story.rain.get_child(0) as Node2D
	assert_float(drops.get("time")).is_equal(2.0)
	assert_bool(_story.rain.is_processing()).is_true()
	await _driver.seconds(0.2)
	assert_float(drops.get("time")).is_equal(2.0)
	_story.rain.held_at = -1.0
	await _driver.seconds(0.2)
	assert_float(drops.get("time")).is_greater(2.0)
