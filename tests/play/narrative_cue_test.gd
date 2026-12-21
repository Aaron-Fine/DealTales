# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The factual cues of a Hearts match and how they are grouped: hearts
## broken, the moon, the lead, a tie, a major reversal and a comeback.
## N01, N02, the calibration and host contract of the narrative events
## document, and the Hearts rows of its regression matrix.

const WILLIAM: Hearts.Seat = Hearts.Seat.WILLIAM
const EMILY: Hearts.Seat = Hearts.Seat.EMILY
const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER
const JAMES: Hearts.Seat = Hearts.Seat.JAMES
const HAND: StringName = &"match7/hand4"
const REVERSAL_LINE: StringName = LessonLine.CUE_MAJOR_REVERSAL
const KNOWN_KINDS: Array[StringName] = [
	NarrativeCue.QUEEN_TAKEN,
	NarrativeCue.HEARTS_BROKEN,
	NarrativeCue.MOON_SHOT,
	NarrativeCue.LEAD_CHANGE,
	NarrativeCue.TIE,
	NarrativeCue.MAJOR_REVERSAL,
	NarrativeCue.COMEBACK_WIN,
	NarrativeCue.STANDOUT_PLAY,
]


func _plain(points: Array[int]) -> HandScore:
	return HandScore.new(points, points, false, WILLIAM)


## Totals as a standing: the leader of the first totals is remembered
## while the later ones are put on the board.
func _standing(history: Array[Array]) -> MatchStanding:
	var standing: MatchStanding = MatchStanding.new()
	for entry: Array in history:
		standing = standing.after(_ints(entry))
	return standing


func _ints(values: Array) -> Array[int]:
	var typed: Array[int] = []
	typed.assign(values)
	return typed


func _resolve(
	history: Array[Array], points: Array[int], thresholds: CueThresholds = null, over: bool = false
) -> Array[NarrativeCue]:
	return ScoreCues.resolve(
		HAND,
		_standing(history),
		_ints(history[history.size() - 1]),
		_plain(points),
		thresholds if thresholds != null else CueThresholds.new(),
		over
	)


func _kinds(cues: Array[NarrativeCue]) -> Array[String]:
	var kinds: Array[String] = []
	for cue: NarrativeCue in cues:
		kinds.append(String(cue.kind))
	return kinds


## William holds every high card of the moon deal and takes every trick.
func _moon_setup(level: Commentary.Level = Commentary.Level.OFF) -> HandSetup:
	var setup: HandSetup = HandSetup.from_deal(
		HandTestSupport.standard_ruleset(), HandTestSupport.moon_deal(), Hearts.Visibility.OPEN
	)
	setup.starting_totals = [58, 42, 64, 70]
	setup.cue_thresholds = CueThresholds.of(20, 0)
	setup.match_id = &"match7"
	setup.commentary = level
	return setup


func test_margin_is_progress_over_the_best_other_seat() -> void:
	var totals: Array[int] = [58, 42, 64, 70]
	assert_int(MatchStanding.margin(totals, WILLIAM)).is_equal(-16)
	assert_int(MatchStanding.margin(totals, EMILY)).is_equal(16)
	assert_int(MatchStanding.margin(totals, JAMES)).is_equal(-28)
	var later: Array[int] = [58, 68, 90, 96]
	assert_int(MatchStanding.margin(later, WILLIAM)).is_equal(10)
	assert_int(MatchStanding.margin(later, EMILY)).is_equal(-10)
	var level: Array[int] = [10, 10, 30, 12]
	assert_int(MatchStanding.margin(level, WILLIAM)).is_equal(0)
	assert_array(MatchStanding.leaders(level)).is_equal([WILLIAM, EMILY])


