# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Commentary delivered by a [HandSession]: the step discipline of a
## teaching line, each concept once per session, the three levels, skip,
## restart and close. H02, N02, T03, P04 for a full hand.

const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const CONCEALED: Hearts.Visibility = Hearts.Visibility.CONCEALED
const OFF: Commentary.Level = Commentary.Level.OFF
const RULES: Commentary.Level = Commentary.Level.RULES
const FULL: Commentary.Level = Commentary.Level.FULL
const TEACHING: HandObservation.Phase = HandObservation.Phase.TEACHING_LINE
const TAUGHT: Array[String] = ["intro_", "explain_", "reason_", "cue_"]


func _is_teaching_key(key: String) -> bool:
	for prefix: String in TAUGHT:
		if key.begins_with(prefix):
			return true
	return false


## Steps until a line whose key starts with [param prefix] waits.
func _to_line(harness: HandHarness, prefix: String) -> LessonLine:
	var guard: int = 0
	while guard < 3000:
		guard += 1
		var line: LessonLine = harness.lines.current
		if harness.phase() == TEACHING and String(line.key).begins_with(prefix):
			return line
		if not harness.step() and not harness.act():
			return null
	return null


## Plays a match to its end and writes down what the learner was offered
## at every turn.
func _legal_sets(harness: HandHarness) -> Array[String]:
	var offered: Array[String] = []
	var guard: int = 0
	while harness.phase() != HandObservation.Phase.FINISHED and guard < 3000:
		guard += 1
		harness.run()
		if harness.phase() == HandObservation.Phase.LEARNER_INPUT:
			offered.append(",".join(harness.table.legal_ids()))
		if harness.phase() == HandObservation.Phase.FINISHED or not harness.act():
			break
	return offered


func _count_teaching(harness: HandHarness) -> int:
	var total: int = 0
	for line: LessonLine in harness.lines.lines:
		if line.awaits_advance and _is_teaching_key(String(line.key)):
			total += 1
	return total


func test_p04_a_bots_reason_is_raised_presented_awaited_then_played_once() -> void:
	var harness: HandHarness = HandHarness.started(TeachingTestSupport.setup(5, OPEN))
	var line: LessonLine = _to_line(harness, "reason_")
	assert_object(line).is_not_null()
	if line.pass_decision != null:
		harness.lines.advance()
		line = _to_line(harness, "reason_")
	var seen: HandObservation = harness.session.observe()
	assert_int(seen.phase).is_equal(TEACHING)
	assert_bool(line.awaits_advance).is_true()
	assert_bool(line.speaker != Hearts.Speaker.TABLE).is_true()
	assert_bool(seen.has_active_seat).is_true()
	assert_int(seen.active_seat).is_equal(line.seat)
	assert_str(String(seen.line_key)).is_equal(String(line.key))
	# The evidence is raised and the card has not moved.
	assert_array(harness.table.highlights).is_equal(line.cards)
	assert_array(seen.highlights).is_equal(line.cards)
	assert_bool(harness.table.input_enabled).is_false()
	var plays_before: int = harness.table.animations.size()
	var digest: String = harness.digest()
	# A stale advance, a card and an animation report change nothing.
	harness.lines.report_advanced(harness.lines.current_step_id - 1)
	harness.table.report_card_chosen(harness.lines.current_step_id, &"2C")
	harness.table.report_play_animated(harness.lines.current_step_id)
	assert_str(harness.digest()).is_equal(digest)
	assert_int(harness.session.observe().phase).is_equal(TEACHING)
	assert_int(harness.table.animations.size()).is_equal(plays_before)
	var step_id: int = harness.lines.current_step_id
	harness.lines.advance()
	# One advance: the line and its highlights go, then the card moves once.
	assert_int(harness.table.animations.size()).is_equal(plays_before + 1)
	assert_object(harness.table.animations[plays_before].card).is_same(line.card)
	assert_int(harness.table.animations[plays_before].seat).is_equal(line.seat)
	assert_array(harness.table.highlights).is_empty()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.ANIMATING)
	# The same advance again is stale.
	harness.lines.report_advanced(step_id)
	assert_int(harness.table.animations.size()).is_equal(plays_before + 1)


