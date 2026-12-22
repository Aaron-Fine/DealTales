# SPDX-License-Identifier: MPL-2.0
class_name HandBoundary
extends RefCounted
## Where a match stands between two hands: everything a host must keep to
## go on later with the same match. The session hands one out after every
## completed hand.
##
## It is for the host alone. It holds the seed and the random state of
## the next deal, which decide every hidden card to come, so it must never
## be shown to an audience or passed to a port.
##
## A snapshot restores from its own values. The rules are the resolved
## values the match was started with, not the installed defaults, so a
## later change of defaults cannot reach a stored match. A snapshot this
## version cannot read is refused with a reason and never repaired:
## [member problems] lists why, and a setup built from it is not valid.
##
## [method to_data] and [method from_data] turn it into plain data and
## back, for a host to store however it likes. No file format is defined.

## The version of the plain-data form. Schema 1 was the first draft of
## v0.3 and gained fields while it was being built. No host ever stored
## one, so it is not migrated: it is refused like any other unknown schema.
## Schema 2 adds the first hand's number and the praise said in the hand in
## play. From here on a change to the fields is a new number.
## Schema 3 remembers foreknowledge on a replay of the current deal.
const SCHEMA: int = 3
## The version of the code that wrote the snapshot. Informative: a
## snapshot of another version is restored from its own values.
const IMPLEMENTATION: String = "0.3.0"
## The largest count or hand number a snapshot carries. A setup refuses a
## larger one, so what a setup accepts can always be stored and read back.
const MAX_COUNT: int = 1 << 30

var schema: int = SCHEMA
var implementation: String = IMPLEMENTATION
## The resolved rule values of the match.
var rules: HeartsRulesSnapshot
var match_id: StringName = HandSetup.DEFAULT_MATCH_ID
## True when the match was dealt from a seed, so its next deal can be
## drawn again. A written-out deal or a scenario is one hand and is not.
var resumable: bool = false
## The seed the match started from. It names the deals, privately.
var seed_value: int = 0
var length: MatchLength = MatchLength.one_hand()
## The totals the match started from, before its first hand.
var starting_totals: Array[int] = [0, 0, 0, 0]
## The number the first hand of the match carried. It decided the first
## pass, and with [member hands_played] it gives [member next_hand_number].
var first_hand_number: int = 1
## The number the next hand would carry.
var next_hand_number: int = 1
## Hands completed since the match began, across every resume.
var hands_played: int = 0
## Match totals, indexed by [enum Hearts.Seat].
var totals: Array[int] = [0, 0, 0, 0]
## The random state the next deal would start from. Zero when the match
## was not dealt from a seed.
var random_state: int = 0
## True when the last hand of the match has been played.
var match_over: bool = false
var visibility: Hearts.Visibility = Hearts.Visibility.OPEN
var profiles: ProfileAssignment = ProfileAssignment.all_casual()
var commentary: Commentary.Level = Commentary.Level.OFF
## The [TeachingConcept] IDs the learner has been through.
var introduced_concepts: Array[StringName] = []
## Every cue ID the match has handed out.
var consumed_cue_ids: Array[StringName] = []
## What the score cues remember: the last sole leader and each seat's
## deepest deficit.
var standing: MatchStanding = MatchStanding.new()
var cue_thresholds: CueThresholds = CueThresholds.new()
## Who may praise and how often, as the match was set up.
var praise_voices: PraiseVoices = PraiseVoices.new()
## Praise lines said so far and the variation each bot said last, in the
## order of [constant PraiseVoices.SPEAKERS].
var praise_count: int = 0
var praise_last: Array[int] = [0, 0, 0]
## Praise lines said in the hand that is in play, or zero between hands.
## The limit of a hand counts for the hand however often it is dealt.
var praise_in_hand: int = 0
## The current deal has already been seen in review.
var reviewed: bool = false
## Why this snapshot cannot be resumed as read. Empty for a snapshot the
## game wrote. Filled by [method from_data].
var problems: Array[Hearts.SetupError] = []
## The fields at fault, for the host's log.
var problem_fields: PackedStringArray = PackedStringArray()

var ruleset_id: StringName:
	get:
		return rules.ruleset_id if rules != null else &""

var rules_revision: int:
	get:
		return rules.revision if rules != null else 0

## The active settings as stable keys, from
## [method HeartsSettingsText.summary_keys].
var settings: PackedStringArray:
	get:
		if rules == null:
			return PackedStringArray()
		return HeartsSettingsText.summary_keys(rules)


## The rules of the match as a ruleset a setup can take, built from the
## snapshot's own values.
func ruleset() -> HeartsRuleset:
	var built: HeartsRuleset = HeartsRuleset.new()
	if rules == null:
		return built
	built.ruleset_id = rules.ruleset_id
	built.revision = rules.revision
	built.heart_points = rules.heart_points
	built.queen_of_spades_points = rules.queen_of_spades_points
	built.opening_lead = rules.policies.opening_lead
	built.first_trick = rules.policies.first_trick
	built.hearts_breaking = rules.policies.hearts_breaking
	built.moon = rules.policies.moon
	built.pass_cycle = rules.policies.pass_cycle
	built.ties = rules.policies.ties
	built.target_score = rules.policies.target_score
	return built


## The snapshot as plain data: text, whole numbers, true or false, lists
## and dictionaries with text keys.
func to_data() -> Dictionary:
	return BoundaryData.write(self)


