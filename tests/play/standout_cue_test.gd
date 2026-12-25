# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The standout_play cue and the praise line it may earn, through the game
## and through a session. N01: praise comes only from the judge. N02: with
## hands concealed nothing an audience is given names a card the learner
## still holds. S03: a restart or a resume grants nothing twice.

const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const CONCEALED: Hearts.Visibility = Hearts.Visibility.CONCEALED
const OFF: Commentary.Level = Commentary.Level.OFF
const RULES: Commentary.Level = Commentary.Level.RULES
const FULL: Commentary.Level = Commentary.Level.FULL
const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER
const STANDOUT: StringName = NarrativeCue.STANDOUT_PLAY
## In the match of TWO_HANDS.
const FIRST_OF_TWO: String = "hearts.match/hand1/trick5/standout_play"
const QUEEN_CUE: String = "hearts.match/hand1/trick9/standout_play"


func _result(seed_value: int, visibility: Hearts.Visibility, hands: int = 1) -> MatchResult:
	return StandoutScript.headless(StandoutScript.setup(seed_value, visibility, OFF, hands))


func _speakers(lines: Array[LessonLine]) -> Array[String]:
	var found: Array[String] = []
	for line: LessonLine in lines:
		found.append("%s %s" % [Hearts.speaker_key(line.speaker), line.key])
	return found


func _kinds(cues: Array[NarrativeCue]) -> Array[String]:
	var kinds: Array[String] = []
	for cue: NarrativeCue in cues:
		kinds.append(String(cue.kind))
	return kinds


func _beat_with(harness: HandHarness, id: String, from: int = 0) -> CueBeat:
	for beat: CueBeat in harness.beats.slice(from):
		if beat.ids().has(StringName(id)):
			return beat
	return null


func test_the_cue_carries_the_judgment_as_skill_credit() -> void:
	var cues: Array[NarrativeCue] = StandoutScript.standouts(
		_result(StandoutScript.QUEEN_DISCARD, OPEN)
	)
	assert_int(cues.size()).is_equal(1)
	var cue: NarrativeCue = cues[0]
	(
		assert_dict(cue.to_data())
		. is_equal(
			{
				"version": 1,
				"id": QUEEN_CUE,
				"kind": "standout_play",
				"subject": "learner",
				"audience": "public",
				"release": "after_trick",
				"evidence": "seat_view",
				"unit": "points",
				"penalty": 0,
				"cards": ["QS", "TH"],
				"seats": [],
				"related": ["queen_taken"],
				"skill_credit":
				{
					"basis": "exact",
					"objective": "penalty_points_shed",
					"case": "discard_penalty",
					"points": 13,
					"threshold": 3,
					"chosen": "QS",
					"compared_count": 4,
					"compared_with": ["KC", "7D", "JD", "AS"],
				},
			}
		)
	)
	assert_bool(cue.has_skill_credit).is_true()
	assert_bool(cue.is_minor).is_false()
	assert_int(cue.subject).is_equal(LEARNER)
	assert_int(cue.release).is_equal(NarrativeCue.Release.AFTER_TRICK)
	assert_int(cue.evidence).is_equal(NarrativeCue.Evidence.SEAT_VIEW)
	assert_bool(cue.verdict.is_standout).is_true()
	assert_str(HandTestSupport.ids(cue.verdict.alternatives)).is_equal("KC 7D JD AS")


func test_every_other_cue_still_carries_no_skill_credit() -> void:
	var standouts: int = 0
	for seed_value: int in [6, 16, 19, 25, 42]:
		for cue: NarrativeCue in _result(seed_value, OPEN, 3).cues:
			if cue.kind == STANDOUT:
				standouts += 1
				assert_bool(cue.has_skill_credit).is_true()
				assert_int(cue.subject).is_equal(LEARNER)
				continue
			assert_bool(cue.has_skill_credit).is_false()
			assert_object(cue.verdict).is_null()
			assert_bool(cue.to_data()["skill_credit"] == null).is_true()
			assert_int(cue.audience).is_equal(NarrativeCue.Audience.PUBLIC)
			assert_array(cue.related).not_contains([STANDOUT])
	assert_int(standouts).is_greater(4)