func test_a_reason_never_changes_the_card_that_is_played() -> void:
	for seed_value: int in [5, 6, 7]:
		var talking: HandHarness = HandHarness.started(TeachingTestSupport.setup(seed_value, OPEN))
		var silent: HandHarness = HandHarness.started(
			TeachingTestSupport.setup(seed_value, OPEN, OFF)
		)
		talking.play_out()
		silent.play_out()
		assert_str(talking.played_ids()).is_equal(silent.played_ids())
		for line: LessonLine in talking.lines.lines:
			if line.decision != null:
				# Every voiced decision was then played, by that seat.
				assert_str(talking.played_ids()).contains(
					"%s:%s" % [Hearts.seat_key(line.seat), line.card.id]
				)


func test_h02_every_level_plays_the_same_game_with_the_same_legal_cards() -> void:
	for seed_value: int in [2, 9, 31]:
		for visibility: Hearts.Visibility in [OPEN, CONCEALED]:
			var games: Array[String] = []
			var offers: Array[String] = []
			var cues: Array[String] = []
			var teaching_lines: Array[int] = []
			for level: Commentary.Level in Commentary.levels():
				var harness: HandHarness = HandHarness.started(
					TeachingTestSupport.setup(
						seed_value, visibility, level, MatchLength.fixed_hands(2)
					)
				)
				offers.append("|".join(_legal_sets(harness)))
				var result: MatchResult = harness.results[0]
				var hands: PackedStringArray = PackedStringArray()
				for record: HandRecord in result.hands:
					hands.append(record.fingerprint())
				games.append("%s %s %s" % ["\n".join(hands), result.totals, result.winners])
				cues.append(str(result.cue_ids))
				teaching_lines.append(_count_teaching(harness))
				assert_int(harness.session.commentary()).is_equal(level)
			assert_str(games[1]).is_equal(games[0])
			assert_str(games[2]).is_equal(games[0])
			assert_str(offers[1]).is_equal(offers[0])
			assert_str(offers[2]).is_equal(offers[0])
			assert_str(cues[1]).is_equal(cues[0])
			assert_str(cues[2]).is_equal(cues[0])
			# The levels do differ in what is said.
			assert_int(teaching_lines[0]).is_equal(0)
			assert_int(teaching_lines[1]).is_greater(3)
			if visibility == OPEN:
				assert_int(teaching_lines[2]).is_greater(teaching_lines[1])


func test_h02_the_learner_can_silence_commentary_in_the_middle_of_a_hand() -> void:
	var reference: HandHarness = HandHarness.started(TeachingTestSupport.setup(9, OPEN, OFF))
	reference.play_out()
	var harness: HandHarness = HandHarness.started(TeachingTestSupport.setup(9, OPEN, FULL))
	assert_object(_to_line(harness, "reason_")).is_not_null()
	var said: int = harness.lines.lines.size()
	harness.session.set_commentary(OFF)
	harness.play_out()
	for line: LessonLine in harness.lines.lines.slice(said):
		assert_bool(_is_teaching_key(String(line.key))).is_false()
	assert_str(harness.played_ids()).is_equal(reference.played_ids())
	assert_array(harness.results[0].totals).is_equal(reference.results[0].totals)
	assert_int(harness.session.observe().commentary).is_equal(OFF)
	# A value that is no level is ignored.
	harness.session.call(&"set_commentary", 7)
	assert_int(harness.session.commentary()).is_equal(OFF)