func test_the_worked_fixture_raises_a_moon_shot_and_a_major_reversal() -> void:
	var harness: HandHarness = HandHarness.started(_moon_setup())
	var result: MatchResult = harness.play_out()
	assert_array(result.totals).is_equal([58, 68, 90, 96])
	var settle: Array[NarrativeCue] = []
	for cue: NarrativeCue in result.cues:
		if cue.release == NarrativeCue.Release.AFTER_SCORE_DISPLAY:
			settle.append(cue)
	assert_array(_kinds(settle)).is_equal(["moon_shot", "major_reversal"])
	var reversal: NarrativeCue = settle[1]
	(
		assert_dict(reversal.to_data())
		. is_equal(
			{
				"version": 1,
				"id": "match7/hand4/settle/major_reversal/william",
				"kind": "major_reversal",
				"subject": "william",
				"audience": "public",
				"release": "after_score_display",
				"evidence": "resolved_score",
				"margin_before": -16,
				"margin_after": 10,
				"swing": 26,
				"unit": "points",
				"penalty": 0,
				"cards": [],
				"seats": [],
				"related": ["moon_shot"],
				"skill_credit": null,
			}
		)
	)
	assert_array(settle[0].related).is_equal([NarrativeCue.MAJOR_REVERSAL])
	assert_int(settle[0].penalty).is_equal(26)
	assert_str(String(settle[0].id)).is_equal("match7/hand4/settle/moon_shot/william")


func test_the_worked_fixture_below_its_threshold_is_only_a_moon_shot() -> void:
	# A swing of 26 against a threshold of 27, and with the cue switched off.
	for swing: int in [27, 0]:
		var setup: HandSetup = _moon_setup()
		setup.cue_thresholds = CueThresholds.of(swing, 0)
		var result: MatchResult = HandHarness.started(setup).play_out()
		assert_bool(result.has_cue(NarrativeCue.MOON_SHOT)).is_true()
		assert_bool(result.has_cue(NarrativeCue.MAJOR_REVERSAL)).is_false()


func test_matrix_two_facts_make_one_reaction() -> void:
	var harness: HandHarness = HandHarness.started(_moon_setup(Commentary.Level.RULES))
	var memory: Array[StringName] = TeachingConcept.all()
	memory.erase(TeachingConcept.MOON)
	harness.session.close()
	var setup: HandSetup = _moon_setup(Commentary.Level.RULES)
	setup.introduced_concepts = memory
	harness = HandHarness.started(setup)
	var result: MatchResult = harness.play_out()
	var cue_lines: Array[LessonLine] = []
	for line: LessonLine in harness.lines.lines:
		if String(line.key).begins_with("cue_"):
			cue_lines.append(line)
	assert_int(cue_lines.size()).is_equal(1)
	var line: LessonLine = cue_lines[0]
	assert_str(String(line.key)).is_equal("cue_major_reversal")
	assert_bool(line.awaits_advance).is_true()
	assert_array(_kinds(line.cues)).is_equal(["major_reversal", "moon_shot"])
	assert_str(line.rule_text).is_equal(
		(
			"William trailed by 16 points before this hand and now leads by 10 points."
			+ " William took every penalty card, 26 points. That is shooting the moon:"
			+ " William scores 0 for the hand and every other seat scores 26."
		)
	)
	# One beat after the score and each cue in the ledger once.
	var score_beats: Array[CueBeat] = []
	for beat: CueBeat in harness.beats:
		if beat.release == NarrativeCue.Release.AFTER_SCORE_DISPLAY:
			score_beats.append(beat)
	assert_int(score_beats.size()).is_equal(1)
	assert_str(String(score_beats[0].headline.kind)).is_equal("major_reversal")
	assert_int(score_beats[0].fresh.size()).is_equal(2)
	var ids: Dictionary[StringName, bool] = {}
	for id: StringName in result.cue_ids:
		assert_bool(ids.has(id)).is_false()
		ids[id] = true
	assert_array(harness.session.introduced_concepts()).contains([TeachingConcept.MOON])


func test_matrix_a_moon_completed_by_the_only_legal_card_is_a_special_result() -> void:
	var harness: HandHarness = HandHarness.started(_moon_setup())
	var result: MatchResult = harness.play_out()
	# The last card of every hand is the only one its seat holds.
	var last: HandAction = result.hands[0].actions[result.hands[0].actions.size() - 1]
	assert_int(last.seat).is_equal(JAMES)
	assert_bool(result.has_cue(NarrativeCue.MOON_SHOT)).is_true()
	for cue: NarrativeCue in result.cues:
		assert_array(KNOWN_KINDS).contains([cue.kind])
		assert_bool(cue.has_skill_credit).is_false()
		assert_bool(cue.to_data()["skill_credit"] == null).is_true()
		assert_int(cue.audience).is_equal(NarrativeCue.Audience.PUBLIC)
	# No line of the run praises anyone.
	var talking: HandHarness = HandHarness.started(_moon_setup(Commentary.Level.FULL))
	talking.play_out()
	for line: LessonLine in talking.lines.lines:
		for word: String in ["well played", "clever", "best", "good", "brilliant", "lucky"]:
			assert_str(line.rule_text.to_lower()).not_contains(word)


