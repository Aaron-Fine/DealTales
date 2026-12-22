# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## A stored snapshot whose fields contradict one another is refused, and
## numbers are read exactly. M1, M2 and M3 of the headless review. The
## checks find damage. They do not prove a snapshot was ever played.

const INVALID: Hearts.SetupError = Hearts.SetupError.SNAPSHOT_INVALID


func _runner(seed_value: int, hands: int = 3) -> HeartsRunner:
	var setup: HandSetup = HandTestSupport.seeded(seed_value, MatchLength.fixed_hands(hands))
	setup.profiles = ProfileAssignment.teaching()
	var runner: HeartsRunner = HeartsRunner.new()
	runner.run(setup)
	return runner


func _data(seed_value: int = 5) -> Dictionary:
	return _runner(seed_value).boundaries[0].to_data()


func _read(data: Dictionary) -> HandBoundary:
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(data))
	return HandBoundary.from_data(parsed)


func _assert_refused(data: Dictionary, field: String) -> void:
	var mark: HandBoundary = _read(data)
	(
		assert_array(Array(mark.problem_fields))
		. override_failure_message("%s: got %s" % [field, mark.problem_fields])
		. contains([field])
	)
	assert_array(mark.problems).contains_exactly([INVALID])
	assert_array(HandSetup.resuming(mark).validate().errors).contains([INVALID])


func test_m1_what_the_game_writes_is_consistent() -> void:
	for seed_value: int in [1, 5, 13, 16]:
		for mark: HandBoundary in _runner(seed_value, 4).boundaries:
			assert_array(Array(mark.inconsistent_fields())).is_empty()
			assert_array(Array(_read(mark.to_data()).problem_fields)).is_empty()
	# Before the first hand, in the middle of one, from a later first hand
	# and under other scoring.
	var setup: HandSetup = HandTestSupport.seeded(9, MatchLength.to_target())
	setup.ruleset = HandTestSupport.ruleset_with(&"queen_of_spades_points", 7)
	setup.ruleset.moon = HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	setup.ruleset.target_score = 40
	setup.first_hand_number = 3
	setup.starting_totals = [4, 0, 9, 2]
	var harness: HandHarness = HandHarness.started(setup)
	assert_array(Array(_read(harness.session.boundary().to_data()).problem_fields)).is_empty()
	harness.play_out()
	assert_int(harness.boundaries.size()).is_greater(1)
	for mark: HandBoundary in harness.boundaries:
		assert_array(Array(_read(mark.to_data()).problem_fields)).is_empty()


func test_m1_a_hand_number_that_does_not_follow_is_refused() -> void:
	var late: Dictionary = _data()
	assert_int(late["next_hand_number"]).is_equal(2)
	late["next_hand_number"] = 3
	_assert_refused(late, "next_hand_number")
	var early: Dictionary = _data()
	early["first_hand_number"] = 2
	_assert_refused(early, "next_hand_number")


func test_m1_totals_no_hand_could_have_left_are_refused() -> void:
	var one_more: Dictionary = _data()
	one_more["totals"][0] += 1
	_assert_refused(one_more, "totals")
	var none: Dictionary = _data()
	none["totals"] = [0, 0, 0, 0]
	_assert_refused(none, "totals")
	# 26 a hand, or 78 after a moon: 52 after one hand is neither.
	var doubled: Dictionary = _data()
	doubled["totals"] = [13, 13, 13, 13]
	_assert_refused(doubled, "totals")
	# Before the first hand the totals are the starting totals.
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(5))
	var fresh: Dictionary = harness.session.boundary().to_data()
	assert_int(fresh["hands_played"]).is_equal(0)
	fresh["totals"] = [0, 0, 26, 0]
	_assert_refused(fresh, "totals")


