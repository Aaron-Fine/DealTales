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


func _headless(seed_value: int) -> MatchResult:
	return StandoutScript.headless(HostHandStory.make_setup(seed_value, OPEN))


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


## Reads the host's lines after a hand until the choice is offered.
func _to_choice() -> void:
	var guard: int = 0
	while guard < 6 and not _story.is_choice_shown():
		guard += 1
		await _driver.press(KEY_ENTER)
		await _driver.frames(4)
	assert_bool(_story.is_choice_shown()).is_true()
