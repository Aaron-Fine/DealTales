# SPDX-License-Identifier: MPL-2.0
class_name HeartsGame
extends RefCounted
## A match of Hearts with no presentation: the deals, the hands, the three
## bots, the cue ledger and the running totals.
##
## [HandSession] shows one of these through the two ports and
## [HeartsRunner] plays one in a loop. Both get their result from here, so
## they cannot disagree about a score. It holds no global state.
##
## The current hand is not part of the totals until [method advance], so
## [method restart_hand] can always deal it again from its recorded deal.

## The private name of a seeded deal. It is recorded on the deal for the
## host and reaches no audience.
const SEED_PREFIX: String = "hearts.seed.%d"
## The public name of a dealt hand: the match ID and the hand number.
const HAND_ID: String = "%s/hand%d"

## The current hand, or null before [method begin_hand].
var current_round: HeartsRound:
	get:
		return _round

var rules: HeartsRules:
	get:
		return _rules

var visibility: Hearts.Visibility = Hearts.Visibility.CONCEALED:
	get:
		return _visibility

## Which profile plays each seat, as the setup chose.
var profiles: ProfileAssignment:
	get:
		return _profiles

## True for a scenario: a position written out card by card, which need
## not be a whole deal.
var is_scenario: bool:
	get:
		return _position != null

## The record of the current hand once its last trick is settled.
var scored: HandRecord:
	get:
		return _scored

## The public ID of the current hand, as the audience may see it: a
## scenario's ID, or the match ID and the hand number. It never holds a
## seed or a deal's private ID. Cue IDs are built from it.
var hand_id: StringName:
	get:
		return _hand_id

## True when the last accepted play was the one that opened hearts.
var last_play_broke_hearts: bool:
	get:
		return _broke_hearts

## Every cue ID the match has handed out, the ones carried in at setup
## included. A host stores it so that no reward is granted twice.
var consumed_cue_ids: Array[StringName]:
	get:
		return _ledger.duplicate()

## How the score cues see the match before the current hand.
var standing: MatchStanding:
	get:
		return _standing

var cue_thresholds: CueThresholds:
	get:
		return _thresholds.duplicate_thresholds()

## The card the learner was advised to play this turn, or null. Playing it
## is not judged: nobody is praised for following advice.
var advised: PlayingCard

var _rules: HeartsRules
var _visibility: Hearts.Visibility = Hearts.Visibility.CONCEALED
var _length: MatchLength
var _prefix: StringName
var _match_id: StringName
var _profiles: ProfileAssignment = ProfileAssignment.all_casual()
var _strategies: Dictionary[StrategyProfile.Kind, HeartsStrategy] = {}
var _start_totals: Array[int] = [0, 0, 0, 0]
var _totals: Array[int] = [0, 0, 0, 0]
var _hand_number: int = 1
var _random_state: int = 0
var _records: Array[HandRecord] = []
var _deal: HeartsDeal
var _position: HeartsState
var _hand_id: StringName
var _round: HeartsRound
var _hand_cues: Array[NarrativeCue] = []
var _scored: HandRecord
var _pass_decisions: Array[PassDecision] = []
var _broke_hearts: bool = false
var _thresholds: CueThresholds = CueThresholds.new()
var _standing: MatchStanding = MatchStanding.new()
## Every cue ID the match has handed out through [method take_beat], the
## carried ones first.
var _ledger: Array[StringName] = []
var _unreleased: Array[NarrativeCue] = []
var _seed_value: int = 0
var _resumable: bool = false
## Hands completed before this run began, from a resumed snapshot.
var _hands_before: int = 0
var _commentary: Commentary.Level = Commentary.Level.OFF
var _introduced: Array[StringName] = []
var _praise_voices: PraiseVoices = PraiseVoices.new()
var _praise_count: int = 0
var _praise_last: Array[int] = [0, 0, 0]
var _praise_in_hand: int = 0
## The number the match's first hand carried, across every resume.
var _first_hand_number: int = 1
var _trick_reasons: Array[Hearts.RuleReason] = []
var _trick_decisions: Array[PlayDecision] = []
var _previous: TrickView
## The judge's verdict on the learner's play in the open trick, or null.
var _standout: StandoutVerdict


