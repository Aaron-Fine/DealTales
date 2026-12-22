# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The hand-boundary snapshot: what the host receives after each hand,
## its plain-data form, resuming a match from it and refusing one that
## cannot be read. S03, G03 and verification row 1, "Snapshot drift".

const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const CONCEALED: Hearts.Visibility = Hearts.Visibility.CONCEALED
const RULES: Commentary.Level = Commentary.Level.RULES


func _setup(seed_value: int, length: MatchLength) -> HandSetup:
	var setup: HandSetup = HandTestSupport.seeded(seed_value, length, CONCEALED)
	setup.profiles = ProfileAssignment.teaching()
	setup.cue_thresholds = CueThresholds.of(10, 10)
	setup.match_id = &"evening"
	return setup


## The snapshot as a host would get it back from a text store.
func _stored(mark: HandBoundary) -> HandBoundary:
	var text: String = JSON.stringify(mark.to_data())
	var parsed: Dictionary = JSON.parse_string(text)
	return HandBoundary.from_data(parsed)


func _stored_data(data: Dictionary) -> HandBoundary:
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(data))
	return HandBoundary.from_data(parsed)


func _hands(result: MatchResult, from_index: int = 0) -> Array[String]:
	var lines: Array[String] = []
	for record: HandRecord in result.hands.slice(from_index):
		lines.append(record.fingerprint())
	return lines


func _data(seed_value: int = 5) -> Dictionary:
	var runner: HeartsRunner = HeartsRunner.new()
	runner.run(_setup(seed_value, MatchLength.fixed_hands(3)))
	return runner.boundaries[0].to_data()


func _errors(data: Dictionary) -> Array[Hearts.SetupError]:
	var mark: HandBoundary = HandBoundary.from_data(data)
	return HandSetup.resuming(mark).validate().errors


func test_s03_the_host_receives_a_snapshot_after_every_completed_hand() -> void:
	var setup: HandSetup = _setup(11, MatchLength.fixed_hands(3))
	setup.commentary = RULES
	var harness: HandHarness = HandHarness.started(setup)
	var result: MatchResult = harness.play_out()
	assert_int(harness.boundaries.size()).is_equal(3)
	var cues_so_far: Array[StringName] = []
	for index: int in range(3):
		var mark: HandBoundary = harness.boundaries[index]
		var record: HandRecord = result.hands[index]
		cues_so_far.append_array(
			record.cues.map(func(cue: NarrativeCue) -> StringName: return cue.id)
		)
		assert_int(mark.schema).is_equal(3)
		assert_str(mark.implementation).is_equal("0.3.0")
		assert_int(mark.hands_played).is_equal(index + 1)
		assert_int(mark.next_hand_number).is_equal(index + 2)
		assert_array(mark.totals).is_equal(record.totals_after)
		assert_int(mark.random_state).is_equal(record.deal.random_after)
		assert_int(mark.seed_value).is_equal(11)
		assert_bool(mark.match_over).is_equal(index == 2)
		assert_bool(mark.resumable).is_true()
		assert_str(String(mark.ruleset_id)).is_equal("hearts.standard")
		assert_int(mark.rules_revision).is_equal(1)
		assert_int(mark.rules.queen_of_spades_points).is_equal(13)
		assert_int(mark.visibility).is_equal(CONCEALED)
		assert_str(mark.profiles.fingerprint()).is_equal(ProfileAssignment.teaching().fingerprint())
		assert_int(mark.commentary).is_equal(RULES)
		assert_array(mark.consumed_cue_ids).is_equal(cues_so_far)
		assert_array(mark.introduced_concepts).contains(
			[TeachingConcept.OBJECTIVE, TeachingConcept.PASSING, TeachingConcept.TRICK_WINNER]
		)
		assert_array(mark.problems).is_empty()
		# The snapshot is the host's. Its secrets reach no port.
		for secret: String in [str(mark.random_state), "seed"]:
			assert_array(harness.audience.entries_containing(secret)).is_empty()
	assert_object(result.boundary).is_same(harness.boundaries[2])
	assert_array(harness.boundaries[2].introduced_concepts).is_equal(
		harness.session.introduced_concepts()
	)
	assert_int(harness.boundaries[1].standing.last_sole_leader).is_between(-1, 3)


