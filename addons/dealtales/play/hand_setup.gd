# SPDX-License-Identifier: MPL-2.0
class_name HandSetup
extends RefCounted
## Everything a host chooses before the deal: where the cards come from,
## the ruleset, what the audience may see and how long the match runs.
##
## Build one with [method seeded], [method from_deal] or
## [method from_fixture]. [method validate] reports every problem and
## repairs none. Nothing is dealt and no port is called for a setup that is
## not valid.

enum Source { SEED = 1, DEAL = 2, FIXTURE = 3 }

const DEFAULT_MATCH_ID: StringName = &"hearts.match"

var source: Source = Source.SEED
var ruleset: HeartsRuleset
var visibility: Hearts.Visibility = Hearts.Visibility.OPEN
var length: MatchLength
## The seed of the first deal. Later hands follow from it.
var seed_value: int = 0
## A written-out first deal. The match is one hand long.
var deal: HeartsDeal
## A mid-hand position, played to its end as one hand with no pass.
var fixture: HeartsFixture
## The number of the first hand, from 1. It decides the first pass. A
## written-out deal carries its own number and the two must agree.
var first_hand_number: int = 1
## The public name of this match. Hand IDs and cue IDs are built from it
## and the hand number, for example [code]hearts.match/hand2[/code]. It is
## shown to the audience, so it must say nothing about the cards. A host
## that runs several matches gives each its own, so their cue IDs differ.
var match_id: StringName = DEFAULT_MATCH_ID
## The totals the match starts from, one per seat. All zero unless a host
## carries scores in.
var starting_totals: Array[int] = [0, 0, 0, 0]
## Which strategy profile plays each seat. The default is every seat
## casual, the v0.2 bots. [method ProfileAssignment.teaching] gives each
## character a different one. It changes how the bots play, nothing else.
var profiles: ProfileAssignment = ProfileAssignment.all_casual()
## How much the table says. OFF is v0.2: prompts, refusals, trick results
## and scores. It never changes legality, a decision or a score. The
## learner may change it during play.
var commentary: Commentary.Level = Commentary.Level.OFF
## The host may offer a look back at a scored deal.
var allow_review: bool = false
## The [TeachingConcept] IDs the learner has already been through, so they
## are not explained again. A resumed match brings them in its snapshot.
var introduced_concepts: Array[StringName] = []
## How large a turn of the score must be for a major_reversal or a
## comeback_win cue, both off by default, and how many points a play must
## certainly avoid or shed for a standout_play cue.
var cue_thresholds: CueThresholds = CueThresholds.new()
## Who may praise a standout play, in how many variations and how often in
## a hand. Set it to match the praise lines the host has authored.
var praise_voices: PraiseVoices = PraiseVoices.new()
## Praise lines already said in this match and the variation each bot said
## last, in the order of [constant PraiseVoices.SPEAKERS]. A resumed match
## brings them in its snapshot, so the bots go on taking turns.
var praise_count: int = 0
var praise_last: Array[int] = [0, 0, 0]
## Praise lines already said in the hand this setup deals first. Zero
## unless a snapshot taken in the middle of that hand brings a count: the
## limit of a hand holds for the hand however often it is dealt.
var praise_in_hand: int = 0
## The cue IDs this match has already handed out, from a stored snapshot.
## A cue raised again under one of them is not fresh.
var consumed_cue_ids: Array[StringName] = []
## Set by [method resuming]: the snapshot the match goes on from.
var resume_from: HandBoundary


## A match dealt from a seed under a complete ruleset.
static func seeded(
	rules: HeartsRuleset,
	first_seed: int,
	shown: Hearts.Visibility,
	match_length: MatchLength = MatchLength.one_hand()
) -> HandSetup:
	var setup: HandSetup = HandSetup.new()
	setup.source = Source.SEED
	setup.ruleset = rules
	setup.seed_value = first_seed
	setup.visibility = shown
	setup.length = match_length
	return setup


## The rest of a match a host stored as a [HandBoundary]. Everything comes
## from the snapshot: its own resolved rules, the totals, the next deal,
## the profiles, the commentary level, what was taught and the cue ledger.
## The hand that was due is dealt again exactly as it would have been. A
## host may change [member commentary] or [member profiles] before it
## starts. A snapshot that cannot be resumed makes the setup invalid, with
## the reason in the report.
static func resuming(mark: HandBoundary) -> HandSetup:
	var setup: HandSetup = HandSetup.new()
	setup.source = Source.SEED
	setup.resume_from = mark
	if mark == null:
		return setup
	setup.ruleset = mark.ruleset()
	setup.seed_value = mark.seed_value
	setup.visibility = mark.visibility
	setup.length = mark.length
	setup.first_hand_number = mark.next_hand_number
	setup.match_id = mark.match_id
	setup.starting_totals = mark.starting_totals.duplicate()
	setup.profiles = mark.profiles
	setup.commentary = mark.commentary
	setup.introduced_concepts = mark.introduced_concepts.duplicate()
	setup.cue_thresholds = mark.cue_thresholds.duplicate_thresholds()
	setup.praise_voices = mark.praise_voices.duplicate_voices()
	setup.praise_count = mark.praise_count
	setup.praise_last = mark.praise_last.duplicate()
	setup.praise_in_hand = mark.praise_in_hand
	setup.consumed_cue_ids = mark.consumed_cue_ids.duplicate()
	return setup


## One hand from a deal written out card by card.
static func from_deal(
	rules: HeartsRuleset, dealt: HeartsDeal, shown: Hearts.Visibility
) -> HandSetup:
	var setup: HandSetup = HandSetup.new()
	setup.source = Source.DEAL
	setup.ruleset = rules
	setup.deal = dealt
	setup.visibility = shown
	setup.length = MatchLength.one_hand()
	if dealt != null:
		setup.first_hand_number = dealt.hand_number
	return setup