func test_n02_a_concealed_cue_is_for_the_learner_and_names_no_held_card() -> void:
	for seed_value: int in [6, 16, 19]:
		var shown: Array[NarrativeCue] = StandoutScript.standouts(_result(seed_value, OPEN))
		var hidden: Array[NarrativeCue] = StandoutScript.standouts(_result(seed_value, CONCEALED))
		assert_int(hidden.size()).is_equal(shown.size())
		for index: int in range(hidden.size()):
			var cue: NarrativeCue = hidden[index]
			var open_cue: NarrativeCue = shown[index]
			# The same judgment under the same ID in both modes.
			assert_str(String(cue.id)).is_equal(String(open_cue.id))
			assert_str(cue.fingerprint()).is_equal(open_cue.fingerprint())
			assert_int(open_cue.audience).is_equal(NarrativeCue.Audience.PUBLIC)
			assert_int(cue.audience).is_equal(NarrativeCue.Audience.LEARNER)
			var data: Dictionary = cue.to_data()
			var audience: String = data["audience"]
			assert_str(audience).is_equal("learner")
			var credit: Dictionary = data["skill_credit"]
			var named: Array = credit["compared_with"]
			var counted: int = credit["compared_count"]
			assert_array(named).is_empty()
			assert_int(counted).is_equal(cue.verdict.alternatives.size())
			var open_credit: Dictionary = open_cue.to_data()["skill_credit"]
			var open_named: Array = open_credit["compared_with"]
			assert_int(open_named.size()).is_equal(cue.verdict.alternatives.size())
			# No card of the plain data is one the learner still holds.
			var text: String = JSON.stringify(data)
			assert_bool(cue.verdict.alternatives.is_empty()).is_false()
			for held: PlayingCard in cue.verdict.alternatives:
				assert_str(text).not_contains('"%s"' % held.id)
				assert_str(JSON.stringify(open_cue.to_data())).contains('"%s"' % held.id)
			# The cards it does name were played to the trick.
			assert_array(cue.cards).is_equal([cue.verdict.chosen, cue.verdict.winning])


func test_the_cue_id_is_stable_and_names_no_seed() -> void:
	var seed_value: int = StandoutScript.QUEEN_DISCARD
	var seeded: MatchResult = _result(seed_value, CONCEALED)
	assert_str(String(StandoutScript.standouts(seeded)[0].id)).is_equal(QUEEN_CUE)
	for id: StringName in seeded.cue_ids:
		assert_str(String(id)).starts_with("hearts.match/hand1/")
		assert_str(String(id)).not_contains("seed")
	# The same cards under another private identity raise the same cues.
	var twin_setup: HandSetup = HandSetup.from_deal(
		HandTestSupport.standard_ruleset(),
		DealTestSupport.renamed_deal(seeded.hands[0].deal, &"another.private.name"),
		CONCEALED
	)
	twin_setup.profiles = ProfileAssignment.teaching()
	var twin: MatchResult = HeartsRunner.new().run(twin_setup)
	assert_array(twin.cue_ids).is_equal(seeded.cue_ids)
	# And the same match played twice says the same.
	assert_str(_result(seed_value, CONCEALED).fingerprint()).is_equal(seeded.fingerprint())


func test_zero_switches_the_cue_off_and_a_higher_threshold_drops_the_small_one() -> void:
	var two: MatchResult = _result(StandoutScript.TWO_IN_A_HAND, OPEN)
	var found: Array[String] = []
	for cue: NarrativeCue in StandoutScript.standouts(two):
		found.append("%s %d" % [cue.id, cue.verdict.points])
	(
		assert_array(found)
		. is_equal(
			[
				"hearts.match/hand1/trick5/standout_play 3",
				"hearts.match/hand1/trick7/standout_play 13",
			]
		)
	)
	var strict: HandSetup = StandoutScript.setup(StandoutScript.TWO_IN_A_HAND, OPEN, OFF)
	strict.cue_thresholds = CueThresholds.of(0, 0, 4)
	var fewer: MatchResult = StandoutScript.headless(strict)
	assert_int(StandoutScript.standouts(fewer).size()).is_equal(1)
	assert_int(StandoutScript.standouts(fewer)[0].verdict.threshold).is_equal(4)
	var off: HandSetup = StandoutScript.setup(StandoutScript.TWO_IN_A_HAND, OPEN, OFF)
	off.cue_thresholds = CueThresholds.of(0, 0, 0)
	var none: MatchResult = StandoutScript.headless(off)
	assert_bool(none.has_cue(STANDOUT)).is_false()
	# The threshold decides what is said about the game, never the game.
	assert_array(none.totals).is_equal(two.totals)
	assert_str(HandTestSupport.ids(none.hands[0].actions[20].cards)).is_equal(
		HandTestSupport.ids(two.hands[0].actions[20].cards)
	)