func test_m1_a_standing_the_totals_contradict_is_refused() -> void:
	var data: Dictionary = _data(3)
	var totals: Array[int] = _runner(3).boundaries[0].totals
	var leading: Array[Hearts.Seat] = MatchStanding.leaders(totals)
	assert_int(leading.size()).is_equal(1)
	assert_int(data["last_sole_leader"]).is_equal(leading[0])
	data["last_sole_leader"] = (leading[0] + 1) % Hearts.SEAT_COUNT
	_assert_refused(data, "last_sole_leader")
	# A seat that trails now has been at least that far behind.
	var shallow: Dictionary = _data()
	assert_int(_runner(5).boundaries[0].standing.deepest.min()).is_less(0)
	shallow["deepest_margins"] = [0, 0, 0, 0]
	_assert_refused(shallow, "deepest_margins")


func test_m1_a_first_deal_state_the_seed_does_not_give_is_refused() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(5))
	var fresh: Dictionary = harness.session.boundary().to_data()
	assert_int(fresh["random_state"]).is_equal(DealRandom.from_seed(5).state)
	fresh["random_state"] = DealRandom.from_seed(6).state
	_assert_refused(fresh, "random_state")


func test_m1_a_praise_record_beyond_its_own_limits_is_refused() -> void:
	var beyond: Dictionary = _data()
	beyond["praise"]["last"] = [4, 0, 0]
	_assert_refused(beyond, "last")
	var crowded: Dictionary = _data()
	crowded["praise"]["count"] = 5
	crowded["praise"]["in_hand"] = 2
	_assert_refused(crowded, "in_hand")
	var uncounted: Dictionary = _data()
	uncounted["praise"]["in_hand"] = 1
	_assert_refused(uncounted, "in_hand")


func test_m2_a_number_with_a_fraction_is_refused_however_large() -> void:
	for value: float in [1000000.25, 1000000.5, 2147483000.5]:
		var data: Dictionary = _data()
		data["random_state"] = value
		_assert_refused(data, "random_state")
	var fraction: Dictionary = _data()
	fraction["hands_played"] = 1.0000001
	_assert_refused(fraction, "hands_played")
	for schema: float in [2.000001, 2.0000001, 1.9999999]:
		var data: Dictionary = _data()
		data["schema"] = schema
		assert_array(_read(data).problems).contains_exactly(
			[Hearts.SetupError.SNAPSHOT_UNKNOWN_SCHEMA]
		)
	# A whole number written as a fraction, as JSON gives it, is read.
	var whole: Dictionary = _data()
	whole["schema"] = 2.0
	assert_array(_read(whole).problems).is_empty()


func test_m3_every_seed_a_match_accepts_survives_json() -> void:
	var seeds: Array[int] = [4611686018427387905, -4611686018427387905, 9007199254740993]
	seeds.append(9223372036854775807)
	seeds.append(-9223372036854775807 - 1)
	for seed_value: int in seeds:
		var setup: HandSetup = HandTestSupport.seeded(seed_value, MatchLength.fixed_hands(2))
		assert_bool(setup.validate().is_ok()).is_true()
		var runner: HeartsRunner = HeartsRunner.new()
		var whole: MatchResult = runner.run(setup)
		var mark: HandBoundary = _read(runner.boundaries[0].to_data())
		assert_array(Array(mark.problem_fields)).is_empty()
		assert_int(mark.seed_value).is_equal(seed_value)
		var rest: MatchResult = HeartsRunner.new().run(HandSetup.resuming(mark))
		assert_object(rest).is_not_null()
		assert_array(rest.totals).is_equal(whole.totals)
		assert_str(rest.hands[0].fingerprint()).is_equal(whole.hands[1].fingerprint())


func test_m3_a_seed_that_is_not_a_whole_number_in_text_is_refused() -> void:
	var bad: Array[Variant] = ["", "12a", " 5", "+5", "05", "-0", "5.0", "1e3"]
	bad.append("9223372036854775808")
	bad.append(4611686018427387905)
	bad.append(5)
	bad.append(null)
	for value: Variant in bad:
		var data: Dictionary = _data()
		data["seed"] = value
		_assert_refused(data, "seed")
