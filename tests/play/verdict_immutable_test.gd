# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## A verdict and a cue are facts once the game has recorded them. A host
## that is handed one cannot change what the session then says, what the
## match result records or what a fingerprint compares. J5 of the judge
## review.

const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const SEED: int = StandoutScript.QUEEN_DISCARD


func _meddle(beat: CueBeat) -> void:
	for cue: NarrativeCue in beat.cues:
		cue.with_penalty(99).with_margins(-99, 99)
		var none: Array[StringName] = []
		cue.relate(none)
		if not cue.has_skill_credit:
			continue
		var verdict: StandoutVerdict = cue.verdict
		verdict.points = 99
		verdict.chosen_points = 99
		verdict.table_points = 99
		verdict.legal_count = 99
		verdict.last_to_play = not verdict.last_to_play
		verdict.objective = StandoutVerdict.Objective.TRICK_POINTS_AVOIDED
		verdict.case = StandoutVerdict.Case.DUCK_UNDER
		verdict.declined = StandoutVerdict.Declined.FORCED
		verdict.alternative = PlayingCard.from_id(&"2C")
		verdict.winning = PlayingCard.from_id(&"2C")
		verdict.alternatives = []
		verdict.alternatives.clear()
		verdict.alternatives.append(PlayingCard.from_id(&"2C"))


func test_j5_a_host_cannot_change_a_verdict_it_was_handed() -> void:
	var untouched: HandHarness = StandoutScript.played(SEED, OPEN)
	var script: Array[HandAction] = StandoutScript.learner_actions(untouched.results[0])
	var harness: HandHarness = HandHarness.started(StandoutScript.setup(SEED, OPEN))
	harness.session.cues_released.connect(_meddle)
	var result: MatchResult = StandoutScript.follow(harness, script)
	assert_object(result).is_not_null()
	var expected: NarrativeCue = untouched.results[0].cues_of(NarrativeCue.STANDOUT_PLAY)[0]
	var cue: NarrativeCue = result.cues_of(NarrativeCue.STANDOUT_PLAY)[0]
	assert_int(cue.verdict.points).is_equal(13)
	assert_bool(cue.verdict.is_standout).is_true()
	assert_str(cue.verdict.fingerprint()).is_equal(expected.verdict.fingerprint())
	assert_str(JSON.stringify(cue.to_data())).is_equal(JSON.stringify(expected.to_data()))
	for index: int in range(result.cues.size()):
		assert_str(result.cues[index].fingerprint()).is_equal(
			untouched.results[0].cues[index].fingerprint()
		)
	assert_str(result.hands[0].fingerprint()).is_equal(untouched.results[0].hands[0].fingerprint())
	# The praise that followed states the real evidence.
	var said: LessonLine = StandoutScript.praise_lines(harness)[0]
	var meant: LessonLine = StandoutScript.praise_lines(untouched)[0]
	assert_str(said.rule_text).is_equal(meant.rule_text)
	assert_str(said.rule_text).contains("13 points")
	assert_array(said.cards).is_equal(meant.cards)


func test_j5_a_verdict_is_closed_once_the_judge_returns_it() -> void:
	var seen: SeatObservation = ProfileFixture.observation(
		Hearts.Seat.LEARNER,
		"5C KC 4S 8H",
		["W:2C E:TC L:AC J:6C", "L:3D J:KD W:2H E:4D", "J:5D W:3H E:AD L:6D"],
		"J:9C W:QS E:JC"
	)
	var rules: HeartsRulesSnapshot = HeartsSetup.snapshot_of(HandTestSupport.standard_ruleset())
	var verdict: StandoutVerdict = StandoutJudge.judge(seen, PlayingCard.from_id(&"5C"), rules, 3)
	var as_judged: String = verdict.fingerprint()
	verdict.points = 1
	verdict.declined = StandoutVerdict.Declined.FORCED
	verdict.alternatives.clear()
	assert_str(verdict.fingerprint()).is_equal(as_judged)
	assert_bool(verdict.is_standout).is_true()
	assert_int(verdict.compared_count).is_equal(1)
	# The copy for a concealed audience names no held card and is closed too.
	var shown: StandoutVerdict = verdict.without_held_cards()
	assert_object(shown.alternative).is_null()
	assert_array(shown.alternatives).is_empty()
	assert_int(shown.compared_count).is_equal(1)
	assert_int(shown.points).is_equal(13)
	assert_object(shown.chosen).is_same(verdict.chosen)
	assert_object(shown.winning).is_same(verdict.winning)
	shown.points = 2
	assert_int(shown.points).is_equal(13)
	assert_str(verdict.fingerprint()).is_equal(as_judged)