func test_the_session_raises_the_cues_the_headless_run_raises() -> void:
	for visibility: Hearts.Visibility in [OPEN, CONCEALED]:
		var harness: HandHarness = StandoutScript.played(
			StandoutScript.TWO_HANDS, visibility, FULL, 3
		)
		var shown: MatchResult = harness.results[0]
		var headless: MatchResult = _result(StandoutScript.TWO_HANDS, visibility, 3)
		assert_str(shown.fingerprint()).is_equal(headless.fingerprint())
		assert_int(StandoutScript.standouts(shown).size()).is_equal(2)


func test_the_beat_is_released_after_the_trick_and_leads_with_the_standout() -> void:
	var harness: HandHarness = StandoutScript.played(StandoutScript.QUEEN_DISCARD, OPEN)
	var beat: CueBeat = _beat_with(harness, QUEEN_CUE)
	assert_object(beat).is_not_null()
	assert_int(beat.release).is_equal(NarrativeCue.Release.AFTER_TRICK)
	# One beat for the trick: the judgment first, the queen with it.
	assert_array(_kinds(beat.cues)).is_equal(["standout_play", "queen_taken"])
	assert_str(String(beat.headline.kind)).is_equal("standout_play")
	assert_array(beat.fresh).is_equal(beat.cues)
	assert_array(beat.cues[0].related).is_equal([NarrativeCue.QUEEN_TAKEN])
	# The queen's cue is public in every mode and does not name the other.
	assert_array(beat.cues[1].related).is_empty()
	# One line of praise, after the ninth trick's result and before the
	# next card is played.
	var praise: Array[LessonLine] = StandoutScript.praise_lines(harness)
	assert_int(praise.size()).is_equal(1)
	var at: int = harness.lines.lines.find(praise[0])
	assert_int(harness.lines.plays_before[at]).is_equal(36)
	var earlier: LessonLine = harness.lines.lines[at - 1]
	assert_str(String(earlier.key)).is_equal("result_trick_taken")
	assert_bool(earlier.trick_result.queen_of_spades_taken()).is_true()
	assert_int(harness.table.collected.size()).is_equal(13)


func test_the_praise_line_is_typed_and_its_fallback_states_the_evidence() -> void:
	var harness: HandHarness = StandoutScript.played(StandoutScript.QUEEN_DISCARD, OPEN)
	var line: LessonLine = StandoutScript.praise_lines(harness)[0]
	assert_str(String(line.key)).is_equal("praise_standout_1")
	assert_int(line.variant).is_equal(1)
	assert_int(line.speaker).is_equal(Hearts.Speaker.WILLIAM)
	assert_bool(line.awaits_advance).is_true()
	assert_bool(line.is_praise()).is_true()
	assert_int(line.seat).is_equal(LEARNER)
	assert_str(String(line.card.id)).is_equal("QS")
	assert_object(line.standout).is_same(harness.results[0].cues_of(STANDOUT)[0].verdict)
	assert_array(_kinds(line.cues)).is_equal(["standout_play", "queen_taken"])
	# With every hand face up the card it was compared with is raised.
	assert_str(HandTestSupport.ids(line.cards)).is_equal("KC")
	assert_str(line.rule_text).is_equal(
		(
			"You had no hearts and discarded the queen of spades. A discard cannot"
			+ " win the trick, so its 13 points went to another seat."
		)
	)
	# No adjective in the factual text of any line of the run.
	for said: LessonLine in harness.lines.lines:
		for word: String in ["well played", "clever", "best", "good", "nice", "sharp", "correct"]:
			assert_str(said.rule_text.to_lower()).not_contains(word)