func test_the_snapshot_survives_its_plain_data_form() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	var setup: HandSetup = _setup(5, MatchLength.fixed_hands(3))
	setup.introduced_concepts = [TeachingConcept.OBJECTIVE, TeachingConcept.VOID_PLAN]
	setup.commentary = Commentary.Level.FULL
	runner.run(setup)
	for mark: HandBoundary in runner.boundaries:
		var data: Dictionary = mark.to_data()
		var back: HandBoundary = HandBoundary.from_data(data)
		assert_array(back.problems).is_empty()
		assert_dict(back.to_data()).is_equal(data)
		assert_str(back.fingerprint()).is_equal(mark.fingerprint())
		assert_str(back.teaching_fingerprint()).is_equal(mark.teaching_fingerprint())
		# A text store returns whole numbers as floats. They are accepted.
		var stored: HandBoundary = _stored(mark)
		assert_array(stored.problems).is_empty()
		assert_str(stored.fingerprint()).is_equal(mark.fingerprint())
		assert_str(stored.teaching_fingerprint()).is_equal(mark.teaching_fingerprint())
		assert_int(stored.seed_value).is_equal(5)
	# Only plain values: text, numbers, flags, lists and dictionaries.
	var text: String = JSON.stringify(runner.boundaries[0].to_data())
	assert_str(text).contains('"schema":3')
	assert_str(text).contains('"queen_of_spades_points":13')
	assert_str(text).contains('"standout_points":3')
	assert_str(text).contains(
		'"praise":{"count":0,"in_hand":0,"last":[0,0,0],"per_hand":1,"variants":[3,3,3]}'
	)
	# What the host chose for praise and what was said travel too.
	var chosen: HandSetup = _setup(5, MatchLength.fixed_hands(2))
	chosen.cue_thresholds = CueThresholds.of(10, 10, 13)
	chosen.praise_voices = PraiseVoices.of([2, 0, 4], 2)
	chosen.praise_count = 5
	chosen.praise_last = [1, 0, 3]
	var chooser: HeartsRunner = HeartsRunner.new()
	chooser.run(chosen)
	var kept: HandBoundary = _stored(chooser.boundaries[0])
	assert_array(kept.problems).is_empty()
	assert_int(kept.cue_thresholds.standout_points).is_equal(13)
	assert_array(kept.praise_voices.variants).is_equal([2, 0, 4])
	assert_int(kept.praise_voices.per_hand).is_equal(2)
	assert_int(kept.praise_count).is_equal(5)
	assert_array(kept.praise_last).is_equal([1, 0, 3])
	var resumed: HandSetup = HandSetup.resuming(kept)
	assert_bool(resumed.validate().is_ok()).is_true()
	assert_str(resumed.praise_voices.fingerprint()).is_equal("[2, 0, 4]/2")
	assert_array(resumed.praise_last).is_equal([1, 0, 3])
	assert_int(resumed.cue_thresholds.standout_points).is_equal(13)
	assert_str(text).not_contains("Object")


