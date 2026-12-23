# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The commentary of v0.3 on the rendered table: who says a line and where
## it stands, the cards it raises, the level changed during play, skip,
## the last trick, the rules page, and that none of it moves a card.

const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const CONCEALED: Hearts.Visibility = Hearts.Visibility.CONCEALED
const TEACHING_LINE: HandObservation.Phase = HandObservation.Phase.TEACHING_LINE
const LEARNER_INPUT: HandObservation.Phase = HandObservation.Phase.LEARNER_INPUT
const NAMES: Array[String] = ["Table", "William", "Emily", "James"]
## The lowest edge a balloon may reach: above the learner's raised cards.
const HAND_TOP: float = 556.0

var _driver: HandSceneDriver
var _stage: HandStage


func before_test() -> void:
	_driver = HandSceneDriver.new(get_tree())


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await _driver.frames()


func test_a_full_open_hand_names_each_speaker_and_plays_as_the_runner_does() -> void:
	var seed_value: int = StandoutScript.QUEEN_DISCARD
	var expected: MatchResult = _begin(seed_value, OPEN)
	var speakers: Dictionary[String, int] = {}
	var praised: bool = false
	var guard: int = 0
	while guard < 400 and _driver.results.is_empty() and await _driver.to_input():
		guard += 1
		if _driver.phase() == TEACHING_LINE:
			assert_bool(await _driver.until(_stage.talk.is_waiting)).is_true()
			await _driver.frames()
			var line: LessonLine = _driver.lines.back()
			var speaker: String = _stage.lines.speaker_shown
			var words: String = _stage.lines.text_shown
			speakers[speaker] = speakers.get(speaker, 0) + 1
			assert_array(NAMES).contains([speaker])
			assert_str(words).is_not_empty()
			assert_str(words).not_contains("{")
			assert_str(_stage.talk.badge_text()).is_equal(
				SpeakerStyle.SHAPE_NAMES[SpeakerStyle.shape(speaker)]
			)
			# A line no character has is the table's, in the rule's words.
			if _stage.lines.characters.cue_for(line).is_empty():
				assert_str(speaker).is_equal("Table")
				if line.speaker != Hearts.Speaker.TABLE:
					assert_str(words).is_equal(line.rule_text)
			else:
				assert_str(speaker).is_equal(BalloonLinePresenter.SPEAKER_NAMES[line.speaker])
			if line.is_praise():
				praised = true
				assert_int(_stage.board.trick_card_ids().size()).is_equal(4)
				assert_str(_stage.talk.footer_text()).is_equal(line.rule_text)
				assert_str(speaker).is_not_equal("Table")
			_check_room()
			for card: PlayingCard in line.cards:
				assert_array(_stage.board.highlighted_ids()).contains([card.id])
			# The strip is empty while the balloon talks.
			assert_str(_stage.hud.line_text()).is_empty()
		await _driver.act()
	assert_int(_driver.results.size()).is_equal(1)
	assert_str(_driver.results[0].fingerprint()).is_equal(expected.fingerprint())
	assert_bool(praised).is_true()
	for speaker: String in NAMES:
		(
			assert_bool(speakers.has(speaker))
			. override_failure_message(
				"%s never spoke in the hand of seed %d" % [speaker, seed_value]
			)
			. is_true()
		)