## Validates the setup and takes session-owned copies. Deals nothing. When
## the report is not ok the game is unchanged. A valid setup replaces
## everything, including a finished match, so [method result] is null
## again until the new match ends.
func prepare(setup: HandSetup) -> SetupReport:
	if setup == null:
		var missing: SetupReport = SetupReport.new()
		missing.add_error(Hearts.SetupError.MISSING_SETUP)
		return missing
	var report: SetupReport = setup.validate()
	if not report.is_ok():
		return report
	# The snapshot the report validated is the only source of rules.
	_rules = HeartsRules.new(report.rules)
	_match_id = setup.match_id
	_round = null
	_scored = null
	_hand_id = &""
	_hand_cues.clear()
	_visibility = setup.visibility
	_profiles = setup.profiles
	_strategies.clear()
	for kind: StrategyProfile.Kind in StrategyProfile.kinds():
		_strategies[kind] = StrategyProfile.strategy(kind)
	_length = setup.length
	_hand_number = setup.first_hand_number
	_records.clear()
	_start_totals = setup.starting_totals.duplicate()
	_totals = _start_totals.duplicate()
	_thresholds = setup.cue_thresholds.duplicate_thresholds()
	_standing = MatchStanding.starting(_totals)
	_ledger = setup.consumed_cue_ids.duplicate()
	_unreleased.clear()
	_deal = null
	_position = null
	_random_state = 0
	_seed_value = setup.seed_value
	_resumable = setup.source == HandSetup.Source.SEED
	_hands_before = 0
	_commentary = setup.commentary
	_introduced = setup.introduced_concepts.duplicate()
	_praise_voices = setup.praise_voices.duplicate_voices()
	_praise_count = setup.praise_count
	_praise_last = setup.praise_last.duplicate()
	_praise_in_hand = setup.praise_in_hand
	_first_hand_number = setup.first_hand_number
	match setup.source:
		HandSetup.Source.SEED:
			_prefix = StringName(SEED_PREFIX % setup.seed_value)
			_random_state = DealRandom.from_seed(setup.seed_value).state
			if setup.resume_from != null:
				_resume(setup.resume_from)
		HandSetup.Source.DEAL:
			_deal = setup.deal
		HandSetup.Source.FIXTURE:
			_position = report.initial_state.duplicate_state()
	return report


## Takes up a match where a snapshot left it: the totals, the next deal's
## random state and what the score cues remember. The rules, the profiles
## and the rest came through the setup, which was built from the snapshot.
func _resume(mark: HandBoundary) -> void:
	_totals = mark.totals.duplicate()
	_random_state = mark.random_state
	_hands_before = mark.hands_played
	_first_hand_number = mark.first_hand_number
	_standing = MatchStanding.new()
	_standing.last_sole_leader = mark.standing.last_sole_leader
	_standing.deepest = mark.standing.deepest.duplicate()


## Starts the current hand from its deal. The first call of a seeded hand
## draws the deal and records it. Every later call uses the record.
func begin_hand() -> void:
	if _position != null:
		_hand_id = _position.fixture_id
		_round = HeartsRound.from_position(_rules, _position, _hand_number)
	else:
		if _deal == null:
			_deal = HeartsDeal.from_random(_prefix, _hand_number, _random_state)
		_hand_id = StringName(HAND_ID % [_match_id, _hand_number])
		_round = HeartsRound.from_deal(_rules, _deal, _hand_id)
	_hand_cues.clear()
	_unreleased.clear()
	_pass_decisions.clear()
	_trick_reasons.clear()
	_trick_decisions.clear()
	_previous = null
	_standout = null
	_broke_hearts = false
	advised = null
	_scored = null


## Plays the same hand again from the same deal. Totals and the cues of
## earlier hands stay. The cues of this hand are dropped. The IDs of those
## already handed out stay in the ledger, so such a cue raised again under
## the same ID is not fresh.
func restart_hand() -> void:
	begin_hand()


## Match totals before the current hand, indexed by [enum Hearts.Seat].
func totals() -> Array[int]:
	return _totals.duplicate()


## Totals with the current hand added, once it is scored.
func projected_totals() -> Array[int]:
	return _scored.totals_after if _scored != null else totals()


## What a bot would pass, decided from its own observation alone.
func bot_pass(seat: Hearts.Seat) -> PassDecision:
	return StrategyProfile.choose_pass(
		_profiles.for_seat(seat), _round.observation(seat), _rules.snapshot.policies.pass_count
	)


## Fixes the pass of every given seat that has not passed yet.
func submit_bot_passes(seats: Array[Hearts.Seat]) -> void:
	var decisions: Array[PassDecision] = []
	for seat: Hearts.Seat in seats:
		if not _round.has_passed(seat):
			decisions.append(bot_pass(seat))
	for decision: PassDecision in decisions:
		if _round.submit_pass(decision.seat, decision.cards).allowed:
			_pass_decisions.append(decision)


