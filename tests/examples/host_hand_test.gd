# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## I02 on the rendered tree: a host story with a whole hand between two
## beats. The story chooses its line from the cues of the hand, keeps the
## snapshot as plain data, frees the table and resumes the match from the
## data on a new one.

const SCENE_PATH: String = "res://examples/host/host_hand.tscn"
const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER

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
	assert_bool(is_instance_valid(first) and first.is_inside_tree()).is_false()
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
	await _driver.press(KEY_R)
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
	await _driver.press(KEY_ESCAPE)
	assert_object(_story.stage).is_null()
	assert_int(_story.beat).is_equal(HostHandStory.Beat.ENDED)
	await _driver.frames(3)
	assert_bool(is_instance_valid(table)).is_false()
	assert_bool(_story.stored.is_empty()).is_true()
	# Nothing answers a key once the story has ended.
	await _driver.press(KEY_ENTER)
	assert_object(_story.stage).is_null()


func test_a_snapshot_that_cannot_be_read_starts_nothing() -> void:
	await _open(3)
	_story.stage.session.close()
	_story.remove_child(_story.stage)
	_story.stage.free()
	_story.stage = null
	_story.stored = {"schema": 99}
	_story.resume_match()
	assert_object(_story.stage).is_null()
	(
		assert_error(func() -> void: _story.resume_match())
		. is_push_error("HostHandStory: the stored hand cannot be resumed")
	)


func _headless(seed_value: int) -> MatchResult:
	return StandoutScript.headless(HostHandStory.make_setup(seed_value, OPEN))


## The first seed whose first hand ends with the queen of spades in a
## bot's tricks when the learner plays the stand-in's cards.
func _seed_where_a_bot_takes_the_queen() -> int:
	for seed_value: int in range(1, 60):
		var cues: Array[NarrativeCue] = _headless(seed_value).cues_of(NarrativeCue.QUEEN_TAKEN)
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
