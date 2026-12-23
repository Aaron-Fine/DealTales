# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## What the others say in passing at the Hearts table, also with their
## hands face down: it is authored for everybody, limited, silent below
## full commentary, and it asks for nothing.

const FULL: Commentary.Level = Commentary.Level.FULL
const RULES: Commentary.Level = Commentary.Level.RULES

var _driver: HandSceneDriver
var _stage: HandStage


func before_test() -> void:
	_driver = HandSceneDriver.new(get_tree())


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await _driver.frames()


## Every distinct thing said over one hand with the other cards hidden.
func _heard(level: Commentary.Level) -> Array[String]:
	var setup: HandSetup = StandoutScript.setup(
		StandoutScript.QUEEN_DISCARD, Hearts.Visibility.CONCEALED, level
	)
	_driver.todo = StandoutScript.learner_actions(StandoutScript.headless(setup))
	_stage = _driver.make()
	add_child(_stage)
	_stage.begin(setup)
	var said: Array[String] = []
	var guard: int = 0
	while guard < 400 and _driver.results.is_empty() and await _driver.to_input():
		guard += 1
		await _driver.frames()
		var words: String = _stage.chat.text()
		if not words.is_empty() and not said.has(words):
			said.append(words)
		assert_array(_driver.leaks()).is_empty()
		await _driver.act()
	assert_int(_driver.results.size()).is_equal(1)
	return said


func test_the_others_speak_up_when_the_queen_falls() -> void:
	var said: Array[String] = await _heard(FULL)
	assert_int(said.size()).is_between(1, TableTalk.MOST)
	for words: String in said:
		assert_str(words).not_contains("{")


func test_below_full_commentary_nobody_chats() -> void:
	assert_array(await _heard(RULES)).is_empty()


func test_every_character_has_a_line_for_everything_that_is_heard() -> void:
	var cues: PackedStringArray = (load(TableTalk.PATH) as DialogueResource).get_cues()
	for who: String in TableTalk.VOICES.values():
		for what: String in ["queen_taken_self", "queen_taken_learner", "hearts_broken"]:
			assert_bool(cues.has("%s_%s_1" % [what, who])).is_true()
		for what: String in ["moon_shot_self", "moon_shot_learner"]:
			assert_bool(cues.has("%s_%s_1" % [what, who])).is_true()


## A careless hand: the learner always plays the last card they may. Under
## its score stands the trick that a lower card would have ducked.
func test_a_scored_hand_names_the_trick_that_could_have_been_ducked() -> void:
	_stage = _driver.make()
	add_child(_stage)
	_stage.begin(StandoutScript.setup(2, Hearts.Visibility.CONCEALED, RULES))
	var guard: int = 0
	while guard < 90 and await _driver.to_input() and not _stage.hud.is_score_shown():
		guard += 1
		if _driver.phase() == HandObservation.Phase.LEARNER_INPUT:
			var legal: Array[PlayingCard] = _stage.session.observe().legal_cards
			await _driver.pick(legal[legal.size() - 1].id)
		elif _driver.phase() == HandObservation.Phase.PASS_INPUT:
			var first: Array[StringName] = []
			for card: PlayingCard in _driver.learner_cards().slice(0, 3):
				first.append(card.id)
			await _driver.pass_cards(first)
		else:
			await _driver.act()
	assert_bool(_stage.hud.is_score_shown()).is_true()
	var back: Hindsight = Hindsight.find(_stage.session.tricks_to_review())
	assert_object(back).is_not_null()
	assert_object(_stage.hud.look_back).is_not_null()
	assert_str(_stage.hud.score_text()).contains(back.text())