func test_matrix_restart_during_the_beat_gives_a_fresh_hand_and_no_second_reward() -> void:
	var harness: HandHarness = HandHarness.started(_moon_setup(Commentary.Level.RULES))
	var guard: int = 0
	while harness.lines.current == null or harness.lines.current.key != REVERSAL_LINE:
		guard += 1
		assert_bool(guard < 500 and (harness.step() or harness.act())).is_true()
	var old_step: int = harness.lines.current_step_id
	assert_array(harness.results).is_empty()
	var first_ids: Array[StringName] = harness.session.observe().cue_ids
	assert_int(first_ids.size()).is_greater(2)
	harness.session.restart()
	# The hand starts over with no cue, and the old advance is stale.
	assert_array(harness.session.observe().cue_ids).is_empty()
	assert_array(harness.session.observe().totals).is_equal([58, 42, 64, 70])
	var digest: String = harness.digest()
	harness.lines.report_advanced(old_step)
	assert_str(harness.digest()).is_equal(digest)
	assert_array(harness.results).is_empty()
	var beats_before: int = harness.beats.size()
	var result: MatchResult = harness.play_out()
	assert_array(result.cue_ids).is_equal(first_ids)
	# The same facts under the same IDs: told again, rewarded once.
	for beat: CueBeat in harness.beats.slice(beats_before):
		assert_array(beat.cues).is_not_empty()
		assert_array(beat.fresh).is_empty()
	assert_int(harness.lines.count(LessonLine.CUE_MAJOR_REVERSAL)).is_equal(2)


func test_a_host_may_restart_from_inside_a_beat() -> void:
	var harness: HandHarness = HandHarness.started(_moon_setup())
	harness.on_beat = harness.session.restart
	var result: MatchResult = harness.play_out()
	assert_object(result).is_not_null()
	assert_int(harness.table.shown.size()).is_equal(2)
	assert_int(harness.results.size()).is_equal(1)
	assert_array(result.totals).is_equal([58, 68, 90, 96])


func test_a_new_sole_leader_is_a_lead_change_with_its_margins() -> void:
	var cues: Array[NarrativeCue] = _resolve([[10, 5, 20, 20]], [0, 13, 0, 13])
	assert_array(_kinds(cues)).is_equal(["lead_change"])
	var cue: NarrativeCue = cues[0]
	assert_int(cue.subject).is_equal(WILLIAM)
	assert_int(cue.margin_before).is_equal(-5)
	assert_int(cue.margin_after).is_equal(8)
	assert_int(cue.swing).is_equal(13)
	assert_str(String(cue.id)).is_equal("match7/hand4/settle/lead_change/william")
	assert_bool(cue.is_minor).is_true()
	# The same leader again is no news.
	assert_array(_resolve([[10, 5, 20, 20]], [13, 0, 13, 0])).is_empty()
	# The first leader of a match is one.
	assert_array(_kinds(_resolve([[0, 0, 0, 0]], [0, 5, 8, 13]))).is_equal(["lead_change"])


func test_the_last_sole_leader_is_kept_through_a_tie() -> void:
	# William led, Emily drew level, then William leads again: no change.
	var history: Array[Array] = [[10, 15, 30, 30], [20, 20, 30, 30]]
	assert_array(_resolve(history, [0, 6, 10, 10])).is_empty()
	# Emily comes out of the tie ahead instead: the lead has changed hands.
	var cues: Array[NarrativeCue] = _resolve(history, [6, 0, 10, 10])
	assert_array(_kinds(cues)).is_equal(["lead_change"])
	assert_int(cues[0].subject).is_equal(EMILY)
	assert_int(cues[0].margin_before).is_equal(0)