func test_with_nothing_to_say_a_hand_makes_the_port_calls_of_v0_2() -> void:
	for seed_value: int in [4, 12]:
		var plain: HandHarness = HandHarness.started(HandTestSupport.seeded(seed_value))
		plain.play_out()
		# Commentary on, but the learner already knows every concept.
		var setup: HandSetup = HandTestSupport.seeded(seed_value)
		setup.commentary = RULES
		setup.introduced_concepts = TeachingConcept.all()
		var knowing: HandHarness = HandHarness.started(setup)
		knowing.play_out()
		assert_array(knowing.table.calls).is_equal(plain.table.calls)
		assert_array(knowing.lines.calls).is_equal(plain.lines.calls)
		assert_array(knowing.lines.step_ids).is_equal(plain.lines.step_ids)
		for key: String in plain.lines.keys():
			assert_bool(_is_teaching_key(key)).is_false()


func test_each_concept_is_explained_once_in_a_session() -> void:
	var harness: HandHarness = HandHarness.started(
		TeachingTestSupport.setup(3, CONCEALED, RULES, MatchLength.fixed_hands(3))
	)
	harness.play_out()
	var keys: Array[String] = harness.lines.keys()
	assert_array(keys.slice(0, 3)).is_equal(["intro_objective", "explain_passing", "prompt_pass"])
	var waited_tricks: int = 0
	for line: LessonLine in harness.lines.lines:
		if line.key == LessonLine.RESULT_TRICK_TAKEN and line.awaits_advance:
			waited_tricks += 1
			assert_bool(line.concept != &"").is_true()
		if String(line.key).begins_with("explain_") or line.key == LessonLine.INTRO_OBJECTIVE:
			assert_int(harness.lines.count(line.key)).is_equal(1)
			assert_int(line.speaker).is_equal(Hearts.Speaker.TABLE)
			assert_bool(line.rule_text != "").is_true()
	assert_int(waited_tricks).is_between(1, 2)
	var known: Array[StringName] = harness.session.introduced_concepts()
	for concept: StringName in [
		TeachingConcept.OBJECTIVE,
		TeachingConcept.PASSING,
		TeachingConcept.TRICK_WINNER,
		TeachingConcept.PENALTIES,
		TeachingConcept.VOID_DISCARD,
		TeachingConcept.BREAKING_HEARTS,
	]:
		assert_array(known).contains([concept])
	assert_array(harness.session.observe().introduced_concepts).is_equal(known)


func test_n02_concealed_play_voices_no_bot_at_any_level() -> void:
	for seed_value: int in [3, 7, 19]:
		var harness: HandHarness = HandHarness.started(
			TeachingTestSupport.setup(seed_value, CONCEALED, FULL, MatchLength.fixed_hands(2))
		)
		harness.play_out()
		assert_int(_count_teaching(harness)).is_greater(3)
		for line: LessonLine in harness.lines.lines:
			assert_bool(String(line.key).begins_with("reason_")).is_false()
			assert_object(line.decision).is_null()
			assert_object(line.pass_decision).is_null()
			# A bot may speak of the score, which everyone sees, and of
			# nothing else.
			if String(line.key).begins_with("cue_"):
				assert_array(line.cards).is_empty()
			elif _is_teaching_key(String(line.key)):
				assert_int(line.speaker).is_equal(Hearts.Speaker.TABLE)


func test_an_explanation_counts_as_told_only_once_the_learner_advances() -> void:
	var harness: HandHarness = HandHarness.started(TeachingTestSupport.setup(3, CONCEALED, RULES))
	assert_str(String(harness.lines.current.key)).is_equal("intro_objective")
	assert_int(harness.phase()).is_equal(TEACHING)
	assert_array(harness.session.introduced_concepts()).is_empty()
	# Restart before advancing: it is said again.
	harness.session.restart()
	assert_int(harness.lines.count(LessonLine.INTRO_OBJECTIVE)).is_equal(2)
	harness.lines.advance()
	assert_array(harness.session.introduced_concepts()).is_equal([TeachingConcept.OBJECTIVE])
	# Restart after advancing: the hand begins with the pass.
	harness.session.restart()
	assert_int(harness.lines.count(LessonLine.INTRO_OBJECTIVE)).is_equal(2)
	assert_str(String(harness.lines.current.key)).is_equal("explain_passing")
	# A new session starts over.
	var again: HandHarness = HandHarness.started(TeachingTestSupport.setup(3, CONCEALED, RULES))
	assert_str(String(again.lines.current.key)).is_equal("intro_objective")
	# A host that knows better says so at setup.
	var setup: HandSetup = TeachingTestSupport.setup(3, CONCEALED, RULES)
	setup.introduced_concepts = [TeachingConcept.OBJECTIVE, TeachingConcept.PASSING]
	var told: HandHarness = HandHarness.started(setup)
	assert_str(String(told.lines.current.key)).is_equal("prompt_pass")