func test_h02_praise_is_said_at_the_full_level_only() -> void:
	var counts: Array[int] = []
	var cues: Array[Array] = []
	for level: Commentary.Level in Commentary.levels():
		var harness: HandHarness = StandoutScript.played(StandoutScript.QUEEN_DISCARD, OPEN, level)
		counts.append(StandoutScript.praise_lines(harness).size())
		cues.append(harness.results[0].cue_ids)
		assert_object(_beat_with(harness, QUEEN_CUE)).is_not_null()
	assert_array(counts).is_equal([0, 0, 1])
	# The cue is raised at every level: the level decides only the words.
	assert_array(cues[0]).is_equal(cues[2])
	assert_array(cues[1]).is_equal(cues[2])


func test_h02_off_makes_the_port_calls_it_made_before_the_judge() -> void:
	var seed_value: int = StandoutScript.TWO_IN_A_HAND
	var judged: HandHarness = StandoutScript.played(seed_value, CONCEALED, OFF)
	var script: Array[HandAction] = StandoutScript.learner_actions(judged.results[0])
	var unjudged_setup: HandSetup = StandoutScript.setup(seed_value, CONCEALED, OFF)
	unjudged_setup.cue_thresholds = CueThresholds.of(0, 0, 0)
	var unjudged: HandHarness = HandHarness.started(unjudged_setup)
	StandoutScript.follow(unjudged, script)
	assert_int(StandoutScript.standouts(judged.results[0]).size()).is_equal(2)
	assert_bool(unjudged.results[0].has_cue(STANDOUT)).is_false()
	assert_int(judged.audience.entries.size()).is_greater(150)
	assert_int(judged.audience.first_difference(unjudged.audience)).is_equal(-1)
	assert_array(judged.table.calls).is_equal(unjudged.table.calls)
	assert_array(judged.lines.calls).is_equal(unjudged.lines.calls)


func test_a_hand_hears_one_praise_unless_the_host_allows_more() -> void:
	var seed_value: int = StandoutScript.TWO_IN_A_HAND
	var usual: HandHarness = StandoutScript.played(seed_value, OPEN)
	assert_int(StandoutScript.standouts(usual.results[0]).size()).is_equal(2)
	assert_array(_speakers(StandoutScript.praise_lines(usual))).is_equal(
		["william praise_standout_1"]
	)
	assert_str(String(StandoutScript.praise_lines(usual)[0].card.id)).is_equal("3H")
	var script: Array[HandAction] = StandoutScript.learner_actions(usual.results[0])
	var generous_setup: HandSetup = StandoutScript.setup(seed_value, OPEN)
	generous_setup.praise_voices = PraiseVoices.of([3, 3, 3], 2)
	var generous: HandHarness = HandHarness.started(generous_setup)
	StandoutScript.follow(generous, script.duplicate())
	assert_array(_speakers(StandoutScript.praise_lines(generous))).is_equal(
		["william praise_standout_1", "emily praise_standout_1"]
	)
	var silent_setup: HandSetup = StandoutScript.setup(seed_value, OPEN)
	silent_setup.praise_voices = PraiseVoices.of([3, 3, 3], 0)
	var silent: HandHarness = HandHarness.started(silent_setup)
	StandoutScript.follow(silent, script.duplicate())
	assert_array(StandoutScript.praise_lines(silent)).is_empty()
	# The cues are the same whatever is said about them.
	assert_array(silent.results[0].cue_ids).is_equal(usual.results[0].cue_ids)
	assert_array(generous.results[0].cue_ids).is_equal(usual.results[0].cue_ids)


func test_the_bots_take_turns_across_hands_and_the_snapshot_keeps_count() -> void:
	var harness: HandHarness = StandoutScript.played(StandoutScript.TWO_HANDS, OPEN, FULL, 3)
	assert_array(_speakers(StandoutScript.praise_lines(harness))).is_equal(
		["william praise_standout_1", "emily praise_standout_1"]
	)
	assert_int(harness.boundaries[0].praise_count).is_equal(1)
	assert_array(harness.boundaries[0].praise_last).is_equal([1, 0, 0])
	assert_int(harness.boundaries[2].praise_count).is_equal(2)
	assert_array(harness.boundaries[2].praise_last).is_equal([1, 1, 0])


