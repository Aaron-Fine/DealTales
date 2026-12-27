# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## I01: a host scene outside the add-on starts the lesson, receives one
## typed result and continues on a branch chosen from it. Run by keyboard.

const CUE_ID: StringName = &"hearts.last_club/trick1/queen_taken"
const LEARNER_CLOSING: String = (
	"So the queen came home with you. That is 13 points for one card. "
	+ "Now you know why nobody wants her."
)
const WILLIAM_CLOSING: String = (
	"You kept out of that one, and William has the queen. That is 13 points on that side of the "
	+ "sheet, and there will be sulking until supper."
)

var _driver: ExampleDriver
var _host: HostStory
var _host_lines: Array[String] = []
var _returned: Array[LessonResult] = []
var _stages: Array[int] = []
var _sessions: Array[LessonSession] = []


func before_test() -> void:
	_driver = ExampleDriver.new(get_tree())
	_host_lines.clear()
	_returned.clear()
	_stages.clear()
	_sessions.clear()
	var packed: PackedScene = load(ExampleDriver.HOST_PATH)
	_host = packed.instantiate()
	_host.trick = load(HeartsFixture.LAST_CLUB_PATH)
	_host.line_shown.connect(_on_host_line)
	_host.lesson_started.connect(_on_lesson_started)
	_host.lesson_returned.connect(_on_lesson_returned)
	add_child(_host)
	_host.balloon.min_read_seconds = 0.0


func after_test() -> void:
	if is_instance_valid(_host):
		_host.free()
	_host = null
	_sessions.clear()
	await _driver.frames()


func test_host_says_three_lines_before_it_starts_the_lesson() -> void:
	for index: int in range(3):
		assert_int(_host_lines.size()).is_equal(index + 1)
		assert_str(_host.balloon.speaker_text()).is_equal("Aunt Clara")
		assert_object(_host.stage).is_null()
		assert_int(_host.lessons_started).is_equal(0)
		await _driver.press(KEY_SPACE)
	assert_int(_host_lines.size()).is_equal(3)
	assert_int(_host.lessons_started).is_equal(1)
	assert_object(_host.stage).is_not_null()
	assert_bool(_host.stage.hosted).is_true()
	assert_str(_host.balloon.line_text()).is_empty()
	assert_int(_host.stage.session.observe().phase).is_equal(LessonObservation.Phase.INTRO_LINE)
	assert_str(_host.stage.balloon.speaker_text()).is_equal("Table")
	await _driver.press(KEY_SPACE)
	assert_int(_host.stage.session.observe().phase).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_str(_host.stage.balloon.speaker_text()).is_equal("William")


func test_host_receives_one_typed_result_and_closes_on_its_branch() -> void:
	await _play_intro()
	await _driver.play_through(_host.stage, "KC")
	assert_array(_returned).is_empty()
	assert_array(_host.results).is_empty()
	# R does not restart a hosted lesson.
	await _driver.press(KEY_R)
	assert_bool(_host.stage.is_result_shown()).is_true()
	await _driver.press(KEY_ENTER)
	assert_int(_returned.size()).is_equal(1)
	assert_int(_host.results.size()).is_equal(1)
	var result: LessonResult = _host.results[0]
	assert_object(result).is_same(_returned[0])
	assert_bool(result.queen_taken).is_true()
	assert_int(result.queen_recipient).is_equal(Hearts.Seat.LEARNER)
	assert_array(result.score_deltas).contains_exactly([0, 0, 13, 0])
	assert_array(result.cue_ids).contains_exactly([CUE_ID])
	assert_str(_host.closing_recipient()).is_equal("learner")
	assert_str(_host.balloon.speaker_text()).is_equal("Aunt Clara")
	assert_str(_host.balloon.line_text()).is_equal(LEARNER_CLOSING)
	assert_int(_host.beat).is_equal(HostStory.Beat.CLOSING)
	await _assert_lesson_is_gone(0)


func test_host_closes_differently_when_william_takes_the_queen() -> void:
	await _play_intro()
	await _driver.play_through(_host.stage, "5C")
	await _driver.press(KEY_ENTER)
	var result: LessonResult = _host.results[0]
	assert_int(result.queen_recipient).is_equal(Hearts.Seat.WILLIAM)
	assert_array(result.score_deltas).contains_exactly([13, 0, 0, 0])
	assert_str(_host.closing_recipient()).is_equal("william")
	assert_str(_host.balloon.line_text()).is_equal(WILLIAM_CLOSING)
	await _assert_lesson_is_gone(0)