func test_s03_resuming_plays_the_rest_of_the_match_exactly() -> void:
	var lengths: Array[MatchLength] = [MatchLength.fixed_hands(4), MatchLength.to_target()]
	var compared: int = 0
	for seed_value: int in [2, 17, 40]:
		for length: MatchLength in lengths:
			var runner: HeartsRunner = HeartsRunner.new()
			var setup: HandSetup = _setup(seed_value, length)
			setup.profiles = setup.profiles.with_seat(
				Hearts.Seat.EMILY, StrategyProfile.Kind.STRATEGIST
			)
			var whole: MatchResult = runner.run(setup)
			var marks: Array[HandBoundary] = runner.boundaries.duplicate()
			for point: int in range(marks.size() - 1):
				var later: HeartsRunner = HeartsRunner.new()
				var resume: HandSetup = HandSetup.resuming(_stored(marks[point]))
				var game: HeartsGame = HandTestSupport.begun_game(resume)
				var seen: SeatObservation = game.current_round.observation(Hearts.Seat.EMILY)
				assert_int(game.profiles.for_seat(seen.seat)).is_equal(4)
				assert_array(seen.totals).is_equal(marks[point].totals)
				assert_int(seen.knowledge.hand_number).is_equal(point + 2)
				assert_int(seen.target).is_equal(
					100 if length.kind == MatchLength.Kind.TO_TARGET else 0
				)
				assert_int(seen.hands_remaining).is_equal(maxi(0, length.hand_count - point - 1))
				var rest: MatchResult = later.run(resume)
				assert_str(later.failure).is_equal("")
				# The next deal, every action, every score and every cue.
				assert_array(_hands(rest)).is_equal(_hands(whole, point + 1))
				assert_array(rest.totals).is_equal(whole.totals)
				assert_array(rest.winners).is_equal(whole.winners)
				assert_array(rest.score_deltas).is_equal(whole.score_deltas)
				assert_str(rest.boundary.fingerprint()).is_equal(whole.boundary.fingerprint())
				assert_str(rest.boundary.teaching_fingerprint()).is_equal(
					whole.boundary.teaching_fingerprint()
				)
				assert_array(rest.boundary.consumed_cue_ids).is_equal(
					whole.boundary.consumed_cue_ids
				)
				assert_int(later.boundaries.size()).is_equal(marks.size() - point - 1)
				compared += 1
	assert_int(compared).is_greater(20)


func test_s03_a_resumed_session_agrees_with_the_headless_run() -> void:
	# The same patient learner plays both: once straight through, once
	# from the snapshot the first run handed out after hand 1.
	var straight: HandHarness = HandHarness.started(_setup(23, MatchLength.fixed_hands(3)))
	var whole: MatchResult = straight.play_out()
	var mark: HandBoundary = _stored(straight.boundaries[0])
	var harness: HandHarness = HandHarness.started(HandSetup.resuming(mark))
	assert_bool(harness.setup.is_ok()).is_true()
	assert_int(harness.session.observe().hand_number).is_equal(2)
	assert_array(harness.session.observe().totals).is_equal(mark.totals)
	assert_str(String(harness.session.observe().hand_id)).is_equal("evening/hand2")
	var rest: MatchResult = harness.play_out()
	assert_array(_hands(rest)).is_equal(_hands(whole, 1))
	assert_array(rest.totals).is_equal(whole.totals)
	assert_int(rest.hands_played).is_equal(2)
	assert_int(rest.boundary.hands_played).is_equal(3)
	assert_int(harness.boundaries.size()).is_equal(2)
	for index: int in range(2):
		assert_str(harness.boundaries[index].fingerprint()).is_equal(
			straight.boundaries[index + 1].fingerprint()
		)
		assert_str(harness.boundaries[index].teaching_fingerprint()).is_equal(
			straight.boundaries[index + 1].teaching_fingerprint()
		)


