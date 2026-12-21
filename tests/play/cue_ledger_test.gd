# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## When a cue counts as consumed: at the moment its beat is handed to the
## host, never earlier. H2 of the v0.3 review, and the host contract of
## the narrative events document: a reward tied to a fresh cue is granted
## once, and a restart or a resume never loses one.


func _was_handed(harness: HandHarness, id: StringName) -> bool:
	for beat: CueBeat in harness.beats:
		if beat.ids().has(id):
			return true
	return false


## Plays until a cue of the given kind is raised and not yet handed to
## the host. Returns its ID, or an empty name when that never happens.
func _to_unreleased(harness: HandHarness, kind: StringName) -> StringName:
	var guard: int = 0
	while guard < 4000 and harness.phase() != HandObservation.Phase.FINISHED:
		guard += 1
		for id: StringName in harness.session.observe().cue_ids:
			if String(id).contains("/%s" % kind) and not _was_handed(harness, id):
				return id
		if not harness.step():
			harness.act()
	return &""


## How many beats handed the cue out as fresh, and how many held it.
func _fresh_count(harness: HandHarness, id: StringName) -> Vector2i:
	var count: Vector2i = Vector2i.ZERO
	for beat: CueBeat in harness.beats:
		if beat.ids().has(id):
			count.y += 1
			for cue: NarrativeCue in beat.fresh:
				if cue.id == id:
					count.x += 1
	return count


func _h2_setup() -> HandSetup:
	return TeachingTestSupport.setup(
		23, Hearts.Visibility.CONCEALED, Commentary.Level.RULES, MatchLength.fixed_hands(2)
	)


## H2 of the v0.3 review. A cue is consumed when it is handed to the host,
## not when the game raises it: the first heart while its play animates,
## the queen while the trick waits to be collected, the score cues before
## the score is shown.
func test_h2_a_cue_raised_and_not_yet_handed_out_is_not_in_the_ledger() -> void:
	for kind: StringName in [NarrativeCue.HEARTS_BROKEN, NarrativeCue.QUEEN_TAKEN, &"settle"]:
		var harness: HandHarness = HandHarness.started(_h2_setup())
		var id: StringName = _to_unreleased(harness, kind)
		assert_str(String(id)).is_not_empty()
		assert_array(harness.session.boundary().consumed_cue_ids).not_contains([id])


func test_h2_a_restart_before_a_cue_is_handed_out_keeps_it_fresh() -> void:
	for kind: StringName in [NarrativeCue.HEARTS_BROKEN, NarrativeCue.QUEEN_TAKEN, &"settle"]:
		var harness: HandHarness = HandHarness.started(_h2_setup())
		var id: StringName = _to_unreleased(harness, kind)
		assert_str(String(id)).is_not_empty()
		harness.session.restart()
		harness.play_to_score()
		harness.run_until(HandObservation.Phase.HAND_RESULT_LINE)
		assert_that(_fresh_count(harness, id)).is_equal(Vector2i(1, 1))
		# Once handed out it is in the ledger, and a second run of the
		# hand tells it again without it being fresh.
		assert_array(harness.session.boundary().consumed_cue_ids).contains([id])
		harness.session.restart()
		harness.play_to_score()
		assert_that(_fresh_count(harness, id)).is_equal(Vector2i(1, 2))


func test_h2_a_snapshot_taken_before_a_cue_is_handed_out_keeps_it_fresh() -> void:
	for kind: StringName in [NarrativeCue.HEARTS_BROKEN, NarrativeCue.QUEEN_TAKEN, &"settle"]:
		var harness: HandHarness = HandHarness.started(_h2_setup())
		var id: StringName = _to_unreleased(harness, kind)
		var mark: HandBoundary = HandBoundary.from_data(harness.session.boundary().to_data())
		harness.session.close()
		assert_array(mark.problems).is_empty()
		var again: HandHarness = HandHarness.started(HandSetup.resuming(mark))
		again.play_to_score()
		assert_that(_fresh_count(again, id)).is_equal(Vector2i(1, 1))


## The runner hands its cues out as it goes, so each of its snapshots
## holds the cues of the hands played so far, as a session's does.
func test_h2_the_runner_keeps_the_ledger_a_session_would() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	var whole: MatchResult = runner.run(_h2_setup())
	assert_int(runner.boundaries.size()).is_equal(2)
	var so_far: Array[StringName] = []
	for index: int in range(2):
		for cue: NarrativeCue in whole.hands[index].cues:
			so_far.append(cue.id)
		assert_array(runner.boundaries[index].consumed_cue_ids).is_equal(so_far)
	assert_array(so_far).is_not_empty()
	var harness: HandHarness = HandHarness.started(_h2_setup())
	var shown: MatchResult = harness.play_out()
	assert_array(shown.boundary.consumed_cue_ids).is_equal(shown.cue_ids)
