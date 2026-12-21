# SPDX-License-Identifier: MPL-2.0
class_name ResumeCheck
extends RefCounted
## One generated match played twice: straight through, and again from a
## stored snapshot at a hand boundary the run picks. Used by
## `just test-random` and by the tests. S03, verification row 1.

const HANDS: int = 3


## Returns an empty text when resuming run [param run_index] gave the same
## rest of the match.
static func check_run(run_index: int) -> String:
	var whole_runner: HeartsRunner = HeartsRunner.new()
	var whole: MatchResult = whole_runner.run(setup_for(run_index))
	if whole == null:
		return "run %d FAILED: the match did not play: %s" % [run_index, whole_runner.failure]
	var point: int = resume_point(run_index)
	var stored: String = JSON.stringify(whole_runner.boundaries[point].to_data())
	var parsed: Variant = JSON.parse_string(stored)
	if typeof(parsed) != TYPE_DICTIONARY:
		return "run %d FAILED: the snapshot is not plain data" % run_index
	var data: Dictionary = parsed
	var mark: HandBoundary = HandBoundary.from_data(data)
	var rest_runner: HeartsRunner = HeartsRunner.new()
	var rest: MatchResult = rest_runner.run(HandSetup.resuming(mark))
	var problems: PackedStringArray = PackedStringArray()
	if rest == null:
		problems.append("the resumed match did not play: %s" % rest_runner.failure)
	else:
		_compare(whole, rest, point, problems)
		for index: int in range(rest_runner.boundaries.size()):
			var ours: HandBoundary = rest_runner.boundaries[index]
			var theirs: HandBoundary = whole_runner.boundaries[point + 1 + index]
			if ours.fingerprint() != theirs.fingerprint():
				problems.append("snapshot %d differs after the resume" % index)
			if ours.teaching_fingerprint() != theirs.teaching_fingerprint():
				problems.append("teaching state %d differs after the resume" % index)
	if problems.is_empty():
		return ""
	return (
		"run %d FAILED on resume after hand %d: %s\n  snapshot: %s"
		% [run_index, point + 1, "; ".join(problems), stored]
	)


## A three-hand match under the run's ruleset and profiles.
static func setup_for(run_index: int) -> HandSetup:
	var setup: HandSetup = HandSetup.seeded(
		HeartsInvariants.ruleset_for(run_index),
		run_index,
		Hearts.Visibility.CONCEALED,
		MatchLength.fixed_hands(HANDS)
	)
	setup.profiles = HeartsInvariants.profiles_for(run_index)
	setup.first_hand_number = 1 + _spread(run_index, 2, 4)
	setup.cue_thresholds = CueThresholds.of(10, 10)
	return setup


static func _compare(
	whole: MatchResult, rest: MatchResult, point: int, problems: PackedStringArray
) -> void:
	var expected: Array[HandRecord] = whole.hands.slice(point + 1)
	if rest.hands.size() != expected.size():
		problems.append("%d hands instead of %d" % [rest.hands.size(), expected.size()])
		return
	for index: int in range(expected.size()):
		if rest.hands[index].fingerprint() != expected[index].fingerprint():
			problems.append("hand %d differs" % expected[index].hand_number)
	if rest.totals != whole.totals:
		problems.append("totals %s instead of %s" % [rest.totals, whole.totals])
	if rest.winners != whole.winners:
		problems.append("winners differ")
	if rest.boundary.consumed_cue_ids != whole.boundary.consumed_cue_ids:
		problems.append("the cue ledger differs")


## The boundary a run resumes from: after the first hand or the second.
static func resume_point(run_index: int) -> int:
	return _spread(run_index, 1, HANDS - 1)


## One of [param count] choices for a run. It does not follow the run's
## index in step, so a sweep that takes every twentieth run still meets
## every choice. A plain remainder gave such a sweep the same one always.
static func _spread(run_index: int, salt: int, count: int) -> int:
	var random: DealRandom = DealRandom.from_seed(run_index * 31 + salt * 7919)
	# The first numbers of neighbouring seeds lie close together.
	random.next_below(count)
	random.next_below(count)
	return random.next_below(count)