func test_a_reason_no_character_has_is_said_by_the_table() -> void:
	_begin(11, OPEN, Commentary.Level.OFF)
	assert_bool(await _to(HandObservation.Phase.PASS_INPUT)).is_true()
	# William has no line of his own for ducking under a card.
	var none: Array[PlayingCard] = []
	var line: LessonLine = LessonLine.new(&"reason_duck_under", Hearts.Speaker.WILLIAM, true, none)
	line.rule_text = "William plays under the card that is winning."
	_stage.lines.present_line(900, line)
	assert_bool(await _driver.until(_stage.talk.is_waiting)).is_true()
	assert_str(_stage.lines.speaker_shown).is_equal("Table")
	assert_str(_stage.lines.text_shown).is_equal(line.rule_text)
	assert_str(_stage.talk.badge_text()).is_equal("square")
	# James has one, and says it himself.
	var jack: PlayingCard = PlayingCard.from_id(&"JC")
	var own: LessonLine = LessonLine.new(
		&"reason_take_safe_trick", Hearts.Speaker.JAMES, true, [jack]
	)
	own.rule_text = "James takes a trick that costs nothing."
	_stage.lines.present_line(901, own)
	(
		assert_bool(
			await _driver.until(func() -> bool: return _stage.lines.speaker_shown == "James")
		)
		. is_true()
	)
	assert_str(_stage.lines.text_shown).contains("Even I can count that high")
	assert_str(_stage.talk.badge_text()).is_equal("triangle")
	_stage.lines.dismiss()


func test_a_full_concealed_hand_gives_no_hidden_card_away_on_any_surface() -> void:
	var seed_value: int = StandoutScript.QUEEN_DISCARD
	var expected: MatchResult = _begin(seed_value, CONCEALED)
	var guard: int = 0
	var panels: int = 0
	var pages: int = 0
	while guard < 400 and _driver.results.is_empty() and await _driver.to_input():
		guard += 1
		if _driver.phase() == TEACHING_LINE:
			assert_bool(await _driver.until(_stage.talk.is_waiting)).is_true()
			await _driver.frames()
			var line: LessonLine = _driver.lines.back()
			# No bot gives a reason for a play from a hand nobody sees.
			assert_bool(String(line.key).begins_with("reason_")).is_false()
			_check_room()
		assert_array(_driver.leaks()).is_empty()
		if _stage.session.previous_trick() != null:
			await _driver.press(KEY_T)
			assert_bool(_stage.trick_panel.is_open()).is_true()
			assert_array(_driver.leaks()).is_empty()
			assert_array(_stage.session.previous_trick().decisions).is_empty()
			await _driver.press(KEY_T)
			assert_bool(_stage.trick_panel.is_open()).is_false()
			panels += 1
		if _driver.phase() == LEARNER_INPUT:
			await _driver.press(KEY_H)
			assert_object(_stage.rules_screen).is_not_null()
			for index: int in range(_stage.rules_screen.entries.size()):
				_stage.rules_screen.select(index)
				await _driver.frames()
				assert_array(_driver.leaks()).is_empty()
			await _driver.press(KEY_ESCAPE)
			assert_object(_stage.rules_screen).is_null()
			pages += 1
		await _driver.act()
	assert_int(_driver.results.size()).is_equal(1)
	assert_str(_driver.results[0].fingerprint()).is_equal(expected.fingerprint())
	assert_bool(panels >= 12).is_true()
	assert_int(pages).is_equal(13)