func test_matrix_a_tie_then_a_narrow_lead_is_never_a_major_reversal() -> void:
	var eager: CueThresholds = CueThresholds.of(1, 1)
	var tie: Array[NarrativeCue] = _resolve([[10, 15, 30, 30]], [5, 0, 10, 11], eager)
	assert_array(_kinds(tie)).is_equal(["tie"])
	assert_array(tie[0].seats).is_equal([WILLIAM, EMILY])
	assert_bool(tie[0].has_subject).is_false()
	assert_bool(tie[0].has_margins).is_false()
	assert_str(String(tie[0].id)).is_equal("match7/hand4/settle/tie")
	assert_bool(tie[0].to_data()["subject"] == null).is_true()
	assert_array(tie[0].to_data()["seats"]).is_equal(["william", "emily"])
	# Emily leaves the tie one point ahead: a lead change from margin zero.
	var history: Array[Array] = [[10, 15, 30, 30], [15, 15, 40, 41]]
	var lead: Array[NarrativeCue] = _resolve(history, [1, 0, 12, 13], eager)
	assert_array(_kinds(lead)).is_equal(["lead_change"])
	assert_int(lead[0].margin_before).is_equal(0)
	assert_int(lead[0].margin_after).is_equal(1)
	# The same seats still level after another hand is no second tie.
	assert_array(_resolve(history, [0, 0, 13, 13], eager)).is_empty()
	# A third seat joining them is a new tie.
	var joined: Array[NarrativeCue] = _resolve([[15, 15, 10, 41]], [0, 0, 5, 21], eager)
	assert_array(joined[0].seats).is_equal([WILLIAM, EMILY, LEARNER])


func test_a_major_reversal_needs_a_trailer_who_now_leads_by_the_swing() -> void:
	var twenty: CueThresholds = CueThresholds.of(20, 0)
	# From 16 behind to 10 ahead is 26: a reversal, and no lead_change too.
	var cues: Array[NarrativeCue] = _resolve([[58, 42, 64, 70]], [0, 26, 26, 26], twenty)
	assert_array(_kinds(cues)).is_equal(["major_reversal"])
	assert_bool(cues[0].is_minor).is_false()
	# From 16 behind to 3 ahead is 19: only the lead changes.
	var short: Array[NarrativeCue] = _resolve([[58, 42, 64, 70]], [0, 19, 13, 0], twenty)
	assert_array(_kinds(short)).is_equal(["lead_change"])
	# From 16 behind to level is no reversal however large the threshold.
	var level: Array[NarrativeCue] = _resolve([[58, 42, 64, 70]], [0, 16, 10, 0], twenty)
	assert_array(_kinds(level)).is_equal(["tie"])
	# Exactly the threshold counts.
	var exact: Array[NarrativeCue] = _resolve([[58, 42, 64, 70]], [0, 20, 6, 0], twenty)
	assert_array(_kinds(exact)).is_equal(["major_reversal"])
	assert_int(exact[0].swing).is_equal(20)
	# D1: William and Emily shared the lead and the learner was strictly
	# behind them, so the learner did trail. The learner's moon puts them
	# 16 ahead: a swing of 26 and a reversal. "A tie at either end" means
	# the seat itself sharing the lead, not the seats ahead of it.
	var past_a_tie: Array[NarrativeCue] = _resolve([[10, 10, 20, 30]], [26, 26, 0, 26], twenty)
	assert_array(_kinds(past_a_tie)).is_equal(["major_reversal"])
	assert_int(past_a_tie[0].subject).is_equal(Hearts.Seat.LEARNER)
	assert_int(past_a_tie[0].margin_before).is_equal(-10)
	assert_int(past_a_tie[0].margin_after).is_equal(16)


func test_the_hand_that_ends_the_match_leaves_the_result_to_say_who_won() -> void:
	var over: Array[NarrativeCue] = _resolve([[10, 5, 20, 20]], [0, 13, 0, 13], null, true)
	assert_array(over).is_empty()
	var tied: Array[NarrativeCue] = _resolve([[10, 5, 20, 20]], [0, 5, 0, 21], null, true)
	assert_array(tied).is_empty()