func test_s03_a_restart_tells_the_cue_again_and_praises_once() -> void:
	var seed_value: int = StandoutScript.QUEEN_DISCARD
	var script: Array[HandAction] = StandoutScript.learner_actions(_result(seed_value, OPEN))
	var harness: HandHarness = HandHarness.started(StandoutScript.setup(seed_value, OPEN))
	var todo: Array[HandAction] = script.duplicate()
	assert_bool(StandoutScript.follow_to_praise(harness, todo)).is_true()
	assert_bool(_beat_with(harness, QUEEN_CUE).fresh.has(_beat_with(harness, QUEEN_CUE).headline))
	harness.lines.advance()
	harness.play_to_score()
	var beats_before: int = harness.beats.size()
	harness.session.restart()
	assert_array(harness.session.observe().cue_ids).is_empty()
	var result: MatchResult = StandoutScript.follow(harness, script.duplicate())
	assert_object(result).is_not_null()
	assert_bool(result.has_cue(STANDOUT)).is_true()
	# The same play under the same ID: in the beat, not fresh, not praised.
	var again: CueBeat = _beat_with(harness, QUEEN_CUE, beats_before)
	assert_object(again).is_not_null()
	assert_str(String(again.headline.kind)).is_equal("standout_play")
	assert_array(again.fresh).is_empty()
	assert_int(StandoutScript.praise_lines(harness).size()).is_equal(1)
	assert_int(result.boundary.praise_count).is_equal(1)
	assert_int(result.boundary.consumed_cue_ids.count(StringName(QUEEN_CUE))).is_equal(1)


func test_s03_a_resume_tells_the_cue_again_and_the_turns_go_on() -> void:
	var seed_value: int = StandoutScript.TWO_HANDS
	var script: Array[HandAction] = StandoutScript.learner_actions(_result(seed_value, OPEN, 3))
	var first: HandHarness = HandHarness.started(StandoutScript.setup(seed_value, OPEN, FULL, 3))
	var todo: Array[HandAction] = script.duplicate()
	assert_bool(StandoutScript.follow_to_praise(first, todo)).is_true()
	first.lines.advance()
	# The host leaves in the middle of hand 1, after the praise.
	var text: String = JSON.stringify(first.session.boundary().to_data())
	first.session.close()
	var parsed: Dictionary = JSON.parse_string(text)
	var mark: HandBoundary = HandBoundary.from_data(parsed)
	assert_array(mark.problems).is_empty()
	assert_int(mark.praise_count).is_equal(1)
	assert_array(mark.praise_last).is_equal([1, 0, 0])
	assert_array(mark.consumed_cue_ids).contains([StringName(FIRST_OF_TWO)])
	var resumed: HandHarness = HandHarness.started(HandSetup.resuming(mark))
	assert_bool(resumed.setup.is_ok()).is_true()
	var result: MatchResult = StandoutScript.follow(resumed, script.duplicate())
	assert_object(result).is_not_null()
	# Hand 1 is dealt again: its standout is told, not fresh, not praised.
	var again: CueBeat = _beat_with(resumed, FIRST_OF_TWO)
	assert_object(again).is_not_null()
	assert_array(again.fresh).is_empty()
	# Hand 2's is new, and it is Emily's turn.
	var second: CueBeat = _beat_with(resumed, "hearts.match/hand2/trick10/standout_play")
	assert_int(second.fresh.size()).is_equal(2)
	assert_array(_speakers(StandoutScript.praise_lines(resumed))).is_equal(
		["emily praise_standout_1"]
	)
	assert_int(result.boundary.praise_count).is_equal(2)
	assert_array(result.boundary.praise_last).is_equal([1, 1, 0])