## One hand from a mid-hand scenario, under the ruleset the fixture names.
## The fixture's ruleset is the only one. [member ruleset] is set to it for
## reading, and a setup whose two references differ is refused.
static func from_fixture(scenario: HeartsFixture, shown: Hearts.Visibility) -> HandSetup:
	var setup: HandSetup = HandSetup.new()
	setup.source = Source.FIXTURE
	setup.fixture = scenario
	setup.ruleset = scenario.ruleset if scenario != null else null
	setup.visibility = shown
	setup.length = MatchLength.one_hand()
	return setup


## Reports every problem. A valid report carries the session-owned rules
## snapshot, taken here once. The game plays under that snapshot and never
## reads the ruleset again. For a fixture it also carries the starting
## position, as in the lesson.
func validate() -> SetupReport:
	var report: SetupReport = SetupReport.new()
	if resume_from != null and not resume_from.problems.is_empty():
		# A snapshot that could not be read is refused for that reason
		# alone. Its other fields mean nothing.
		for problem: Hearts.SetupError in resume_from.problems:
			report.add_error(problem)
		return report
	if source == Source.FIXTURE:
		report = HeartsSetup.validate(fixture)
		if fixture != null and ruleset != fixture.ruleset:
			report.add_error(Hearts.SetupError.RULESET_MISMATCH)
	else:
		HeartsSetup.check_ruleset(ruleset, report)
		if ruleset != null and ruleset.ruleset_id == HeartsRuleset.KNOWN_ID:
			report.add_error(Hearts.SetupError.INCOMPLETE_RULESET)
	if not Hearts.Visibility.values().has(visibility):
		report.add_error(Hearts.SetupError.INVALID_VISIBILITY)
	if first_hand_number < 1 or first_hand_number > HandBoundary.MAX_COUNT:
		report.add_error(Hearts.SetupError.INVALID_HAND_NUMBER)
	if starting_totals.size() != Hearts.SEAT_COUNT:
		report.add_error(Hearts.SetupError.WRONG_SEAT_COUNT)
	if match_id == &"":
		report.add_error(Hearts.SetupError.MISSING_MATCH_ID)
	if profiles == null or not profiles.is_valid():
		report.add_error(Hearts.SetupError.INVALID_PROFILE)
	if not Commentary.is_level(commentary):
		report.add_error(Hearts.SetupError.INVALID_COMMENTARY)
	if cue_thresholds == null or not cue_thresholds.is_valid():
		report.add_error(Hearts.SetupError.INVALID_THRESHOLD)
	if not _praise_is_valid():
		report.add_error(Hearts.SetupError.INVALID_PRAISE)
	if source == Source.DEAL:
		if deal == null or not deal.is_complete():
			report.add_error(Hearts.SetupError.INVALID_DEAL)
		elif deal.hand_number != first_hand_number:
			report.add_error(Hearts.SetupError.INVALID_HAND_NUMBER)
	_check_length(report)
	_check_resume(report)
	if report.is_ok() and source != Source.FIXTURE:
		report.accept_rules(HeartsSetup.snapshot_of(ruleset))
	return report


func _praise_is_valid() -> bool:
	if praise_voices == null or not praise_voices.is_valid():
		return false
	if praise_count < 0 or praise_count > HandBoundary.MAX_COUNT:
		return false
	if praise_in_hand < 0 or praise_in_hand > praise_count:
		return false
	if praise_last.size() != PraiseVoices.SPEAKERS.size():
		return false
	for variation: int in praise_last:
		if variation < 0 or variation > PraiseVoices.MAX_VARIANTS:
			return false
	return true


## A snapshot that ends a match or that has no seed to deal from cannot be
## resumed. Nothing is repaired.
func _check_resume(report: SetupReport) -> void:
	if resume_from == null:
		return
	# Whether the match is over is never taken on trust: the snapshot's
	# own length, hands played and totals decide it as well as its flag.
	if resume_from.match_over or resume_from.is_over_by_its_own_account():
		report.add_error(Hearts.SetupError.SNAPSHOT_MATCH_OVER)
	if not resume_from.resumable or source != Source.SEED:
		report.add_error(Hearts.SetupError.SNAPSHOT_NOT_RESUMABLE)
	var sized: bool = (
		resume_from.totals.size() == Hearts.SEAT_COUNT
		and resume_from.standing.deepest.size() == Hearts.SEAT_COUNT
	)
	if not sized or resume_from.rules == null or resume_from.schema != HandBoundary.SCHEMA:
		report.add_error(Hearts.SetupError.SNAPSHOT_INVALID)
		return
	# A snapshot changed in memory is held to the same account as one read
	# from plain data.
	if not resume_from.inconsistent_fields().is_empty():
		report.add_error(Hearts.SetupError.SNAPSHOT_INVALID)


func _check_length(report: SetupReport) -> void:
	if length == null or not length.is_valid():
		report.add_error(Hearts.SetupError.INVALID_LENGTH)
		return
	if source != Source.SEED and length.kind != MatchLength.Kind.ONE_HAND:
		report.add_error(Hearts.SetupError.SCENARIO_NEEDS_ONE_HAND)
	var pointless: bool = (
		ruleset != null and ruleset.heart_points == 0 and ruleset.queen_of_spades_points == 0
	)
	if length.kind == MatchLength.Kind.TO_TARGET and pointless:
		report.add_issue(
			Hearts.SetupError.ENDLESS_MATCH,
			HeartsSettings.TARGET_SCORE,
			HeartsSettings.HEART_POINTS
		)
