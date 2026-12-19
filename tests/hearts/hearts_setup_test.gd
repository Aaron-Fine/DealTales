# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## R04: invalid settings fail before play and nothing is defaulted.


func test_shipped_fixture_is_valid_with_one_and_thirteen() -> void:
	var report: SetupReport = HeartsSetup.validate(LessonTestSupport.load_fixture())
	assert_bool(report.is_ok()).is_true()
	assert_array(report.errors).is_empty()
	assert_str(String(report.rules.ruleset_id)).is_equal("hearts.lesson")
	assert_int(report.rules.revision).is_equal(1)
	assert_int(report.rules.heart_points).is_equal(1)
	assert_int(report.rules.queen_of_spades_points).is_equal(13)


func test_missing_fixture_is_rejected() -> void:
	var report: SetupReport = HeartsSetup.validate(null)
	assert_bool(report.is_ok()).is_false()
	assert_bool(report.has_error(Hearts.SetupError.MISSING_FIXTURE)).is_true()
	assert_object(report.initial_state).is_null()
	assert_object(report.rules).is_null()


func test_missing_ruleset_is_rejected_without_a_default() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.ruleset = null
	var report: SetupReport = HeartsSetup.validate(fixture)
	assert_array(report.errors).contains_exactly([Hearts.SetupError.MISSING_RULESET])
	assert_object(report.rules).is_null()
	assert_object(report.initial_state).is_null()


func test_negative_points_are_rejected() -> void:
	var hearts: HeartsFixture = LessonTestSupport.copy_fixture()
	hearts.ruleset.heart_points = -1
	assert_array(HeartsSetup.validate(hearts).errors).contains_exactly(
		[Hearts.SetupError.NEGATIVE_POINTS]
	)
	var queen: HeartsFixture = LessonTestSupport.copy_fixture()
	queen.ruleset.queen_of_spades_points = -13
	assert_array(HeartsSetup.validate(queen).errors).contains_exactly(
		[Hearts.SetupError.NEGATIVE_POINTS]
	)


func test_unknown_revision_is_rejected() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.ruleset.revision = 2
	assert_array(HeartsSetup.validate(fixture).errors).contains_exactly(
		[Hearts.SetupError.UNKNOWN_REVISION]
	)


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


func test_editing_a_copy_leaves_the_shipped_resources_alone() -> void:
	var copy: HeartsFixture = LessonTestSupport.copy_fixture()
	copy.ruleset.queen_of_spades_points = 7
	copy.hands[Hearts.Seat.JAMES] = PackedStringArray(["QS", "AD", "2C", "2H"])
	var shipped: HeartsFixture = LessonTestSupport.load_fixture()
	assert_int(shipped.ruleset.queen_of_spades_points).is_equal(13)
	assert_array(Array(shipped.hands[Hearts.Seat.JAMES])).contains_exactly(["QS", "AD", "6D", "2H"])


func test_snapshot_ignores_later_edits_to_the_source() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	var report: SetupReport = HeartsSetup.validate(fixture)
	var snapshot: String = report.initial_state.fingerprint()
	fixture.ruleset.queen_of_spades_points = 99
	fixture.ruleset.heart_points = 5
	fixture.hands[Hearts.Seat.WILLIAM] = PackedStringArray(["2S", "3S", "5S", "6S"])
	fixture.leader = Hearts.Seat.JAMES
	assert_int(report.rules.queen_of_spades_points).is_equal(13)
	assert_int(report.rules.heart_points).is_equal(1)
	assert_str(report.initial_state.fingerprint()).is_equal(snapshot)
	assert_int(report.initial_state.leader).is_equal(Hearts.Seat.WILLIAM)