## The passes the bots chose this hand, with their reasons, in the order
## they were fixed. They name hidden cards: host side only.
func pass_decisions() -> Array[PassDecision]:
	return _pass_decisions.duplicate()


## Plays a card in the current hand when the rules allow it. A refused
## play changes nothing. The session and the runner both play through
## here, so both record the same facts about a play. [param decision] is
## the bot's own account of the card, kept for the look back at the trick.
func play(seat: Hearts.Seat, card: PlayingCard, decision: PlayDecision = null) -> RuleResult:
	var was_broken: bool = _round.hearts_broken
	var number: int = _round.tricks().size() + 1
	# What the learner could know before the card leaves the hand. Only
	# the learner's plays are judged, so no bot is ever praised.
	var seen: SeatObservation = null
	if Hearts.is_learner(seat) and _thresholds.standout_points > 0 and card != advised:
		seen = _round.observation(seat)
	# The reason kept for the look back at the trick is worked out from
	# the card and the public state, before the play and with no hand
	# read, so it cannot tell of a card nobody has seen.
	var shown: Hearts.RuleReason = Hearts.RuleReason.NOT_IN_HAND
	if card != null:
		shown = _round.played_reason(card)
	var verdict: RuleResult = _round.play(seat, card)
	_broke_hearts = verdict.allowed and _round.hearts_broken and not was_broken
	if verdict.allowed and Hearts.is_learner(seat):
		advised = null
	if verdict.allowed:
		_trick_reasons.append(shown)
		_trick_decisions.append(decision)
		if seen != null:
			_standout = StandoutJudge.judge(
				seen, card, _rules.snapshot, _thresholds.standout_points
			)
	var restricted: bool = (
		_rules.snapshot.policies.hearts_breaking != HeartsPolicies.HeartsBreaking.ANY_TIME
	)
	if _broke_hearts and restricted:
		_add_cue(NarrativeCue.hearts_broken(_trick_id(number), TrickPlay.new(seat, card)))
	return verdict


## What a bot would play, decided from its own observation alone.
func bot_play(seat: Hearts.Seat) -> PlayDecision:
	return _strategies[_profiles.for_seat(seat)].choose(_round.observation(seat))


## Settles the complete trick and records a queen_taken cue when the queen
## of spades was in it, and a standout_play cue when the judge found the
## learner's card in it particularly good. After the last trick the hand
## is scored.
func settle_trick() -> TrickResult:
	var number: int = _round.tricks().size() + 1
	var trick: TrickResult = _round.capture()
	if trick == null:
		return null
	# A bot's reason rests on its hand. It is kept only for an open table.
	var open: bool = _visibility == Hearts.Visibility.OPEN
	var none: Array[PlayDecision] = []
	_previous = TrickView.new(
		_hand_id, number, trick, _trick_reasons, _trick_decisions if open else none
	)
	_trick_reasons.clear()
	_trick_decisions.clear()
	var trick_kinds: Array[StringName] = []
	if trick.queen_of_spades_taken():
		trick_kinds.append(NarrativeCue.QUEEN_TAKEN)
		_add_cue(
			NarrativeCue.new(
				NarrativeCue.QUEEN_TAKEN, _trick_id(number), trick.winner, trick.points
			)
		)
	if _standout != null and _standout.is_standout:
		# The judgment was fixed before the play. It is told only now, with
		# the trick settled. It names the queen's cue as related and is not
		# named by it, since the queen's cue is public in every mode.
		_add_cue(NarrativeCue.standout_play(_trick_id(number), _standout, open).relate(trick_kinds))
	_standout = null
	if _round.phase == HeartsRound.Phase.SCORED:
		_scored = HandRecord.new(_hand_id, _round, _hand_cues, _totals)
		# Whether the match is over is read from the record. Then the
		# score cues join it.
		var over: bool = is_match_over()
		for cue: NarrativeCue in ScoreCues.resolve(
			_hand_id, _standing, _totals, _round.score, _thresholds, over
		):
			_add_cue(cue)
		_scored = HandRecord.new(_hand_id, _round, _hand_cues, _totals)
	return trick


## The last settled trick of the current hand, or null before the first
## is settled. Reading it changes nothing.
func previous_trick() -> TrickView:
	return _previous


## The cues of the current hand so far.
func hand_cues() -> Array[NarrativeCue]:
	return _hand_cues.duplicate()