func test_restart_during_a_teaching_line_leaves_no_stale_advance() -> void:
	var harness: HandHarness = HandHarness.started(TeachingTestSupport.setup(5, OPEN))
	var line: LessonLine = _to_line(harness, "reason_")
	assert_object(line).is_not_null()
	var old_step: int = harness.lines.current_step_id
	var plays: int = harness.table.animations.size()
	harness.session.restart()
	assert_int(harness.table.shown.size()).is_equal(2)
	var digest: String = harness.digest()
	harness.lines.report_advanced(old_step)
	assert_str(harness.digest()).is_equal(digest)
	assert_int(harness.table.animations.size()).is_equal(plays)
	assert_array(harness.session.observe().cue_ids).is_empty()
	assert_object(harness.play_out()).is_not_null()


func test_close_during_a_teaching_line_ends_everything() -> void:
	var harness: HandHarness = HandHarness.started(TeachingTestSupport.setup(5, OPEN))
	assert_object(_to_line(harness, "reason_")).is_not_null()
	harness.session.close()
	var table_calls: int = harness.table.calls.size()
	var line_calls: int = harness.lines.calls.size()
	harness.lines.advance()
	harness.session.skip_to_learner()
	assert_int(harness.table.calls.size()).is_equal(table_calls)
	assert_int(harness.lines.calls.size()).is_equal(line_calls)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.CLOSED)
	assert_array(harness.results).is_empty()


func test_skip_drops_what_is_unsaid_and_counts_none_of_it_as_told() -> void:
	var harness: HandHarness = HandHarness.started(TeachingTestSupport.setup(3, OPEN))
	assert_str(String(harness.lines.current.key)).is_equal("intro_objective")
	harness.session.skip_to_learner()
	# The line on screen still waits. The queued one is dropped.
	assert_int(harness.phase()).is_equal(TEACHING)
	harness.lines.advance()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	assert_int(harness.lines.count(LessonLine.EXPLAIN_PASSING)).is_equal(0)
	assert_array(harness.session.introduced_concepts()).is_equal([TeachingConcept.OBJECTIVE])
	# Skipping ends when the learner must act.
	harness.act()
	harness.run()
	assert_int(_count_teaching(harness)).is_greater(1)
	# Skip again while bots play: nothing waits until the learner's turn.
	# The learner plays, so the bots are next, and hurries at once.
	assert_int(harness.phase()).is_equal(HandObservation.Phase.LEARNER_INPUT)
	harness.act()
	harness.session.skip_to_learner()
	var said: int = harness.lines.lines.size()
	var taught: int = _count_teaching(harness)
	var rounds: int = 0
	while harness.phase() != HandObservation.Phase.LEARNER_INPUT and rounds < 400:
		rounds += 1
		assert_int(harness.phase()).is_not_equal(TEACHING)
		if not harness.step():
			break
	# L3: the loop really ran, bots really played, and nothing was taught.
	assert_int(rounds).is_greater(2)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.LEARNER_INPUT)
	assert_int(_count_teaching(harness)).is_equal(taught)
	for line: LessonLine in harness.lines.lines.slice(said):
		assert_int(line.speaker).is_equal(Hearts.Speaker.TABLE)
	# Without the skip the same stretch has a bot's reason in it.
	var talking: HandHarness = HandHarness.started(TeachingTestSupport.setup(3, OPEN))
	talking.run()
	talking.act()
	talking.run()
	talking.act()
	var before_bots: int = _count_teaching(talking)
	talking.run()
	assert_int(_count_teaching(talking)).is_greater(before_bots)
	assert_object(harness.play_out()).is_not_null()