func test_s03_resuming_replays_no_reward() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	runner.run(_setup(23, MatchLength.fixed_hands(3)))
	var mark: HandBoundary = _stored(runner.boundaries[0])
	assert_array(mark.consumed_cue_ids).is_not_empty()
	var harness: HandHarness = HandHarness.started(HandSetup.resuming(mark))
	harness.play_out()
	var granted: Array[StringName] = []
	for beat: CueBeat in harness.beats:
		for cue: NarrativeCue in beat.fresh:
			assert_bool(mark.consumed_cue_ids.has(cue.id)).is_false()
			assert_bool(granted.has(cue.id)).is_false()
			granted.append(cue.id)
	assert_array(granted).is_not_empty()
	# The ledger goes on from the carried one.
	var ledger: Array[StringName] = harness.boundaries[1].consumed_cue_ids
	assert_array(ledger.slice(0, mark.consumed_cue_ids.size())).is_equal(mark.consumed_cue_ids)
	assert_int(ledger.size()).is_equal(mark.consumed_cue_ids.size() + granted.size())


func test_s03_leaving_mid_hand_restarts_that_hand_from_the_same_deal() -> void:
	var straight: HandHarness = HandHarness.started(_setup(31, MatchLength.fixed_hands(2)))
	var whole: MatchResult = straight.play_out()
	var harness: HandHarness = HandHarness.started(_setup(31, MatchLength.fixed_hands(2)))
	# Hand 1 to its end, then into hand 2 until the queen has been taken.
	var guard: int = 0
	while (
		guard < 3000
		and not (
			harness.session.observe().hand_number == 2
			and not harness.session.observe().cue_ids.is_empty()
			and harness.session.observe().tricks_settled >= 6
		)
	):
		guard += 1
		if not harness.step():
			harness.act()
	assert_int(harness.session.observe().hand_number).is_equal(2)
	var seen: Array[StringName] = harness.session.observe().cue_ids
	var mark: HandBoundary = _stored(harness.session.boundary())
	harness.session.close()
	# The snapshot is the start of hand 2, with the cues already handed out.
	assert_int(mark.hands_played).is_equal(1)
	assert_int(mark.next_hand_number).is_equal(2)
	assert_array(mark.totals).is_equal(whole.hands[0].totals_after)
	assert_int(mark.random_state).is_equal(whole.hands[0].deal.random_after)
	for id: StringName in seen:
		assert_array(mark.consumed_cue_ids).contains([id])
	var again: HandHarness = HandHarness.started(HandSetup.resuming(mark))
	assert_int(again.session.observe().tricks_settled).is_equal(0)
	var rest: MatchResult = again.play_out()
	assert_str(rest.hands[0].deal.fingerprint()).is_equal(whole.hands[1].deal.fingerprint())
	assert_array(_hands(rest)).is_equal(_hands(whole, 1))
	# What was handed out before leaving is told again and not rewarded.
	for beat: CueBeat in again.beats:
		for cue: NarrativeCue in beat.fresh:
			assert_bool(seen.has(cue.id)).is_false()


func test_s03_what_was_taught_and_the_level_travel_in_the_snapshot() -> void:
	var setup: HandSetup = _setup(8, MatchLength.fixed_hands(3))
	setup.commentary = RULES
	var harness: HandHarness = HandHarness.started(setup)
	while harness.boundaries.is_empty():
		if not harness.step():
			harness.act()
	var mark: HandBoundary = _stored(harness.boundaries[0])
	harness.session.close()
	assert_int(harness.lines.count(LessonLine.INTRO_OBJECTIVE)).is_equal(1)
	var again: HandHarness = HandHarness.started(HandSetup.resuming(mark))
	assert_int(again.session.commentary()).is_equal(RULES)
	assert_array(again.session.introduced_concepts()).is_equal(mark.introduced_concepts)
	again.play_out()
	assert_int(again.lines.count(LessonLine.INTRO_OBJECTIVE)).is_equal(0)
	assert_int(again.lines.count(LessonLine.EXPLAIN_PASSING)).is_equal(0)
	# The learner silenced the table: the next snapshot says so.
	var quiet: HandHarness = HandHarness.started(HandSetup.resuming(mark))
	quiet.session.set_commentary(Commentary.Level.OFF)
	quiet.play_out()
	assert_int(quiet.boundaries[0].commentary).is_equal(Commentary.Level.OFF)