func test_a_comeback_win_needs_one_winner_who_trailed_by_the_deficit() -> void:
	var thirty: CueThresholds = CueThresholds.of(0, 30)
	# William was 30 behind after the first hand and wins alone.
	var history: Array[Array] = [[40, 10, 20, 20], [50, 60, 70, 80]]
	var won: Array[NarrativeCue] = _resolve(history, [0, 13, 13, 0], thirty, true)
	assert_array(_kinds(won)).is_equal(["comeback_win"])
	assert_int(won[0].subject).is_equal(WILLIAM)
	assert_int(won[0].margin_before).is_equal(-30)
	assert_int(won[0].margin_after).is_equal(23)
	assert_bool(won[0].is_minor).is_false()
	# The match is not over yet: no result, no comeback.
	assert_array(_kinds(_resolve(history, [0, 13, 13, 0], thirty))).is_empty()
	# 29 behind is not 30.
	var near: Array[Array] = [[39, 10, 20, 20], [50, 60, 70, 80]]
	assert_array(_resolve(near, [0, 13, 13, 0], thirty, true)).is_empty()
	# A shared win is no comeback win.
	var shared: Array[Array] = [[40, 10, 20, 20], [50, 50, 70, 80]]
	assert_array(_resolve(shared, [13, 13, 0, 0], thirty, true)).is_empty()
	# Switched off.
	assert_array(_resolve(history, [0, 13, 13, 0], CueThresholds.new(), true)).is_empty()


func test_a_last_hand_can_hold_a_reversal_and_a_comeback_in_one_beat() -> void:
	var both: CueThresholds = CueThresholds.of(20, 15)
	var cues: Array[NarrativeCue] = ScoreCues.resolve(
		HAND,
		_standing([[58, 42, 64, 70]]),
		[58, 42, 64, 70],
		HandScore.new([26, 0, 0, 0], [0, 26, 26, 26], true, WILLIAM),
		both,
		true
	)
	var beat: CueBeat = CueBeat.new(cues, cues)
	assert_array(_kinds(beat.cues)).is_equal(["comeback_win", "major_reversal", "moon_shot"])
	assert_str(String(beat.headline.kind)).is_equal("comeback_win")
	assert_array(beat.headline.related).is_equal(
		[NarrativeCue.MOON_SHOT, NarrativeCue.MAJOR_REVERSAL]
	)


func test_cue_text_states_the_numbers_and_nothing_else() -> void:
	var harness: HandHarness = HandHarness.started(_moon_setup())
	harness.play_out()
	var board: ScoreBoard = harness.table.boards[0]
	var lead: NarrativeCue = _resolve([[10, 5, 20, 20]], [0, 13, 0, 13])[0]
	assert_str(HeartsCueText.cue_text(lead, board)).is_equal("William now leads by 8 points.")
	var you: NarrativeCue = _resolve([[10, 5, 6, 20]], [3, 2, 0, 13])[0]
	assert_str(HeartsCueText.cue_text(you, board)).is_equal("You now lead by 1 point.")
	var tie: NarrativeCue = _resolve([[10, 15, 12, 30]], [5, 0, 3, 11])[0]
	assert_str(HeartsCueText.cue_text(tie, board)).is_equal(
		"William, Emily and you now share the lead."
	)
	var won: NarrativeCue = _resolve(
		[[40, 10, 20, 20], [50, 60, 70, 80]], [0, 13, 13, 0], CueThresholds.of(0, 30), true
	)[0]
	assert_str(HeartsCueText.cue_text(won, board)).is_equal(
		"William once trailed by 30 points and wins the match."
	)


func test_hearts_broken_is_raised_once_by_the_play_that_opens_hearts() -> void:
	for seed_value: int in [1, 2, 3, 4]:
		var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(seed_value))
		var result: MatchResult = harness.play_out()
		var broken: Array[NarrativeCue] = result.cues_of(NarrativeCue.HEARTS_BROKEN)
		assert_int(broken.size()).is_equal(1)
		var cue: NarrativeCue = broken[0]
		# The first heart of the hand, found from the plays everyone saw.
		var first_heart: TrickPlay = null
		for play: TrickPlay in harness.table.animations:
			if first_heart == null and play.card.is_heart():
				first_heart = play
		assert_array(cue.cards).is_equal([first_heart.card])
		assert_int(cue.subject).is_equal(first_heart.seat)
		assert_int(cue.release).is_equal(NarrativeCue.Release.AFTER_PLAY)
		assert_int(cue.evidence).is_equal(NarrativeCue.Evidence.PUBLIC_PLAY)
		assert_str(String(cue.id)).starts_with("hearts.match/hand1/trick")
		assert_str(String(cue.id)).ends_with("/hearts_broken")
		var released: int = 0
		for beat: CueBeat in harness.beats:
			if beat.has_kind(NarrativeCue.HEARTS_BROKEN):
				released += 1
				assert_int(beat.release).is_equal(NarrativeCue.Release.AFTER_PLAY)
		assert_int(released).is_equal(1)
	# Where the queen opens hearts too, the queen can be the card.
	var queen_first: int = 0
	for seed_value: int in range(12):
		var setup: HandSetup = HandTestSupport.seeded(seed_value)
		setup.ruleset = HandTestSupport.ruleset_with(
			&"hearts_breaking", HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED
		)
		var result: MatchResult = HeartsRunner.new().run(setup)
		var cue: NarrativeCue = result.cues_of(NarrativeCue.HEARTS_BROKEN)[0]
		if cue.cards[0].is_queen_of_spades():
			queen_first += 1
	assert_int(queen_first).is_greater(0)
	# Where a heart may always be led, nothing is broken.
	var free: HandSetup = HandTestSupport.seeded(1)
	free.ruleset = HandTestSupport.ruleset_with(
		&"hearts_breaking", HeartsPolicies.HeartsBreaking.ANY_TIME
	)
	assert_bool(HeartsRunner.new().run(free).has_cue(NarrativeCue.HEARTS_BROKEN)).is_false()