func test_a_skipped_praise_is_not_counted_and_the_same_bot_is_asked_next() -> void:
	var seed_value: int = StandoutScript.TWO_HANDS
	var script: Array[HandAction] = StandoutScript.learner_actions(_result(seed_value, OPEN, 3))
	var harness: HandHarness = HandHarness.started(StandoutScript.setup(seed_value, OPEN, FULL, 3))
	var todo: Array[HandAction] = script.duplicate()
	# The learner hurries through the fifth trick of hand 1.
	var guard: int = 0
	while harness.table.collected.size() < 4 and guard < 2000:
		guard += 1
		StandoutScript.step(harness, todo)
	while harness.phase() != HandObservation.Phase.LEARNER_INPUT and guard < 4000:
		guard += 1
		StandoutScript.step(harness, todo)
	StandoutScript.step(harness, todo)
	harness.session.skip_to_learner()
	var result: MatchResult = StandoutScript.follow(harness, todo)
	assert_int(StandoutScript.standouts(result).size()).is_equal(2)
	assert_array(_speakers(StandoutScript.praise_lines(harness))).is_equal(
		["william praise_standout_1"]
	)
	assert_str(String(StandoutScript.praise_lines(harness)[0].card.id)).is_equal("QS")
	assert_int(result.boundary.praise_count).is_equal(1)


func test_n02_a_concealed_praise_raises_nothing_and_names_no_held_card() -> void:
	for seed_value: int in [6, 16, 19]:
		var harness: HandHarness = StandoutScript.played(seed_value, CONCEALED)
		var praise: Array[LessonLine] = StandoutScript.praise_lines(harness)
		assert_int(praise.size()).is_equal(1)
		var line: LessonLine = praise[0]
		assert_array(line.cards).is_empty()
		var kept: StandoutVerdict = harness.results[0].cues_of(STANDOUT)[0].verdict
		assert_array(kept.alternatives).is_not_empty()
		assert_array(line.standout.alternatives).is_empty()
		for held: PlayingCard in kept.alternatives:
			assert_str(line.rule_text).not_contains(HeartsRuleText.card_phrase(held))
		# The open run of the same game raises the card and may name it.
		var open_line: LessonLine = (
			StandoutScript.praise_lines(StandoutScript.played(seed_value, OPEN))[0]
		)
		assert_array(open_line.cards).is_equal([open_line.standout.alternative])
		assert_str(String(open_line.key)).is_equal(String(line.key))
		assert_int(open_line.speaker).is_equal(line.speaker)
	var ducked: LessonLine = StandoutScript.praise_lines(StandoutScript.played(6, CONCEALED))[0]
	assert_str(ducked.rule_text).is_equal(
		(
			"You played the three of diamonds under the four of diamonds. A higher diamond"
			+ " in your hand would have taken the trick and the 13 points already in it."
		)
	)
	var shown: LessonLine = StandoutScript.praise_lines(StandoutScript.played(6, OPEN))[0]
	assert_str(shown.rule_text).is_equal(
		(
			"You played the three of diamonds under the four of diamonds. The five of"
			+ " diamonds would have taken the trick and the 13 points already in it."
		)
	)


func test_setup_refuses_praise_settings_it_cannot_use() -> void:
	var refused: Array[PraiseVoices] = [
		PraiseVoices.of([3, 1, 3]),
		PraiseVoices.of([3, 3, 5]),
		PraiseVoices.of([3, 3]),
		PraiseVoices.of([3, 3, 3], -1),
		null,
	]
	for voices: PraiseVoices in refused:
		var setup: HandSetup = HandTestSupport.seeded(3)
		setup.praise_voices = voices
		assert_array(setup.validate().errors).contains_exactly([Hearts.SetupError.INVALID_PRAISE])
	for voices: PraiseVoices in [PraiseVoices.of([2, 0, 4]), PraiseVoices.of([0, 0, 0], 3)]:
		var setup: HandSetup = HandTestSupport.seeded(3)
		setup.praise_voices = voices
		assert_bool(setup.validate().is_ok()).is_true()
	var carried: HandSetup = HandTestSupport.seeded(3)
	carried.praise_last = [1, 9, 0]
	assert_array(carried.validate().errors).contains_exactly([Hearts.SetupError.INVALID_PRAISE])
	var threshold: HandSetup = HandTestSupport.seeded(3)
	threshold.cue_thresholds = CueThresholds.of(0, 0, -1)
	assert_array(threshold.validate().errors).contains_exactly(
		[Hearts.SetupError.INVALID_THRESHOLD]
	)
	assert_int(CueThresholds.new().standout_points).is_equal(3)
