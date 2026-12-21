# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Verification row 2, bounded for `just verify`: generated legal hands
## across every combination of policies agree, step by step, with an
## independent account of the game. `just test-random` runs the same check
## 10,000 times. The second half shows that the check notices a wrong legal
## set, a wrong trick winner and a wrong moon score.

const RUNS: int = 300


## Drops the last legal card from what the game reports.
class OmitsALegalCard:
	extends HeartsInvariants

	func _observed_legal(hand: HeartsRound, seat: Hearts.Seat) -> Array[PlayingCard]:
		var legal: Array[PlayingCard] = super(hand, seat)
		if legal.size() > 1:
			legal.pop_back()
		return legal


## Reports an illegal card of the hand as legal as well.
class AddsAnIllegalCard:
	extends HeartsInvariants

	func _observed_legal(hand: HeartsRound, seat: Hearts.Seat) -> Array[PlayingCard]:
		var legal: Array[PlayingCard] = super(hand, seat)
		for card: PlayingCard in hand.hand(seat):
			if not legal.has(card):
				legal.append(card)
				break
		return legal


## Credits every trick to the seat after the real winner.
class CreditsTheWrongSeat:
	extends HeartsInvariants

	func _observed_winner(trick: TrickResult) -> int:
		return (trick.winner + 1) % 4


## William plays his highest card and the others their lowest, which
## shoots the moon on [method HandTestSupport.moon_deal].
class ShootsTheMoon:
	extends HeartsInvariants

	func _choose(seat: Hearts.Seat, legal: Array[PlayingCard]) -> PlayingCard:
		return HandTestSupport.william_high(seat, legal)


## Scores that moon as if the next seat had shot it.
class ScoresTheMoonWrongly:
	extends ShootsTheMoon

	func _observed_points(hand: HeartsRound) -> Array[int]:
		var points: Array[int] = hand.score.points
		points.push_front(points.pop_back())
		return points


## Credits every forced play with thirteen points.
class CreditsAForcedPlay:
	extends HeartsInvariants

	func _observed_standout(hand: HeartsRound, seat: Hearts.Seat, card: PlayingCard) -> int:
		if hand.observation(seat).allowed_cards().size() == 1:
			return 13
		return super(hand, seat, card)


## Never finds a standout.
class MissesEveryStandout:
	extends HeartsInvariants

	func _observed_standout(_hand: HeartsRound, _seat: Hearts.Seat, _card: PlayingCard) -> int:
		return 0


func _moon_run(run: HeartsInvariants, moon: HeartsPolicies.Moon) -> HeartsInvariants:
	var ruleset: HeartsRuleset = HeartsSettings.default_ruleset()
	ruleset.moon = moon
	run.setup_override = HandSetup.from_deal(
		ruleset, HandTestSupport.moon_deal(), Hearts.Visibility.OPEN
	)
	run.play()
	return run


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


## T01: 108 policy combinations, each played once by four seats of every
## profile and checked step by step against the independent account.
func test_every_profile_stays_legal_under_every_policy_combination() -> void:
	var failures: Array[String] = []
	var settings_seen: Dictionary[String, bool] = {}
	for combination: int in range(108):
		for kind: StrategyProfile.Kind in StrategyProfile.kinds():
			var run: HeartsInvariants = HeartsInvariants.new()
			run.index = 108 + combination
			run.profiles_override = ProfileAssignment.uniform(kind)
			run.play()
			assert_bool(run.uses_bots).is_true()
			settings_seen[",".join(HeartsSettingsText.summary_keys(run.game.rules.snapshot))] = true
			if run.report() != "":
				failures.append(run.report())
	assert_array(failures).is_empty()
	assert_int(settings_seen.size()).is_equal(108)


func test_the_runs_seat_every_profile_at_every_seat() -> void:
	var seen: Dictionary[String, bool] = {}
	for run_index: int in range(81):
		var assignment: ProfileAssignment = HeartsInvariants.profiles_for(run_index)
		assert_bool(assignment.is_valid()).is_true()
		seen[assignment.fingerprint()] = true
	assert_int(seen.size()).is_equal(81)


func test_m5_an_omitted_legal_card_is_caught() -> void:
	var run: HeartsInvariants = OmitsALegalCard.new()
	run.index = 5
	run.play()
	assert_int(run.problems.size()).is_equal(1)
	assert_str(run.problems[0]).starts_with("legal cards are [")
	assert_str(run.report()).contains("expected [")


func test_m5_an_extra_legal_card_is_caught() -> void:
	var run: HeartsInvariants = AddsAnIllegalCard.new()
	run.index = 5
	run.play()
	assert_int(run.problems.size()).is_equal(1)
	assert_str(run.problems[0]).starts_with("legal cards are [")


