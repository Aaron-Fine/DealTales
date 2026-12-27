# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## A host's own look: names in every text, pictures where there are some,
## the drawn art where there are none, and the usual look again afterwards.

const DAYLIGHT: String = "res://examples/skins/daylight/daylight.tres"

var _stage: LessonStage


func before_test() -> void:
	TableSkin.wear(null)


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	TableSkin.wear(null)


func test_the_usual_skin_is_the_look_of_the_examples() -> void:
	assert_str(HandText.seat_name(Hearts.Seat.WILLIAM)).is_equal("William")
	assert_bool(CharacterArt.has_face("Emily")).is_true()
	assert_bool(CharacterArt.has_face("Aunt Clara")).is_false()
	assert_object(TableSkin.worn().back).is_null()
	assert_object(TableSkin.worn().face_of(PlayingCard.from_id(&"QS"))).is_null()
	assert_that(CardArt.ink(PlayingCard.Suit.HEARTS)).is_equal(Color("b3261e"))


func test_a_skin_file_renames_everybody_in_the_add_on_and_the_examples() -> void:
	TableSkin.wear(load(DAYLIGHT) as TableSkin)
	assert_str(HandText.seat_name(Hearts.Seat.EMILY)).is_equal("Hana")
	assert_str(HandText.seat_name(Hearts.Seat.LEARNER)).is_equal("You")
	assert_str(Duel.character_name(Duel.Character.JAMES)).is_equal("Marisol")
	assert_str(BalloonLinePresenter.speaker_name(Hearts.Speaker.WILLIAM)).is_equal("Theo")
	var said: String = CastNames.put_in("William’s jack beats Emily, says Williamson.")
	assert_str(said).is_equal("Theo’s jack beats Hana, says Williamson.")
	assert_str(CastNames.put_in(said)).is_equal(said)
	var look: CharacterSkin = TableSkin.character("Hana")
	assert_int(SpeakerStyle.shape("Hana")).is_equal(SpeakerStyle.Shape.DIAMOND)
	assert_object(look.face_for(CharacterArt.Mood.PLEASED)).is_not_same(
		look.face_for(CharacterArt.Mood.CALM)
	)
	# No figure is given, so the face stands behind the table.
	assert_object(look.figure_for(CharacterArt.Mood.CALM)).is_same(look.face)


func test_a_table_in_another_skin_plays_and_names_nobody_by_the_usual_name() -> void:
	TableSkin.wear(load(DAYLIGHT) as TableSkin)
	var driver: ExampleDriver = ExampleDriver.new(get_tree())
	_stage = ExampleDriver.make_stage()
	add_child(_stage)
	assert_bool(_stage.begin().is_ok()).is_true()
	assert_bool(ExampleDriver.read_objective(_stage)).is_true()
	assert_bool(await driver.until(_stage.balloon.is_waiting)).is_true()
	assert_str(_stage.balloon.speaker_text()).is_equal("Theo")
	await driver.play_through(_stage, "KC")
	assert_bool(_stage.is_result_shown()).is_true()
	for label: Node in _stage.find_children("*", "Label", true, false):
		var words: String = (label as Label).text
		for usual: String in CastNames.USUAL.values():
			assert_str(words).not_contains(usual)


func test_faces_come_from_the_list_then_the_folder_and_else_are_drawn() -> void:
	var skin: TableSkin = TableSkin.new()
	var picture: Texture2D = load("res://examples/skins/daylight/back.svg")
	skin.faces = {&"AS": picture}
	assert_object(skin.face_of(PlayingCard.from_id(&"AS"))).is_same(picture)
	assert_object(skin.face_of(PlayingCard.from_id(&"KS"))).is_null()
	skin.face_folder = "res://examples/skins/daylight"
	assert_object(skin.face_of(PlayingCard.from_id(&"KS"))).is_null()


func test_a_name_that_is_somebody_elses_is_refused() -> void:
	assert_bool(CastNames.rename(&"william", "Emily")).is_false()
	assert_bool(CastNames.rename(&"nobody", "Theo")).is_false()
	assert_bool(CastNames.rename(&"william", "")).is_false()
	assert_str(CastNames.of(&"william")).is_equal("William")


## The balloon writes a name in its colour on the panel.
func test_names_can_be_read_in_both_skins() -> void:
	for path: String in ["", DAYLIGHT]:
		TableSkin.wear(null if path.is_empty() else load(path) as TableSkin)
		var behind: float = _luminance(TableSkin.worn().panel)
		for key: StringName in CastNames.USUAL:
			var ink: float = _luminance(SpeakerStyle.color(CastNames.of(key)))
			assert_float((ink + 0.05) / (behind + 0.05)).is_greater_equal(4.5)


static func _luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b