func test_the_scan_of_the_rules_page_can_fail() -> void:
	_begin(11, CONCEALED)
	assert_bool(await _to(HandObservation.Phase.PASS_INPUT)).is_true()
	_stage.open_rules()
	await _driver.frames()
	assert_array(_driver.leaks()).is_empty()
	# A page that says something the rules alone do not is found out.
	var page: RulesScreen = _stage.rules_screen
	page.entries[0].text = "Emily holds the seven of diamonds."
	page.select(1)
	page.select(0)
	var found: String = "\n".join(_driver.leaks())
	assert_str(found).contains("the rules page lacks")
	assert_str(found).contains("the rules page says more than the rules")
	# And so is a face the rule's example does not hold.
	page.select(2)
	assert_array(_driver.leaks()).is_empty()
	page.page_faces()[0].tag = "NEW"
	assert_str("\n".join(_driver.leaks())).contains("the rules page draws")
	page.page_faces()[0].tag = ""
	assert_array(_driver.leaks()).is_empty()
	# V8 of the v0.3 review: the whole page is searched, not the labels and
	# faces it reports itself. A face it does not count is found,
	var held: PlayingCard = page.entries[2].example.hand[0]
	var extra: LessonCardFace = CardPicture.make(PlayingCard.from_id(&"7D"))
	page.add_child(extra)
	assert_str("\n".join(_driver.leaks())).contains("the rules page draws 7D")
	extra.free()
	# a second copy of a card the example holds once,
	var twice: LessonCardFace = CardPicture.make(held)
	page.add_child(twice)
	assert_str("\n".join(_driver.leaks())).contains("the rules page draws %s" % held.id)
	twice.free()
	assert_array(_driver.leaks()).is_empty()
	# a label it does not read,
	var note: Label = Label.new()
	note.text = "Emily holds the seven of diamonds."
	page.add_child(note)
	assert_str("\n".join(_driver.leaks())).contains("the rules page says more than the rules")
	note.free()
	# a tooltip and what an assistive tool is told.
	page.back_button().tooltip_text = "James was dealt the queen of spades"
	assert_str("\n".join(_driver.leaks())).contains("the rules page says more than the rules")
	page.back_button().tooltip_text = ""
	page.entry_button(0).accessibility_description = "William holds the 2♣"
	assert_str("\n".join(_driver.leaks())).contains("the rules page says more than the rules")
	page.entry_button(0).accessibility_description = ""
	assert_array(_driver.leaks()).is_empty()


func test_h02_the_level_changes_during_play_from_the_next_line() -> void:
	var expected: MatchResult = _begin(StandoutScript.QUEEN_DISCARD, OPEN)
	assert_str(_stage.hud.tools.text()).contains("Commentary: full")
	assert_bool(await _driver.to_phase(TEACHING_LINE)).is_true()
	assert_bool(await _driver.until(_stage.talk.is_waiting)).is_true()
	var words: String = _stage.lines.text_shown
	# C steps full to off. The line on screen stays and still waits.
	await _driver.press(KEY_C)
	assert_int(_stage.commentary()).is_equal(Commentary.Level.OFF)
	assert_str(_stage.hud.tools.text()).contains("Commentary: off")
	assert_str(_stage.lines.text_shown).is_equal(words)
	assert_bool(_stage.talk.is_waiting()).is_true()
	await _driver.advance_talk()
	var guard: int = 0
	while guard < 400 and _driver.results.is_empty() and await _driver.to_input():
		guard += 1
		assert_int(_driver.phase()).is_not_equal(TEACHING_LINE)
		if guard == 2:
			# H02: a silent table still shows its rules.
			await _driver.press(KEY_H)
			assert_object(_stage.rules_screen).is_not_null()
			assert_int(_stage.rules_screen.entries.size()).is_greater(5)
			await _driver.press(KEY_ESCAPE)
			assert_object(_stage.rules_screen).is_null()
		await _driver.act()
	assert_int(_driver.results.size()).is_equal(1)
	# How much is said moves no card.
	assert_str(_driver.results[0].fingerprint()).is_equal(expected.fingerprint())
	# Off, then rules only, then full again.
	await _driver.press(KEY_C)
	assert_int(_stage.commentary()).is_equal(Commentary.Level.RULES)
	assert_str(_stage.hud.tools.text()).contains("Commentary: rules only")
	_stage.hud.tools.button(&"talk").pressed.emit()
	assert_int(_stage.commentary()).is_equal(Commentary.Level.FULL)