## The cues that may be released now and have not been, as one beat, or
## null when there is none. A cue is handed out once per run of a hand.
##
## This is the moment a cue is consumed. Its ID joins the ledger here and
## not when it was raised, so a hand restarted or a snapshot stored
## between the two still has the cue fresh the next time it is raised.
func take_beat(release: NarrativeCue.Release) -> CueBeat:
	var due: Array[NarrativeCue] = []
	for cue: NarrativeCue in _unreleased:
		if cue.release == release:
			due.append(cue)
	if due.is_empty():
		return null
	var fresh: Array[NarrativeCue] = []
	for cue: NarrativeCue in due:
		_unreleased.erase(cue)
		if not _ledger.has(cue.id):
			_ledger.append(cue.id)
			fresh.append(cue)
	return CueBeat.new(due, fresh)


func _trick_id(number: int) -> StringName:
	return StringName("%s/trick%d" % [_hand_id, number])


## Records a cue. From here it is a fact of the match and is closed.
func _add_cue(cue: NarrativeCue) -> void:
	cue.close()
	_hand_cues.append(cue)
	_unreleased.append(cue)


## True when the scored hand is the last of the match.
func is_match_over() -> bool:
	if _scored == null or _length == null:
		return false
	match _length.kind:
		MatchLength.Kind.ONE_HAND:
			return true
		MatchLength.Kind.FIXED_HANDS:
			return _hands_before + _records.size() + 1 >= _length.hand_count
	return _rules.snapshot.policies.ends_match(_scored.totals_after)


## True when a seat has reached the target and the match goes on, because
## seats are level on the lowest total and the rules say to play on.
func plays_on_level() -> bool:
	if _scored == null or _length == null or _length.kind != MatchLength.Kind.TO_TARGET:
		return false
	var highest: int = _scored.totals_after.max()
	return highest >= _rules.snapshot.policies.target_score and not is_match_over()


## Adds the scored hand to the match and moves to the next deal. Does
## nothing while the hand is unscored or the match is over.
func advance() -> void:
	if _scored == null or is_match_over():
		return
	_records.append(_scored)
	_totals = _scored.totals_after
	_standing = _standing.after(_totals)
	_random_state = _deal.random_after
	_hand_number += 1
	_praise_in_hand = 0
	_deal = null
	begin_hand()


## The result of the match, or null until its last hand is scored.
func result() -> MatchResult:
	if not is_match_over():
		return null
	var played: Array[HandRecord] = _records.duplicate()
	played.append(_scored)
	return MatchResult.new(played, _length, _start_totals, boundary())


## Where the match stands for a host that wants to go on later: at the
## start of the current hand, or after the last hand once the match is
## over. A match resumed from it deals the current hand again from the
## same random state. Host side only: it names the seed.
func boundary() -> HandBoundary:
	var over: bool = is_match_over()
	var mark: HandBoundary = HandBoundary.new()
	mark.rules = _rules.snapshot
	mark.match_id = _match_id
	mark.resumable = _resumable
	mark.seed_value = _seed_value
	mark.length = _length
	mark.starting_totals = _start_totals.duplicate()
	mark.totals = _scored.totals_after if over else _totals.duplicate()
	mark.hands_played = _hands_before + _records.size() + (1 if over else 0)
	mark.first_hand_number = _first_hand_number
	mark.next_hand_number = _hand_number + (1 if over else 0)
	mark.random_state = _random_state
	if over:
		mark.random_state = _deal.random_after if _deal != null else 0
	mark.match_over = over
	mark.visibility = _visibility
	mark.profiles = _profiles
	mark.commentary = _commentary
	mark.introduced_concepts = _introduced.duplicate()
	mark.praise_voices = _praise_voices.duplicate_voices()
	mark.praise_count = _praise_count
	mark.praise_last = _praise_last.duplicate()
	mark.praise_in_hand = 0 if over else _praise_in_hand
	mark.standing = _standing.after(mark.totals)
	mark.cue_thresholds = _thresholds.duplicate_thresholds()
	# The whole ledger, the cues the hand in play has handed out so far
	# included: when that hand is dealt again after a resume, they are
	# not fresh. A cue raised and not yet handed out is not in it.
	mark.consumed_cue_ids = _ledger.duplicate()
	return mark


## The whole match as one line, for comparing state before and after.
func fingerprint() -> String:
	return (
		"hand=%d totals=%s random=%d records=%d cues=%d scored=%s | %s"
		% [
			_hand_number,
			_totals,
			_random_state,
			_records.size(),
			_hand_cues.size(),
			_scored != null,
			_round.fingerprint() if _round != null else "",
		]
	)