## Reads plain data, checking every field. The result always exists. When
## [member problems] is not empty it must not be resumed, and a setup
## built from it reports the same problems.
static func from_data(data: Dictionary) -> HandBoundary:
	return BoundaryData.read(data)


## True when the snapshot's own length, hands played and totals say its
## last hand has been played. [member match_over] must say the same.
func is_over_by_its_own_account() -> bool:
	if length == null or hands_played < 1:
		return false
	match length.kind:
		MatchLength.Kind.ONE_HAND:
			return true
		MatchLength.Kind.FIXED_HANDS:
			return hands_played >= length.hand_count
	if rules == null or totals.is_empty():
		return false
	var highest: int = totals.max()
	return highest >= rules.policies.target_score


## The fields that contradict one another, each named once. Empty for a
## snapshot the game wrote. A field is judged against the others only:
## the check finds damage, it does not prove the snapshot was ever played.
## A snapshot is not tamper-proof. Totals that some run of hands could
## have left, with a standing to match, pass whoever wrote them.
func inconsistent_fields() -> PackedStringArray:
	var fields: PackedStringArray = PackedStringArray()
	if match_over != is_over_by_its_own_account():
		fields.append("match_over")
	# The next hand's number decides its pass and names its cues.
	if next_hand_number != first_hand_number + hands_played:
		fields.append("next_hand_number")
	if not _totals_are_possible():
		fields.append("totals")
	if not _leader_is_possible():
		fields.append("last_sole_leader")
	if not _margins_are_possible():
		fields.append("deepest_margins")
	if resumable and hands_played == 0 and random_state != DealRandom.from_seed(seed_value).state:
		fields.append("random_state")
	if not _praise_is_possible(fields):
		fields.append("in_hand")
	return fields


## Before a hand is played the totals are the starting totals. After
## that, for a match dealt from a seed, they have grown by one full hand
## for each hand played, or by what a moon gives instead.
func _totals_are_possible() -> bool:
	if totals.size() != Hearts.SEAT_COUNT or starting_totals.size() != Hearts.SEAT_COUNT:
		return false
	if hands_played == 0:
		return totals == starting_totals
	if not resumable or rules == null:
		return true
	var grown: int = 0
	for seat: Hearts.Seat in Hearts.seats():
		grown += totals[seat] - starting_totals[seat]
	var hand: int = rules.hand_total()
	var moon: int = hand
	match rules.policies.moon:
		HeartsPolicies.Moon.ADD_TO_OTHERS:
			moon = (Hearts.SEAT_COUNT - 1) * hand
		HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER:
			moon = -hand
	var extra: int = grown - hands_played * hand
	if moon == hand:
		return extra == 0
	# Each moon replaces one hand's points with the moon's.
	var step: int = moon - hand
	var same_way: bool = extra == 0 or (extra > 0) == (step > 0)
	return extra % step == 0 and same_way and absi(extra) <= hands_played * absi(step)


## A seat alone on the lowest total is the last seat that led alone.
func _leader_is_possible() -> bool:
	if totals.size() != Hearts.SEAT_COUNT:
		return true
	var leading: Array[Hearts.Seat] = MatchStanding.leaders(totals)
	return leading.size() != 1 or standing.last_sole_leader == leading[0]


## A seat has been at least as far behind as it is now and as it began.
func _margins_are_possible() -> bool:
	if totals.size() != Hearts.SEAT_COUNT or standing.deepest.size() != Hearts.SEAT_COUNT:
		return true
	for seat: Hearts.Seat in Hearts.seats():
		var deepest: int = standing.deepest[seat]
		if deepest > 0 or deepest > MatchStanding.margin(totals, seat):
			return false
	return true


## Names a variation beyond the speaker's own as "last". Returns false
## when the praise said in the hand in play is more than the hand's limit,
## more than was ever said, or kept after the match's last hand.
func _praise_is_possible(fields: PackedStringArray) -> bool:
	var speakers: int = mini(praise_last.size(), praise_voices.variants.size())
	for index: int in range(speakers):
		if praise_last[index] > praise_voices.variants[index] and not fields.has("last"):
			fields.append("last")
	if praise_in_hand > praise_count or praise_in_hand > praise_voices.per_hand:
		return false
	return praise_in_hand == 0 or not match_over


## Notes a problem once.
func add_problem(problem: Hearts.SetupError, field: String) -> void:
	if not problems.has(problem):
		problems.append(problem)
	if not problem_fields.has(field):
		problem_fields.append(field)


## The facts of the game as one line: two runs of the same match agree on
## it whatever was said along the way.
func fingerprint() -> String:
	return (
		"next=%d played=%d totals=%s random=%d rules=%s@%d [%s] visibility=%d cues=%s"
		% [
			next_hand_number,
			hands_played,
			totals,
			random_state,
			ruleset_id,
			rules_revision,
			",".join(settings),
			visibility,
			consumed_cue_ids,
		]
	)


## What the snapshot holds beyond the game's facts: who plays how, what
## was taught and how the score cues stand.
func teaching_fingerprint() -> String:
	return (
		"profiles=%s commentary=%d concepts=%s standing=%s thresholds=%s praise=%s:%d:%s:%d reviewed=%s"
		% [
			profiles.fingerprint(),
			commentary,
			introduced_concepts,
			standing.fingerprint(),
			cue_thresholds.fingerprint(),
			praise_voices.fingerprint(),
			praise_count,
			praise_last,
			praise_in_hand,
			reviewed,
		]
	)