func test_m5_a_trick_credited_to_the_wrong_seat_is_caught() -> void:
	var run: HeartsInvariants = CreditsTheWrongSeat.new()
	run.index = 5
	run.play()
	assert_array(run.problems).contains_exactly(
		["trick 1 went to seat %d, expected %d" % _first_winner(5)]
	)


func _first_winner(run_index: int) -> Array[int]:
	var honest: HeartsInvariants = HeartsInvariants.new()
	honest.index = run_index
	honest.play()
	var winner: int = honest.game.current_round.tricks()[0].winner
	return [(winner + 1) % 4, winner]


func test_m5_the_oracle_agrees_with_both_moon_scores() -> void:
	var added: HeartsInvariants = _moon_run(ShootsTheMoon.new(), HeartsPolicies.Moon.ADD_TO_OTHERS)
	assert_array(added.problems).is_empty()
	assert_array(added.game.scored.score.points).contains_exactly([0, 26, 26, 26])
	var taken_off: HeartsInvariants = _moon_run(
		ShootsTheMoon.new(), HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	)
	assert_array(taken_off.problems).is_empty()
	assert_array(taken_off.game.scored.score.points).contains_exactly([-26, 0, 0, 0])


func test_m5_a_wrong_moon_score_is_caught() -> void:
	var added: HeartsInvariants = _moon_run(
		ScoresTheMoonWrongly.new(), HeartsPolicies.Moon.ADD_TO_OTHERS
	)
	assert_array(added.problems).contains_exactly(
		["the hand scores [26, 0, 26, 26], expected [0, 26, 26, 26]"]
	)
	var taken_off: HeartsInvariants = _moon_run(
		ScoresTheMoonWrongly.new(), HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	)
	assert_array(taken_off.problems).contains_exactly(
		["the hand scores [0, -26, 0, 0], expected [-26, 0, 0, 0]"]
	)


func test_n01_a_standout_credited_to_a_forced_play_is_caught() -> void:
	var run: HeartsInvariants = CreditsAForcedPlay.new()
	run.index = 5
	run.play()
	assert_int(run.problems.size()).is_equal(2)
	assert_str(run.problems[0]).contains("a forced ")
	assert_str(run.problems[0]).ends_with(" was judged a standout")
	assert_str(run.problems[1]).contains(" is a standout of 13, expected 0")


func test_n01_a_missed_standout_is_caught() -> void:
	var missed: int = 0
	for run_index: int in range(12):
		var run: HeartsInvariants = MissesEveryStandout.new()
		run.index = run_index
		run.play()
		for problem: String in run.problems:
			assert_str(problem).contains(" is a standout of 0, expected ")
			missed += 1
	assert_int(missed).is_greater(3)


func test_n01_the_runs_find_standouts_and_the_game_raises_their_cues() -> void:
	var cues: int = 0
	var rulesets: Dictionary[String, bool] = {}
	for run_index: int in range(RUNS):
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


func test_l4_a_refused_setup_is_reported_without_a_round() -> void:
	var run: HeartsInvariants = HeartsInvariants.new()
	run.index = 3
	run.setup_override = HandTestSupport.seeded(3, MatchLength.fixed_hands(0))
	run.play()
	var text: String = run.report()
	assert_str(text).starts_with("run 3 FAILED: setup refused: [invalid_length]")
	assert_str(text).contains("deal: none")
	assert_str(text).contains("actions: ")
	var unplayed: HeartsInvariants = HeartsInvariants.new()
	unplayed.problems.append("made up")
	assert_str(unplayed.report()).contains("ruleset: none")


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


func test_l5_the_run_range_is_checked_before_any_run() -> void:
	var usual: RandomRunRange = RandomRunRange.parse(PackedStringArray())
	assert_str(usual.error).is_empty()
	assert_int(usual.count).is_equal(10000)
	assert_int(usual.start).is_equal(0)
	var asked: RandomRunRange = RandomRunRange.parse(PackedStringArray(["--count=40", "--start=7"]))
	assert_str(asked.error).is_empty()
	assert_int(asked.count).is_equal(40)
	assert_int(asked.start).is_equal(7)
	var bad: Dictionary[String, String] = {
		"--count=0": "count must be 1 to",
		"--count=-3": "count must be 1 to",
		"--count=abc": "cannot read",
		"--count=": "cannot read",
		"--count=12x": "cannot read",
		"--count=2000000": "count must be 1 to",
		"--start=-1": "runs must lie in",
		"--start=999999999": "runs must lie in",
		"--runs=5": "unknown argument",
		"40": "cannot read",
	}
	for argument: String in bad:
		var refused: RandomRunRange = RandomRunRange.parse(PackedStringArray([argument]))
		(
			assert_str(refused.error)
			. override_failure_message("%s gave '%s'" % [argument, refused.error])
			. contains(bad[argument])
		)
