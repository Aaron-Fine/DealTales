# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The lesson scene when a listener interferes or the position differs from
## the shipped fixture. Real table, real balloon, keyboard.

const WILLIAM_PLAN: String = (
	"I’d normally lead my last club so I could throw a heart away next time " + "clubs come around."
)
const WILLIAM_REMARK: String = (
	"But look at James. That hand has no clubs, and it holds the queen of spades. "
	+ "Let’s see who takes it."
)
const TABLE_PROMPT: String = "Clubs were led. You still have clubs, so you must play one."

var _driver: ExampleDriver
var _stage: LessonStage


func before_test() -> void:
	_driver = ExampleDriver.new(get_tree())


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await _driver.frames()


func test_restart_from_the_highlight_hook_never_shows_the_interrupted_line() -> void:
	_start()
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	# A listener, such as an effect, restarts while the next line's cards rise.
	_stage.board.highlights_changed.connect(_restart_stage, CONNECT_ONE_SHOT)
	await _driver.press(KEY_SPACE)
	await _driver.frames(4)
	assert_bool(_stage.board.highlights_changed.is_connected(_restart_stage)).is_false()
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	assert_str(String(_stage.session.observe().line_key)).is_equal("reason_create_void")
	assert_array(_highlights()).contains_exactly(["JC"])
	assert_array(_stage.board.trick_card_ids()).is_empty()
	# The restarted line answers to its own step: one press moves on.
	await _driver.press(KEY_SPACE)
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_REMARK)
	assert_array(_stage.board.trick_card_ids()).is_empty()
	await _driver.play_through(_stage, "KC")
	assert_bool(_stage.is_result_shown()).is_true()
	assert_int(_stage.session.result().queen_recipient).is_equal(Hearts.Seat.LEARNER)
	assert_array(_stage.session.result().score_deltas).contains_exactly([0, 0, 13, 0])
	assert_int(_stage.session.result().cue_ids.size()).is_equal(1)


func test_a_genuine_void_prompt_names_the_led_suit() -> void:
	var fixture: HeartsFixture = LessonTestSupport.fixture_with_hands(
		["JC", "4D", "7D", "KH"],
		["3C", "9C", "8D", "5H"],
		["5D", "KD", "4S", "8H"],
		["QS", "AD", "6D", "2H"]
	)
	_start(0.0, 0.0, fixture)
	await _driver.advance_to_input(_stage)
	assert_bool(_stage.board.is_input_enabled()).is_true()
	assert_str(String(_stage.session.observe().line_key)).is_equal("prompt_void")
	assert_str(_stage.balloon.speaker_text()).is_equal("Table")
	assert_str(_stage.balloon.line_text()).is_equal("You have no clubs. You may discard any card.")


func test_a_learner_with_only_clubs_is_told_to_follow() -> void:
	var fixture: HeartsFixture = LessonTestSupport.fixture_with_hands(
		["JC", "4D", "7D", "KH"],
		["3C", "9C", "8D", "5H"],
		["5C", "KC", "2C", "7C"],
		["QS", "AD", "6D", "2H"]
	)
	_start(0.0, 0.0, fixture)
	await _driver.advance_to_input(_stage)
	assert_str(_stage.balloon.line_text()).is_equal(TABLE_PROMPT)


func _start(
	move_seconds: float = 0.0, read_seconds: float = 0.0, fixture: HeartsFixture = null
) -> void:
	_stage = ExampleDriver.make_stage(move_seconds, read_seconds)
	add_child(_stage)
	var report: SetupReport = _stage.begin(fixture)
	assert_bool(report.is_ok()).is_true()
	assert_bool(ExampleDriver.read_objective(_stage)).is_true()


func _restart_stage(_cards: Array[Card]) -> void:
	_stage.restart()


func _highlights() -> Array[String]:
	var texts: Array[String] = []
	for card_id: StringName in _stage.board.highlighted_ids():
		texts.append(String(card_id))
	return texts