func test_skip_goes_to_the_learners_turn_past_the_talk() -> void:
	_begin(StandoutScript.QUEEN_DISCARD, OPEN)
	assert_bool(await _to(HandObservation.Phase.PASS_INPUT)).is_true()
	await _driver.act()
	# The first line after the pass waits. Skip leaves it up, and once it
	# is answered nothing more is said before the learner's turn.
	assert_bool(await _driver.to_phase(TEACHING_LINE)).is_true()
	assert_bool(await _driver.until(_stage.talk.is_waiting)).is_true()
	var shown: int = _driver.lines.size()
	await _driver.press(KEY_S)
	assert_int(_driver.phase()).is_equal(TEACHING_LINE)
	assert_bool(_stage.talk.is_waiting()).is_true()
	await _driver.press(KEY_ENTER)
	assert_bool(await _driver.to_input()).is_true()
	assert_int(_driver.phase()).is_equal(LEARNER_INPUT)
	for line: LessonLine in _driver.lines.slice(shown):
		assert_bool(line.awaits_advance).is_false()
	assert_bool(_stage.talk.is_waiting()).is_false()
	# After the learner's card the table talks again.
	var said: int = _driver.talk.size()
	var guard: int = 0
	while guard < 60 and _driver.talk.size() == said and await _driver.to_input():
		guard += 1
		await _driver.act()
	assert_bool(_driver.talk.size() > said).is_true()


## The press that answers the last line before a turn may open the hand at
## once. The second half of a double press must not play the focused card.
func test_a_double_press_on_the_last_line_does_not_play_a_card() -> void:
	_begin(11, OPEN, Commentary.Level.FULL)
	assert_bool(await _to(HandObservation.Phase.PASS_INPUT)).is_true()
	await _driver.act()
	_stage.board.min_read_seconds = ExampleDriver.LONG_FLIGHT
	var said: int = _driver.talk.size()
	assert_bool(await _to(LEARNER_INPUT)).is_true()
	assert_int(_driver.talk.size()).is_greater(said)
	assert_str(String(_stage.board.focused_card_id())).is_not_empty()
	var held: int = _driver.learner_cards().size()
	await _driver.press(KEY_ENTER)
	assert_int(_driver.learner_cards().size()).is_equal(held)
	assert_int(_driver.phase()).is_equal(LEARNER_INPUT)
	_stage.board.min_read_seconds = 0.0
	await _driver.press(KEY_ENTER)
	assert_int(_driver.learner_cards().size()).is_equal(held - 1)


## U4 of the v0.3 review: the session keeps a skip asked for on the
## learner's turn until their next one, and the table must hurry for just
## as long.
func test_skip_asked_on_the_learners_turn_hurries_the_table_until_the_next() -> void:
	_begin(11, OPEN, Commentary.Level.FULL)
	assert_bool(await _to(HandObservation.Phase.PASS_INPUT)).is_true()
	# While choosing the pass: the exchange and the bots' cards do not wait.
	await _driver.press(KEY_S)
	assert_bool(_stage.board.skipping).is_true()
	_slow()
	var started: int = Time.get_ticks_msec()
	var shown: int = _driver.lines.size()
	await _driver.act()
	assert_bool(await _driver.to_phase(LEARNER_INPUT)).is_true()
	assert_bool(_stage.board.skipping).is_false()
	for line: LessonLine in _driver.lines.slice(shown):
		assert_bool(line.awaits_advance).is_false()
	# On the learner's turn: the same until the next turn.
	await _driver.press(KEY_S)
	assert_bool(_stage.board.skipping).is_true()
	shown = _driver.lines.size()
	var held: int = _driver.learner_cards().size()
	await _driver.act()
	(
		assert_bool(
			await _driver.until(
				func() -> bool:
					return (
						_driver.phase() == LEARNER_INPUT and _driver.learner_cards().size() < held
					),
				30.0
			)
		)
		. is_true()
	)
	assert_bool(_stage.board.skipping).is_false()
	for line: LessonLine in _driver.lines.slice(shown):
		assert_bool(line.awaits_advance).is_false()
	# Every wait of the table was set to five seconds.
	assert_int(Time.get_ticks_msec() - started).is_less(4500)
	# The score is never skipped, so the table does not hurry for it.
	HandSceneDriver.still(_stage)
	assert_bool(await _driver.play_to_score()).is_true()
	await _driver.press(KEY_S)
	assert_bool(_stage.board.skipping).is_false()


