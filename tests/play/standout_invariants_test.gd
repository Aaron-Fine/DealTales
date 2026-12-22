# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite


func test_n01_the_runs_find_standouts_and_the_game_raises_their_cues() -> void:
	var cues: int = 0
	var rulesets: Dictionary[String, bool] = {}
	# Count cues on 60 random hands and the full 108-hand bot cycle.
	# The main invariant suite checks individual cues on all 300 hands.
	for run_index: int in range(48, 216):
		var run: HeartsInvariants = HeartsInvariants.new()
		run.index = run_index
		run.play()
		assert_str(run.report()).is_empty()
		for cue: NarrativeCue in run.game.scored.cues:
			if cue.kind == NarrativeCue.STANDOUT_PLAY:
				cues += 1
				rulesets[",".join(HeartsSettingsText.summary_keys(run.game.rules.snapshot))] = true
				assert_int(cue.subject).is_equal(Hearts.Seat.LEARNER)
	assert_int(cues).is_greater(10)
	assert_int(rulesets.size()).is_greater(8)