func test_second_lesson_starts_fresh_with_its_own_cue_ledger() -> void:
	await _play_intro()
	await _driver.play_through(_host.stage, "KC")
	await _driver.press(KEY_ENTER)
	await _assert_lesson_is_gone(0)
	# Past the closing line, the first button starts the lesson again.
	await _driver.press(KEY_SPACE)
	assert_bool(_host.is_choice_shown()).is_true()
	assert_int(_host.beat).is_equal(HostStory.Beat.CHOICE)
	await _driver.press(KEY_ENTER)
	assert_int(_host.lessons_started).is_equal(2)
	assert_int(_stages.size()).is_equal(2)
	assert_int(_stages[1]).is_not_equal(_stages[0])
	var second: LessonObservation = _host.stage.session.observe()
	# A new session is a new lesson: it states the objective again.
	assert_int(second.phase).is_equal(LessonObservation.Phase.INTRO_LINE)
	assert_str(String(second.line_key)).is_equal("intro_objective")
	assert_bool(_host.stage.balloon.line_text().begins_with("In Hearts, points are bad.")).is_true()
	assert_array(second.cue_ids).is_empty()
	assert_array(second.scores).contains_exactly([0, 0, 0, 0])
	assert_int(second.cards_in_hands).is_equal(16)
	assert_int(second.refusal_count).is_equal(0)
	await _driver.play_through(_host.stage, "5C")
	await _driver.press(KEY_ENTER)
	assert_int(_host.results.size()).is_equal(2)
	assert_int(_returned.size()).is_equal(2)
	assert_array(_host.results[1].cue_ids).contains_exactly([CUE_ID])
	assert_array(_host.results[1].score_deltas).contains_exactly([13, 0, 0, 0])
	assert_array(_host.results[0].score_deltas).contains_exactly([0, 0, 13, 0])
	assert_object(_host.results[1]).is_not_same(_host.results[0])
	assert_str(_host.balloon.line_text()).is_equal(WILLIAM_CLOSING)
	await _assert_lesson_is_gone(1)
	await _driver.press(KEY_SPACE)
	await _driver.press(KEY_RIGHT)
	await _driver.press(KEY_ENTER)
	assert_int(_host.beat).is_equal(HostStory.Beat.ENDED)
	assert_int(_host.lessons_started).is_equal(2)


func test_a_subscriber_that_starts_the_next_lesson_at_once_gets_one_balloon() -> void:
	await _play_intro()
	await _driver.play_through(_host.stage, "KC")
	_host.lesson_returned.connect(_start_next_lesson, CONNECT_ONE_SHOT)
	var lines_before: int = _host_lines.size()
	await _driver.press(KEY_ENTER)
	await _driver.frames(4)
	assert_int(_returned.size()).is_equal(1)
	assert_int(_host.lessons_started).is_equal(2)
	assert_int(_host.beat).is_equal(HostStory.Beat.LESSON)
	assert_object(_host.stage).is_not_null()
	# The host's own balloon stays silent while the second lesson speaks.
	assert_str(_host.balloon.line_text()).is_empty()
	assert_int(_host_lines.size()).is_equal(lines_before)
	assert_bool(_host.is_choice_shown()).is_false()
	assert_str(_host.stage.balloon.speaker_text()).is_equal("Table")
	assert_str(String(_host.stage.session.observe().line_key)).is_equal("intro_objective")
	assert_int(get_tree().root.find_children("*", "LessonStage", true, false).size()).is_equal(1)
	await _driver.play_through(_host.stage, "5C")
	await _driver.press(KEY_ENTER)
	assert_int(_host.results.size()).is_equal(2)
	assert_str(_host.balloon.line_text()).is_equal(WILLIAM_CLOSING)
	await _assert_lesson_is_gone(1)


func test_host_scene_lives_outside_the_addon() -> void:
	var script: Script = _host.get_script()
	assert_bool(script.resource_path.begins_with("res://examples/")).is_true()
	assert_bool(ExampleDriver.LESSON_PATH.begins_with("res://examples/")).is_true()


func _play_intro() -> void:
	for _index: int in range(3):
		await _driver.press(KEY_SPACE)
	assert_object(_host.stage).is_not_null()


## After the hand-back nothing of the lesson is in the tree and its session
## is closed.
func _assert_lesson_is_gone(index: int) -> void:
	await _driver.frames(3)
	assert_object(_host.stage).is_null()
	assert_bool(is_instance_id_valid(_stages[index])).is_false()
	assert_array(get_tree().root.find_children("*", "LessonStage", true, false)).is_empty()
	assert_array(get_tree().root.find_children("*", "TableBoard", true, false)).is_empty()
	assert_array(get_tree().root.find_children("*", "Card", true, false)).is_empty()
	assert_int(_sessions[index].observe().phase).is_equal(LessonObservation.Phase.CLOSED)


func _start_next_lesson(_result: LessonResult) -> void:
	_host.start_lesson()


func _on_host_line(text: String) -> void:
	_host_lines.append(text)


func _on_lesson_started(stage: LessonStage) -> void:
	ExampleDriver.tune_stage(stage, 0.0, 0.0)
	_stages.append(stage.get_instance_id())
	_sessions.append(stage.session)


func _on_lesson_returned(result: LessonResult) -> void:
	_returned.append(result)
