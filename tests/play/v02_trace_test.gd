# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## "As v0.2 played" is checked against v0.2. The record in
## tests/fixtures/v02_port_trace.json was written by
## tools/record_port_trace.gd from the v0.2 code (commit eb5e5e5), so
## these tests do not compare today's code with itself. L4 and L5 of the
## headless review.

const RECORD: String = "res://tests/fixtures/v02_port_trace.json"


func _record(part: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECORD))
	assert_int(typeof(parsed)).is_equal(TYPE_DICTIONARY)
	var whole: Dictionary = parsed
	var found: Dictionary = whole[part]
	return found


func _assert_same(label: String, trace: Array[String], record: Dictionary) -> void:
	var recorded: Array = record[label.trim_suffix(" named")]
	assert_int(trace.size()).override_failure_message(label).is_equal(recorded.size())
	for index: int in range(mini(trace.size(), recorded.size())):
		var expected: String = recorded[index]
		(
			assert_str(trace[index])
			. override_failure_message(
				(
					"%s, line %d:\n  v0.2: %s\n  now:  %s"
					% [label, index, expected.left(300), trace[index].left(300)]
				)
			)
			. is_equal(expected)
		)


func test_l4_with_commentary_off_a_session_makes_the_port_calls_v0_2_made() -> void:
	var recorded: Dictionary = _record("sessions")
	assert_int(recorded.size()).is_equal(PortTrace.SESSIONS.size())
	for entry: Vector2i in PortTrace.SESSIONS:
		var setup: HandSetup = PortTrace.setup(entry)
		assert_int(setup.commentary).is_equal(Commentary.Level.OFF)
		var harness: HandHarness = HandHarness.started(setup)
		harness.play_out()
		var trace: Array[String] = PortTrace.session(harness)
		assert_int(trace.size()).is_greater(25 * entry.y)
		_assert_same(PortTrace.key(entry), trace, recorded)


func test_l4_with_every_concept_known_the_rules_level_makes_them_too() -> void:
	var recorded: Dictionary = _record("sessions")
	for entry: Vector2i in PortTrace.SESSIONS:
		var setup: HandSetup = PortTrace.setup(entry)
		setup.commentary = Commentary.Level.RULES
		setup.introduced_concepts = TeachingConcept.all()
		var harness: HandHarness = HandHarness.started(setup)
		harness.play_out()
		# The lead change and the tie have lines only at the full level,
		# and the thresholds of the other score cues are off.
		_assert_same(PortTrace.key(entry), PortTrace.session(harness), recorded)


func test_l5_the_casual_profile_plays_and_passes_as_the_v0_2_bots_did() -> void:
	var recorded: Dictionary = _record("matches")
	assert_int(recorded.size()).is_equal(PortTrace.MATCHES.size())
	for entry: Vector2i in PortTrace.MATCHES:
		var setup: HandSetup = PortTrace.setup(entry)
		assert_array(setup.profiles.values()).is_equal([1, 1, 1, 1])
		var result: MatchResult = HeartsRunner.new().run(setup)
		assert_object(result).is_not_null()
		assert_int(result.hands.size()).is_equal(entry.y)
		_assert_same(PortTrace.key(entry), PortTrace.played(result), recorded)
		# Named outright, the casual profile is the same player.
		var named: HandSetup = PortTrace.setup(entry)
		named.profiles = ProfileAssignment.uniform(StrategyProfile.Kind.CASUAL)
		_assert_same(
			PortTrace.key(entry) + " named",
			PortTrace.played(HeartsRunner.new().run(named)),
			recorded
		)
