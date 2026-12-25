# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The lesson with a trick dealt at random: another one every time, playable
## to its end, and every line fits the cards on the table.

## Words of the one arranged trick, whose lines name its cards.
const WRITTEN_WORDS: Array[String] = ["the jack.", "three for later", "my last club", "Your king"]

var _stage: LessonStage
var _driver: ExampleDriver
var _said: Array[String] = []


func before_test() -> void:
	_driver = ExampleDriver.new(get_tree())
	_said.clear()
	_stage = ExampleDriver.make_stage()
	_stage.trick = null
	add_child(_stage)
	_stage.lines.line_shown.connect(_on_line)


func after_test() -> void:
	_stage.free()
	await _driver.frames()


func test_nobody_gets_the_same_trick_twice_and_the_same_one_can_be_repeated() -> void:
	var dealt: Dictionary[String, bool] = {}
	for _run: int in range(6):
		assert_bool(_stage.begin().is_ok()).is_true()
		dealt[_hands()] = true
	assert_int(dealt.size()).is_equal(6)
	assert_str(String(_stage.session.observe().fixture_id)).is_equal("hearts.trick")
	var held: String = _hands()
	_stage.restart()
	assert_str(_hands()).is_equal(held)


func test_random_tricks_play_to_the_end_with_lines_that_fit() -> void:
	for seed_value: int in range(1, 13):
		_said.clear()
		assert_bool(_stage.begin(LessonDeals.of_seed(seed_value)).is_ok()).is_true()
		assert_bool(await _driver.advance_to_input(_stage)).is_true()
		var choices: Array[PlayingCard] = _stage.session.observe().legal_cards
		assert_int(choices.size()).is_greater(1)
		var chosen: PlayingCard = choices[seed_value % 2]
		await _driver.play_through(_stage, String(chosen.id))
		assert_bool(_stage.is_result_shown()).is_true()
		assert_int(_said.size()).is_greater(3)
		for words: String in _said:
			assert_str(words).is_not_empty().not_contains("{")
			for written: String in WRITTEN_WORDS:
				assert_str(words).not_contains(written)


## A character's reason is in that character's own words, never the table's.
func _on_line(_step_id: int, line: LessonLine) -> void:
	var own: String = BalloonLinePresenter.speaker_name(line.speaker)
	assert_str(_stage.balloon.speaker_text()).is_equal(own)
	_said.append(_stage.balloon.line_text())


func _hands() -> String:
	var cards: Array[String] = []
	for seat: Hearts.Seat in Hearts.seats():
		for id: StringName in _stage.board.hand_card_ids(seat):
			cards.append(String(id))
	return " ".join(cards)