func test_a_beat_is_released_at_its_moment_and_never_twice() -> void:
	var harness: HandHarness = HandHarness.started(
		HandTestSupport.seeded(6, MatchLength.fixed_hands(3))
	)
	var result: MatchResult = harness.play_out()
	var released: Array[StringName] = []
	for beat: CueBeat in harness.beats:
		for cue: NarrativeCue in beat.cues:
			assert_int(cue.release).is_equal(beat.release)
			assert_bool(released.has(cue.id)).is_false()
			released.append(cue.id)
		assert_array(beat.fresh).is_equal(beat.cues)
	released.sort()
	var expected: Array[StringName] = result.cue_ids
	expected.sort()
	assert_array(released).is_equal(expected)
	assert_array(result.boundary.consumed_cue_ids).is_equal(result.cue_ids)


## Plays a match as the harness's learner does. At each of the learner's
## turns it reads what the session shows its audience, the learner's own
## cards, the legal ones and the cards played so far, and asks
## [StandoutOracle] whether the card about to be played is a standout.
## Returns the IDs of the cues that follow from that.
func _play_and_judge_from_the_table(harness: HandHarness) -> Array[String]:
	var oracle: StandoutOracle = StandoutOracle.of(1, 13, CueThresholds.DEFAULT_STANDOUT_POINTS)
	var expected: Array[String] = []
	var hand_number: int = 0
	var hand_start: int = 0
	var guard: int = 0
	while guard < 2000:
		guard += 1
		harness.run()
		if harness.phase() != HandObservation.Phase.LEARNER_INPUT:
			if not harness.act():
				break
			continue
		var seen: HandObservation = harness.session.observe()
		if seen.hand_number != hand_number:
			hand_number = seen.hand_number
			hand_start = harness.table.animations.size() - seen.trick.size()
		var gone: Array[PlayingCard] = []
		var holders: Array[int] = []
		var settled: Array[TrickPlay] = harness.table.animations.slice(
			hand_start, harness.table.animations.size() - seen.trick.size()
		)
		for first: int in range(0, settled.size(), 4):
			var winner: TrickPlay = settled[first]
			var costs: bool = false
			for play: TrickPlay in settled.slice(first, first + 4):
				gone.append(play.card)
				costs = costs or play.card.is_heart() or play.card.is_queen_of_spades()
				if play.card.suit == winner.card.suit and play.card.rank > winner.card.rank:
					winner = play
			if costs and not holders.has(winner.seat):
				holders.append(winner.seat)
		var seats: Array[int] = []
		var cards: Array[PlayingCard] = []
		for play: TrickPlay in seen.trick:
			seats.append(play.seat)
			cards.append(play.card)
		var chosen: PlayingCard = PlayingCard.from_id(StringName(harness.table.legal_ids()[0]))
		var held: Array[PlayingCard] = seen.table.seats[LEARNER].cards
		if oracle.points(LEARNER, held, seen.legal_cards, chosen, seats, cards, gone, holders) > 0:
			expected.append("%s/trick%d/standout_play" % [seen.hand_id, seen.tricks_settled + 1])
		harness.act()
	return expected