func test_a_presenter_that_answers_at_once_plays_a_whole_talking_match() -> void:
	var harness: HandHarness = HandHarness.new()
	harness.lines.answers_at_once = true
	harness.table.answers_at_once = true
	harness.setup = harness.session.start(
		TeachingTestSupport.setup(8, OPEN, FULL, MatchLength.fixed_hands(2))
	)
	var result: MatchResult = harness.play_out()
	assert_object(result).is_not_null()
	assert_int(result.hands_played).is_equal(2)
	var patient: HandHarness = HandHarness.started(
		TeachingTestSupport.setup(8, OPEN, FULL, MatchLength.fixed_hands(2))
	)
	assert_array(patient.play_out().totals).is_equal(result.totals)
	assert_array(harness.lines.keys()).is_equal(patient.lines.keys())


func test_commentary_stays_brisk_after_the_first_hand() -> void:
	var harness: HandHarness = HandHarness.started(
		TeachingTestSupport.setup(14, OPEN, FULL, MatchLength.fixed_hands(4))
	)
	harness.play_out()
	var per_hand: Array[int] = [0]
	for entry: String in harness.lines.calls:
		if entry.begins_with("line table result_hand_scored"):
			per_hand.append(0)
		elif entry.begins_with("line") and _is_teaching_key(entry.get_slice(" ", 2)):
			per_hand[per_hand.size() - 1] += 1
	# Thirty-nine bot plays a hand. After the first hand most are silent.
	assert_int(per_hand[0]).is_greater(per_hand[1])
	for hand_index: int in range(1, 4):
		assert_int(per_hand[hand_index]).is_less(13)


func test_setup_refuses_a_commentary_level_that_does_not_exist() -> void:
	var setup: HandSetup = HandTestSupport.seeded(3)
	setup.set("commentary", 0)
	assert_array(setup.validate().errors).contains_exactly([Hearts.SetupError.INVALID_COMMENTARY])
	var harness: HandHarness = HandHarness.started(setup)
	assert_array(harness.table.calls).is_empty()


## H4 of the v0.3 review. Turning commentary off also silences the lines
## already planned and waiting behind the one on screen.
func test_h4_silencing_commentary_drops_the_lines_still_queued() -> void:
	for visibility: Hearts.Visibility in [OPEN, CONCEALED]:
		var harness: HandHarness = HandHarness.started(
			TeachingTestSupport.setup(3, visibility, RULES)
		)
		assert_str(String(harness.lines.current.key)).is_equal("intro_objective")
		harness.session.set_commentary(OFF)
		# The line on screen still waits for its advance.
		assert_int(harness.phase()).is_equal(TEACHING)
		var said: int = harness.lines.lines.size()
		harness.lines.advance()
		assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
		assert_int(harness.lines.count(LessonLine.EXPLAIN_PASSING)).is_equal(0)
		harness.play_out()
		for line: LessonLine in harness.lines.lines.slice(said):
			assert_bool(_is_teaching_key(String(line.key))).is_false()
			assert_bool(String(line.key).begins_with("praise_")).is_false()
		# What was never said does not count as told.
		assert_array(harness.session.introduced_concepts()).not_contains([TeachingConcept.PASSING])


## Lowering the level to RULES keeps the table's queued explanation.
func test_h4_lowering_to_rules_keeps_a_queued_explanation() -> void:
	var harness: HandHarness = HandHarness.started(TeachingTestSupport.setup(3, OPEN, FULL))
	assert_str(String(harness.lines.current.key)).is_equal("intro_objective")
	harness.session.set_commentary(RULES)
	harness.lines.advance()
	assert_int(harness.phase()).is_equal(TEACHING)
	assert_str(String(harness.lines.current.key)).is_equal("explain_passing")