func test_g03_a_snapshot_restores_its_own_rules_not_the_installed_defaults() -> void:
	var setup: HandSetup = _setup(13, MatchLength.fixed_hands(3))
	setup.ruleset = HandTestSupport.ruleset_with(&"queen_of_spades_points", 7)
	setup.ruleset.moon = HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	setup.ruleset.target_score = 60
	var runner: HeartsRunner = HeartsRunner.new()
	var whole: MatchResult = runner.run(setup)
	assert_int(HeartsSettings.default_ruleset().queen_of_spades_points).is_equal(13)
	var mark: HandBoundary = _stored(runner.boundaries[0])
	var resumed: HandSetup = HandSetup.resuming(mark)
	var report: SetupReport = resumed.validate()
	assert_bool(report.is_ok()).is_true()
	assert_int(report.rules.queen_of_spades_points).is_equal(7)
	assert_int(report.rules.policies.moon).is_equal(HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER)
	assert_int(report.rules.policies.target_score).is_equal(60)
	assert_array(HeartsSettingsText.summary_keys(report.rules)).is_equal(
		HeartsSettingsText.summary_keys(HeartsSetup.snapshot_of(setup.ruleset))
	)
	var rest: MatchResult = HeartsRunner.new().run(resumed)
	assert_array(rest.totals).is_equal(whole.totals)
	# A snapshot written by another version is restored from its own values.
	var data: Dictionary = runner.boundaries[0].to_data()
	data["implementation"] = "0.9.9"
	assert_array(_errors(data)).is_empty()


func test_g03_a_snapshot_of_another_schema_is_refused_whole() -> void:
	# Schema 1, the first draft of v0.3, is refused like any other.
	for schema: Variant in [1, 2, 4, 0, "3", null, 3.5]:
		var data: Dictionary = _data()
		data["schema"] = schema
		assert_array(_errors(data)).contains_exactly([Hearts.SetupError.SNAPSHOT_UNKNOWN_SCHEMA])
	var missing: Dictionary = _data()
	missing.erase("schema")
	assert_array(_errors(missing)).contains_exactly([Hearts.SetupError.SNAPSHOT_UNKNOWN_SCHEMA])
	assert_array(_errors({})).contains_exactly([Hearts.SetupError.SNAPSHOT_UNKNOWN_SCHEMA])
	# Nothing is dealt, shown or said for it.
	var unknown: Dictionary = _data()
	unknown["schema"] = 1
	var harness: HandHarness = HandHarness.started(
		HandSetup.resuming(HandBoundary.from_data(unknown))
	)
	assert_bool(harness.setup.is_ok()).is_false()
	assert_array(harness.table.calls).is_empty()
	assert_array(harness.lines.calls).is_empty()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.IDLE)


func test_g03_rules_this_version_does_not_know_are_refused_by_name() -> void:
	var revision: Dictionary = _data()
	revision["rules"]["revision"] = 2
	assert_array(_errors(revision)).contains_exactly([Hearts.SetupError.UNKNOWN_REVISION])
	var ruleset: Dictionary = _data()
	ruleset["rules"]["ruleset_id"] = "hearts.future"
	assert_array(_errors(ruleset)).contains_exactly([Hearts.SetupError.UNKNOWN_RULESET_ID])
	var policy: Dictionary = _data()
	policy["rules"]["moon"] = 9
	var report: SetupReport = HandSetup.resuming(HandBoundary.from_data(policy)).validate()
	assert_array(report.errors).contains_exactly([Hearts.SetupError.POLICY_UNKNOWN])
	assert_str(String(report.issues[0].setting)).is_equal("moon")
	var unset: Dictionary = _data()
	unset["rules"]["pass_cycle"] = 0
	assert_array(_errors(unset)).contains_exactly([Hearts.SetupError.POLICY_UNSET])