func test_n02_every_cue_follows_from_what_the_audience_was_shown() -> void:
	# The cues of concealed matches, rebuilt from the plays animated, the
	# scores displayed and, for a standout, the learner's own cards as the
	# table showed them. No other hand is looked at.
	var standouts: int = 0
	for seed_value: int in [3, 8, 21, 34, 16, 25, 44, 61, 77]:
		var setup: HandSetup = HandTestSupport.seeded(seed_value, MatchLength.fixed_hands(4))
		setup.profiles = ProfileAssignment.teaching()
		var harness: HandHarness = HandHarness.started(setup)
		var judged: Array[String] = _play_and_judge_from_the_table(harness)
		standouts += judged.size()
		var result: MatchResult = harness.results[0]
		var expected: Array[String] = []
		var play_index: int = 0
		var last_leader: int = -1
		for hand_index: int in range(4):
			var hand_id: String = "hearts.match/hand%d" % (hand_index + 1)
			var broken: bool = false
			for trick_number: int in range(1, 14):
				var trick: Array[TrickPlay] = harness.table.animations.slice(
					play_index, play_index + 4
				)
				play_index += 4
				var queen: bool = false
				for play: TrickPlay in trick:
					if play.card.is_heart() and not broken:
						broken = true
						expected.append("%s/trick%d/hearts_broken" % [hand_id, trick_number])
					queen = queen or play.card.is_queen_of_spades()
				if queen:
					expected.append("%s/trick%d/queen_taken" % [hand_id, trick_number])
				var standout: String = "%s/trick%d/standout_play" % [hand_id, trick_number]
				if judged.has(standout):
					expected.append(standout)
			var board: ScoreBoard = harness.table.boards[hand_index]
			if board.has_shooter:
				var shooter: String = String(Hearts.seat_key(board.shooter))
				expected.append("%s/settle/moon_shot/%s" % [hand_id, shooter])
			var was_tied: Array[Hearts.Seat] = MatchStanding.leaders(board.totals_before)
			if board.leaders.size() == 1:
				if board.leaders[0] != last_leader and not board.match_over:
					var leader: String = String(Hearts.seat_key(board.leaders[0]))
					expected.append("%s/settle/lead_change/%s" % [hand_id, leader])
				last_leader = board.leaders[0]
			elif board.leaders != was_tied and not board.match_over:
				expected.append("%s/settle/tie" % hand_id)
		var found: Array[String] = []
		for id: StringName in result.cue_ids:
			found.append(String(id))
		assert_array(found).is_equal(expected)
	assert_int(standouts).is_equal(5)


func test_setup_refuses_a_negative_threshold() -> void:
	var setup: HandSetup = HandTestSupport.seeded(3)
	setup.cue_thresholds = CueThresholds.of(-1, 0)
	assert_array(setup.validate().errors).contains_exactly([Hearts.SetupError.INVALID_THRESHOLD])
	setup.cue_thresholds = null
	assert_array(setup.validate().errors).contains_exactly([Hearts.SetupError.INVALID_THRESHOLD])


func test_the_score_beat_follows_the_commentary_level() -> void:
	# Three hands of seed 6: a lead change is routine news.
	var counts: Array[int] = []
	var speakers: Array[Hearts.Speaker] = []
	for level: Commentary.Level in Commentary.levels():
		var setup: HandSetup = HandTestSupport.seeded(6, MatchLength.fixed_hands(3))
		setup.commentary = level
		setup.introduced_concepts = TeachingConcept.all()
		var harness: HandHarness = HandHarness.started(setup)
		var result: MatchResult = harness.play_out()
		assert_bool(result.has_cue(NarrativeCue.LEAD_CHANGE)).is_true()
		assert_bool(result.has_cue(NarrativeCue.MOON_SHOT)).is_false()
		var said: int = 0
		for line: LessonLine in harness.lines.lines:
			if String(line.key).begins_with("cue_"):
				said += 1
				speakers.append(line.speaker)
				assert_array(line.cues).is_not_empty()
				if line.cues[0].has_subject and line.cues[0].subject != LEARNER:
					assert_int(line.speaker).is_equal(Hearts.speaker_for(line.cues[0].subject))
		counts.append(said)
	assert_int(counts[0]).is_equal(0)
	assert_int(counts[1]).is_equal(0)
	assert_int(counts[2]).is_between(1, 2)
