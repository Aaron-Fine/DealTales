# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## R04: invalid settings fail before play and nothing is defaulted.


func test_unknown_ruleset_id_is_rejected() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.ruleset.ruleset_id = &"hearts.house"
	assert_array(HeartsSetup.validate(fixture).errors).contains_exactly(
		[Hearts.SetupError.UNKNOWN_RULESET_ID]
	)


func test_bad_hands_are_rejected() -> void:
	var unknown: HeartsFixture = LessonTestSupport.copy_fixture()
	unknown.hands[Hearts.Seat.JAMES] = PackedStringArray(["QS", "AD", "6D", "ZZ"])
	(
		assert_bool(HeartsSetup.validate(unknown).has_error(Hearts.SetupError.UNKNOWN_CARD_ID))
		. is_true()
	)

	var repeated: HeartsFixture = LessonTestSupport.copy_fixture()
	repeated.hands[Hearts.Seat.JAMES] = PackedStringArray(["QS", "AD", "6D", "JC"])
	(
		assert_bool(HeartsSetup.validate(repeated).has_error(Hearts.SetupError.DUPLICATE_CARD))
		. is_true()
	)

	var uneven: HeartsFixture = LessonTestSupport.copy_fixture()
	uneven.hands[Hearts.Seat.JAMES] = PackedStringArray(["QS", "AD", "6D"])
	assert_bool(HeartsSetup.validate(uneven).has_error(Hearts.SetupError.UNEVEN_HANDS)).is_true()

	var three_seats: HeartsFixture = LessonTestSupport.copy_fixture()
	three_seats.hands.remove_at(3)
	(
		assert_bool(HeartsSetup.validate(three_seats).has_error(Hearts.SetupError.WRONG_SEAT_COUNT))
		. is_true()
	)


func test_unbroken_hearts_position_is_not_supported_yet() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.hearts_broken = false
	assert_array(HeartsSetup.validate(fixture).errors).contains_exactly(
		[Hearts.SetupError.UNSUPPORTED_POSITION]
	)