func test_g03_a_damaged_snapshot_is_refused_and_never_repaired() -> void:
	var breaks: Dictionary[String, Variant] = {
		"totals": [1, 2, 3],
		"starting_totals": "0,0,0,0",
		"random_state": -4,
		"next_hand_number": 0,
		"hands_played": 1.5,
		"seed": "five",
		"match_id": "",
		"resumable": 1,
		"match_over": "no",
		"reviewed": 1,
		"visibility": 3,
		"length": [2, 3],
		"introduced_concepts": ["hearts.objective", "hearts.unknown"],
		"consumed_cue_ids": ["a", "a"],
		"last_sole_leader": 4,
		"deepest_margins": [0, 0, 0, 5],
		"thresholds": {"major_reversal_swing": -1, "comeback_deficit": 0, "standout_points": 3},
		"praise": {"variants": [3, 1, 3], "per_hand": 1, "count": 0, "last": [0, 0, 0]},
		"rules": "standard",
		"implementation": 3,
	}
	for field: String in breaks:
		var data: Dictionary = _data()
		data[field] = breaks[field]
		var mark: HandBoundary = HandBoundary.from_data(data)
		(
			assert_array(mark.problems)
			. override_failure_message("%s=%s was accepted" % [field, breaks[field]])
			. contains([Hearts.SetupError.SNAPSHOT_INVALID])
		)
		# The field at fault is named, a part's own field by its own name.
		var parts: Dictionary[String, String] = {
			"thresholds": "major_reversal_swing", "praise": "variants"
		}
		var named: String = parts.get(field, field)
		assert_array(Array(mark.problem_fields)).contains([named])
		assert_bool(HandSetup.resuming(mark).validate().is_ok()).is_false()
		var absent: Dictionary = _data()
		absent.erase(field)
		assert_array(_errors(absent)).contains([Hearts.SetupError.SNAPSHOT_INVALID])
	var praise_breaks: Dictionary[String, Variant] = {
		"variants": [3, 3],
		"per_hand": -1,
		"count": "two",
		"last": [0, 0, 7],
	}
	for field: String in praise_breaks:
		var data: Dictionary = _data()
		data["praise"][field] = praise_breaks[field]
		assert_array(_errors(data)).contains([Hearts.SetupError.SNAPSHOT_INVALID])
		assert_array(Array(HandBoundary.from_data(data).problem_fields)).contains([field])
		var absent: Dictionary = _data()
		var praise: Dictionary = absent["praise"]
		praise.erase(field)
		assert_array(_errors(absent)).contains([Hearts.SetupError.SNAPSHOT_INVALID])
	var no_standout: Dictionary = _data()
	var thresholds: Dictionary = no_standout["thresholds"]
	thresholds.erase("standout_points")
	assert_array(_errors(no_standout)).contains([Hearts.SetupError.SNAPSHOT_INVALID])
	var profile: Dictionary = _data()
	profile["profiles"] = [1, 2, 9, 1]
	assert_array(_errors(profile)).contains([Hearts.SetupError.INVALID_PROFILE])
	var level: Dictionary = _data()
	level["commentary"] = 0
	assert_array(_errors(level)).contains([Hearts.SetupError.INVALID_COMMENTARY])
	var kind: Dictionary = _data()
	kind["length"] = {"kind": 7, "hand_count": 3}
	assert_array(_errors(kind)).contains([Hearts.SetupError.SNAPSHOT_INVALID])