func _slow() -> void:
	_stage.board.move_seconds = 5.0
	_stage.board.beat_seconds = 5.0
	_stage.board.hold_seconds = 5.0
	_stage.board.sweep_seconds = 5.0
	_stage.board.received_seconds = 5.0


func test_the_last_trick_is_shown_as_played_and_gives_the_keyboard_back() -> void:
	_begin(11, OPEN, Commentary.Level.OFF)
	assert_bool(await _to(HandObservation.Phase.PASS_INPUT)).is_true()
	assert_bool(_stage.hud.tools.button(&"trick").disabled).is_true()
	await _driver.press(KEY_T)
	assert_bool(_stage.trick_panel.is_open()).is_false()
	await _driver.act()
	assert_bool(await _driver.to_phase(LEARNER_INPUT)).is_true()
	await _driver.act()
	assert_bool(await _driver.to_phase(LEARNER_INPUT)).is_true()
	var view: TrickView = _stage.session.previous_trick()
	assert_object(view).is_not_null()
	assert_bool(_stage.hud.tools.button(&"trick").disabled).is_false()
	var focused: StringName = _stage.board.focused_card_id()
	var step: int = _stage.session.observe().step_id
	_stage.hud.tools.button(&"trick").pressed.emit()
	await _driver.frames()
	var panel: TrickPanel = _stage.trick_panel
	assert_bool(panel.is_open()).is_true()
	var played: Array[StringName] = []
	for play: TrickPlay in view.plays:
		played.append(play.card.id)
	assert_array(panel.card_ids()).is_equal(played)
	assert_str(panel.title_text()).contains("Trick 1")
	assert_str(panel.title_text()).contains(HeartsRuleText.points_text(view.points))
	assert_str(panel.summary_text()).is_equal(view.summary)
	assert_str(panel.tag_texts()[0]).contains("led")
	var winner_tags: int = 0
	for tag: String in panel.tag_texts():
		winner_tags += 1 if tag.contains("took it") else 0
	assert_int(winner_tags).is_equal(1)
	assert_bool(Rect2(0.0, 0.0, 1280.0, 720.0).encloses(panel.box())).is_true()
	# No key reaches the table under the panel: R deals nothing again.
	var hand: Array[StringName] = _stage.board.hand_card_ids(Hearts.Seat.LEARNER)
	await _driver.press(KEY_R)
	await _driver.press(KEY_LEFT)
	assert_bool(panel.is_open()).is_true()
	assert_array(_stage.board.hand_card_ids(Hearts.Seat.LEARNER)).is_equal(hand)
	assert_int(_stage.session.observe().step_id).is_equal(step)
	await _driver.press(KEY_ESCAPE)
	assert_bool(panel.is_open()).is_false()
	assert_array(panel.card_ids()).is_empty()
	assert_str(String(_stage.board.focused_card_id())).is_equal(String(focused))
	assert_int(_stage.session.observe().step_id).is_equal(step)
	# The hand goes on.
	await _driver.act()
	assert_bool(await _driver.to_phase(LEARNER_INPUT)).is_true()


