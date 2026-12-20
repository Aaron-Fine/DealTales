# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Verification row 2, bounded for `just verify`: generated legal hands
## across every combination of policies keep 52 distinct cards, suit and
## opening obligations, a non-empty legal set, thirteen tricks and the
## hand's raw total. `just test-random` runs the same check 10,000 times.

const RUNS: int = 300


func test_generated_legal_histories_keep_every_invariant() -> void:
	var failures: Array[String] = []
	for run_index: int in range(RUNS):
		var failure: String = HeartsInvariants.check_run(run_index)
		if failure != "":
			failures.append(failure)
	assert_array(failures).is_empty()


func test_the_runs_cover_every_policy_combination_and_both_ways_of_playing() -> void:
	var seen: Dictionary[String, bool] = {}
	var modes: Dictionary[bool, int] = {true: 0, false: 0}
	for run_index: int in range(RUNS):
		var ruleset: HeartsRuleset = HeartsInvariants.ruleset_for(run_index)
		var report: SetupReport = SetupReport.new()
		HeartsSetup.check_ruleset(ruleset, report)
		assert_bool(report.is_ok()).is_true()
		seen[",".join(HeartsSettingsText.summary_keys(HeartsSetup.snapshot_of(ruleset)))] = true
		modes[HeartsInvariants.plays_as_bots(run_index)] += 1
	assert_int(seen.size()).is_equal(108)
	assert_int(modes[true]).is_equal(108)
	assert_int(modes[false]).is_equal(192)


func test_bots_stay_legal_under_every_policy_combination() -> void:
	var runner: HeartsRunner = HeartsRunner.new()
	for run_index: int in range(36):
		var ruleset: HeartsRuleset = HeartsInvariants.ruleset_for(run_index)
		var result: MatchResult = runner.run(
			HandSetup.seeded(
				ruleset, run_index, Hearts.Visibility.CONCEALED, MatchLength.fixed_hands(2)
			)
		)
		assert_str(runner.failure).is_empty()
		assert_int(result.hands_played).is_equal(2)
		for record: HandRecord in result.hands:
			assert_int(record.score.raw_total()).is_equal(26)
			assert_int(record.tricks.size()).is_equal(13)


func test_the_check_reports_a_broken_invariant_with_its_replay() -> void:
	var run: HeartsInvariants = HeartsInvariants.new()
	run.index = 5
	run.play()
	assert_str(run.report()).is_empty()
	run.problems.append("made up for this test")
	var text: String = run.report()
	assert_str(text).starts_with("run 5 FAILED: made up for this test")
	assert_str(text).contains("ruleset: pass_cycle=")
	assert_str(text).contains("deal: hearts.seed.5/hand")
	assert_str(text).contains("actions: ")
	assert_str(text).contains("play ")