func test_s03_a_finished_or_unseeded_match_cannot_be_resumed() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	runner.run(_setup(5, MatchLength.fixed_hands(2)))
	var last: HandBoundary = runner.boundaries[1]
	assert_bool(last.match_over).is_true()
	assert_array(HandSetup.resuming(last).validate().errors).contains_exactly(
		[Hearts.SetupError.SNAPSHOT_MATCH_OVER]
	)
	var dealt: HandHarness = HandHarness.started(
		HandSetup.from_deal(HandTestSupport.standard_ruleset(), HandTestSupport.moon_deal(), OPEN)
	)
	var start: HandBoundary = dealt.session.boundary()
	assert_bool(start.resumable).is_false()
	assert_array(HandSetup.resuming(start).validate().errors).contains_exactly(
		[Hearts.SetupError.SNAPSHOT_NOT_RESUMABLE]
	)
	assert_bool(HandSetup.resuming(null).validate().is_ok()).is_false()
	assert_object(HandHarness.new().session.boundary()).is_null()


func test_a_host_may_restart_or_close_from_inside_the_snapshot_signal() -> void:
	var harness: HandHarness = HandHarness.started(_setup(5, MatchLength.fixed_hands(2)))
	harness.session.hand_completed.connect(
		func(_mark: HandBoundary) -> void: harness.session.close(), CONNECT_ONE_SHOT
	)
	harness.play_out()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.CLOSED)
	assert_array(harness.results).is_empty()
	assert_int(harness.table.shown.size()).is_equal(1)


## H3 of the v0.3 review. Whether a match is over follows from its length,
## the hands played and the totals. A flag that says otherwise is damage.
func test_h3_a_finished_match_is_not_reopened_by_a_flipped_flag() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	var whole: MatchResult = runner.run(_setup(5, MatchLength.fixed_hands(3)))
	var data: Dictionary = runner.boundaries[2].to_data()
	assert_bool(data["match_over"]).is_true()
	data["match_over"] = false
	var mark: HandBoundary = _stored_data(data)
	assert_array(mark.problems).contains_exactly([Hearts.SetupError.SNAPSHOT_INVALID])
	assert_array(Array(mark.problem_fields)).contains_exactly(["match_over"])
	var harness: HandHarness = HandHarness.started(HandSetup.resuming(mark))
	assert_bool(harness.setup.is_ok()).is_false()
	assert_array(harness.table.calls).is_empty()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.IDLE)
	assert_object(HeartsRunner.new().run(HandSetup.resuming(mark))).is_null()
	assert_int(whole.hands.size()).is_equal(3)
	# The same for a snapshot changed in memory and never stored.
	var held: HandBoundary = runner.boundaries[2]
	held.match_over = false
	assert_array(HandSetup.resuming(held).validate().errors).contains_exactly_in_any_order(
		[Hearts.SetupError.SNAPSHOT_INVALID, Hearts.SetupError.SNAPSHOT_MATCH_OVER]
	)
	# And the other way: a match with a hand to go is not called over.
	var early: Dictionary = runner.boundaries[0].to_data()
	early["match_over"] = true
	assert_array(_stored_data(early).problems).contains_exactly(
		[Hearts.SetupError.SNAPSHOT_INVALID]
	)


func test_h3_the_flag_is_checked_for_every_length() -> void:
	# One hand: over once it is played.
	var one: HeartsRunner = HeartsRunner.new()
	one.run(_setup(5, MatchLength.one_hand()))
	var done: Dictionary = one.boundaries[0].to_data()
	done["match_over"] = false
	assert_array(_stored_data(done).problems).contains([Hearts.SetupError.SNAPSHOT_INVALID])
	# To a target: over once a hand is played and a total has reached it.
	var setup: HandSetup = _setup(5, MatchLength.to_target())
	setup.ruleset.target_score = 40
	var runner: HeartsRunner = HeartsRunner.new()
	runner.run(setup)
	assert_int(runner.boundaries.size()).is_greater(1)
	for index: int in range(runner.boundaries.size()):
		var written: HandBoundary = runner.boundaries[index]
		assert_array(_stored(written).problems).is_empty()
		var flipped: Dictionary = written.to_data()
		flipped["match_over"] = not written.match_over
		assert_array(_stored_data(flipped).problems).contains_exactly(
			[Hearts.SetupError.SNAPSHOT_INVALID]
		)