func test_the_rules_page_over_the_table_is_the_sessions_reference() -> void:
	var settings: PlaySettings = PlaySettings.plain()
	settings.seed_text = "11"
	settings.values[HeartsSettings.QUEEN_POINTS] = 7
	_stage = _driver.make(settings)
	add_child(_stage)
	_stage.begin()
	assert_bool(await _to(HandObservation.Phase.PASS_INPUT)).is_true()
	var focused: StringName = _stage.board.focused_card_id()
	var step: int = _stage.session.observe().step_id
	await _driver.press(KEY_H)
	var page: RulesScreen = _stage.rules_screen
	assert_object(page).is_not_null()
	var reference: Array[RuleReferenceEntry] = _stage.session.rules_reference()
	assert_int(page.entries.size()).is_equal(reference.size())
	assert_bool(reference.size() >= 8).is_true()
	for index: int in range(reference.size()):
		await _driver.frames()
		assert_str(String(page.selected_key())).is_equal(String(reference[index].key))
		assert_bool(page.entry_button(index).has_focus()).is_true()
		assert_str(page.page_text()).contains(reference[index].text)
		assert_array(page.page_cards()).is_equal(RulesScreen.cards_of(reference[index].example))
		for face: LessonCardFace in page.page_faces():
			assert_bool(Rect2(0.0, 0.0, 1280.0, 720.0).encloses(face.get_global_rect())).is_true()
		await _driver.press(KEY_DOWN)
	# The chosen value is on the page, not the default.
	var all_words: String = ""
	for entry: RuleReferenceEntry in page.entries:
		all_words += entry.text
	assert_str(all_words).contains("7 points")
	# Keys stay with the page.
	await _driver.press(KEY_R)
	assert_int(_stage.session.observe().step_id).is_equal(step)
	await _driver.press(KEY_ESCAPE)
	assert_object(_stage.rules_screen).is_null()
	assert_str(String(_stage.board.focused_card_id())).is_equal(String(focused))
	assert_int(_stage.session.observe().step_id).is_equal(step)
	await _driver.act()
	assert_bool(await _driver.to_input()).is_true()


func test_a_tool_clicked_while_a_line_waits_does_not_answer_the_line() -> void:
	_begin(StandoutScript.QUEEN_DISCARD, OPEN)
	assert_bool(await _driver.to_phase(TEACHING_LINE)).is_true()
	assert_bool(await _driver.until(_stage.talk.is_waiting)).is_true()
	# The row of tools is laid out a frame after its words are set.
	await _driver.frames(4)
	var step: int = _stage.session.observe().step_id
	var words: String = _stage.lines.text_shown
	await _click(_stage.hud.tools.button(&"rules").get_global_rect().get_center())
	assert_object(_stage.rules_screen).is_not_null()
	assert_int(_stage.session.observe().step_id).is_equal(step)
	# Enter on the page chooses a rule. It does not answer the line under it.
	await _driver.press(KEY_ENTER)
	assert_int(_stage.session.observe().step_id).is_equal(step)
	await _click(_stage.rules_screen.back_button().get_global_rect().get_center())
	assert_object(_stage.rules_screen).is_null()
	assert_str(_stage.lines.text_shown).is_equal(words)
	assert_bool(_stage.talk.is_waiting()).is_true()
	await _click(_stage.hud.tools.button(&"talk").get_global_rect().get_center())
	assert_int(_stage.commentary()).is_equal(Commentary.Level.OFF)
	assert_int(_stage.session.observe().step_id).is_equal(step)
	# A click anywhere else goes on.
	await _click(Vector2(640.0, 300.0))
	(
		assert_bool(await _driver.until(func() -> bool: return _driver.phase() != TEACHING_LINE))
		. is_true()
	)


func test_restart_and_close_are_clean_while_a_line_or_a_panel_is_up() -> void:
	_begin(StandoutScript.QUEEN_DISCARD, OPEN)
	assert_bool(await _to(HandObservation.Phase.PASS_INPUT)).is_true()
	await _driver.act()
	assert_bool(await _driver.to_phase(TEACHING_LINE)).is_true()
	assert_bool(await _driver.until(_stage.talk.is_waiting)).is_true()
	await _driver.press(KEY_R)
	assert_bool(await _to(HandObservation.Phase.PASS_INPUT)).is_true()
	assert_bool(_stage.talk.is_waiting()).is_false()
	assert_str(_stage.lines.text_shown).is_empty()
	assert_array(_stage.board.highlighted_ids()).is_empty()
	# Closed with the rules page and a line up: nothing is left behind.
	_driver.todo = StandoutScript.learner_actions(
		StandoutScript.headless(StandoutScript.setup(StandoutScript.QUEEN_DISCARD, OPEN))
	)
	await _driver.act()
	assert_bool(await _driver.to_phase(TEACHING_LINE)).is_true()
	assert_bool(await _driver.until(_stage.talk.is_waiting)).is_true()
	_stage.open_rules()
	await _driver.frames()
	_stage.session.close()
	await _driver.frames()
	assert_bool(_stage.is_closed()).is_true()
	assert_object(_stage.rules_screen).is_null()
	assert_bool(_stage.trick_panel.is_open()).is_false()
	assert_bool(_stage.talk.is_waiting()).is_false()
	await _driver.press(KEY_ENTER)
	await _driver.press(KEY_T)
	await _driver.press(KEY_H)
	assert_object(_stage.rules_screen).is_null()
	assert_bool(_stage.is_closed()).is_true()


func test_a_hosted_table_starts_no_match_of_its_own() -> void:
	_stage = _driver.make()
	_stage.hosted = true
	add_child(_stage)
	var asked: Array[bool] = []
	_stage.continue_requested.connect(func() -> void: asked.append(true))
	_stage.begin(TeachingTestSupport.setup(11, OPEN, Commentary.Level.OFF))
	assert_bool(await _driver.play_to_score()).is_true()
	assert_str(_stage.hud.advance_text).contains("Continue")
	var dealt: int = _driver.lines_before_deal
	_stage.hud.press_advance()
	await _driver.frames()
	# The result and the request arrive together, and nothing is dealt.
	assert_int(_driver.results.size()).is_equal(1)
	assert_array(asked).is_equal([true])
	assert_int(_driver.lines_before_deal).is_equal(dealt)
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.FINISHED)
	_stage.hud.press_advance()
	await _driver.frames()
	assert_int(_driver.results.size()).is_equal(1)


## Starts a match with the teaching bots and returns what a headless run
## of the same setup ends with. The learner follows that run's cards.
func _begin(
	seed_value: int, visibility: Hearts.Visibility, level: Commentary.Level = Commentary.Level.FULL
) -> MatchResult:
	var expected: MatchResult = StandoutScript.headless(
		StandoutScript.setup(seed_value, visibility, level)
	)
	_driver.todo = StandoutScript.learner_actions(expected)
	_stage = _driver.make()
	add_child(_stage)
	_stage.begin(StandoutScript.setup(seed_value, visibility, level))
	return expected


## Plays on, answering the talk, until the session is in the phase asked
## for. False when the learner is asked for something else first.
func _to(wanted: HandObservation.Phase) -> bool:
	var guard: int = 0
	while guard < 60 and await _driver.to_input():
		guard += 1
		if _driver.phase() == wanted:
			return true
		if _driver.phase() != TEACHING_LINE:
			return false
		await _driver.advance_talk()
	return false


## The balloon stands between the trick and the learner's cards and covers
## neither: no card on the table, no card in the learner's hand.
func _check_room() -> void:
	var box: Rect2 = _stage.talk.get_global_rect()
	assert_bool(Rect2(0.0, 0.0, 1280.0, 720.0).encloses(box)).is_true()
	(
		assert_bool(box.end.y <= HAND_TOP)
		. override_failure_message("the balloon reaches %s, into the learner's cards" % box.end.y)
		. is_true()
	)
	for card_id: StringName in _stage.board.trick_card_ids():
		var card: Rect2 = _stage.board.card_node(card_id).get_global_rect()
		(
			assert_bool(box.intersects(card))
			. override_failure_message(
				"the balloon %s covers %s at %s: %s" % [box, card_id, card, _stage.lines.text_shown]
			)
			. is_false()
		)
	for card_id: StringName in _stage.board.hand_card_ids(Hearts.Seat.LEARNER):
		var card: Rect2 = _stage.board.card_node(card_id).get_global_rect()
		(
			assert_bool(box.intersects(card))
			. override_failure_message(
				"the balloon %s covers the learner's %s at %s" % [box, card_id, card]
			)
			. is_false()
		)


func _click(at: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	get_viewport().push_input(motion, true)
	await _driver.frames()
	for pressed: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		get_viewport().push_input(click, true)
		await _driver.frames()
