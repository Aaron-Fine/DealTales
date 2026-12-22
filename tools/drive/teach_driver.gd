# SPDX-License-Identifier: MPL-2.0
extends "hand_driver.gd"
## Scripted rendered run of the talking table of v0.3 and of the host
## story around a whole hand. Started by tools/drive/driver.gd for
## `--scene=teach` and `--scene=story`.
##
## Routes of `--scene=teach`, both on the seed whose learner earns praise:
##   open, concealed  one hand with the teaching bots at full commentary.
##                    Every line is checked where it stands and for what
##                    it raises, then the last trick is looked back at,
##                    the rules page is read rule by rule, the talk is
##                    skipped once and at last switched off.
## Route of `--scene=story`:
##   resume           the host story: a hand, the snapshot stored as plain
##                    data, the table freed, and the match resumed from the
##                    data on a second table.
## The learner plays the cards of the headless runner's own stand-in, so
## the bots answer as they do there. Every run ends by comparing its
## result with [HeartsRunner] and prints one outcome line, which
## tools/dev.py requires to say the two agree: plays, scores and cues, the
## standout cue included, with the commentary on. That is H01, and
## `just export-play` asks it of the exported build.

const HOST_PATH: String = "res://examples/host/host_hand.tscn"
## StandoutScript.QUEEN_DISCARD of the tests: the learner discards the
## queen of spades in trick 6 and is praised for it.
const TEACH_SEED: int = 19
const TEACH_CHECKS: Dictionary[String, int] = {"open": 400, "concealed": 400, "resume": 500}
## Hold the learner’s name plate glow at this age for captures.
const PRAISE_MOMENT: float = 0.3
## The moment of its fall the story's rain is held at for the captures.
const RAIN_MOMENT: float = 2.0
const SPEAKERS: Array[String] = ["Table", "William", "Emily", "James"]
## The learner's raised cards start here. The balloon ends above it.
const HAND_TOP: float = 556.0
const LOOK_BACK_TURN: int = 3
const RULES_TURN: int = 4
const SKIP_TURN: int = 5
const QUIET_TURN: int = 11

var _todo: Array[HandAction] = []
var _line: LessonLine
var _lines_shown: int = 0
## The key of every line any table of this run has shown, oldest first.
var _keys: Array[StringName] = []
var _heard: Dictionary[String, int] = {}
var _remark_seen: bool = false
var _praise_heard: int = 0
var _reasons_heard: int = 0
## Lines shown up to this count were on screen when skip was pressed.
var _skip_mark: int = -1
var _quiet: bool = false
var _story: HostHandStory
var _said: Array[String] = []
var _shots_wanted: bool = true
## What each table of the story showed of its hand, oldest first: every
## seat's pass and every play in order, as [method _canonical] writes them.
var _story_actions: Array[PackedStringArray] = []
## The cue IDs each table of the story released, in the order released.
var _story_cues: Array[PackedStringArray] = []
## Every seat's cards before the pass of the hand on the story's table.
var _dealt: Dictionary[Hearts.Seat, Array] = {}


func _run() -> void:
	var scene_name: String = _arguments.get("scene", "teach")
	var route: String = _arguments.get("route", "open")
	var method: String = _arguments.get("input", "pointer")
	_pointer = method == "pointer"
	_check(method in ["pointer", "keyboard"], "--input is pointer or keyboard, not %s" % method)
	_check(TEACH_CHECKS.has(route), "unknown route %s" % route)
	_announce(scene_name, route, method)
	if scene_name == "story":
		await _drive_story(route)
	else:
		await _drive_teach(route)
	var minimum: int = TEACH_CHECKS.get(route, 1000)
	await _finish(minimum)


#region The talking table


func _drive_teach(route: String) -> void:
	var settings: PlaySettings = PlaySettings.new()
	settings.seed_text = str(TEACH_SEED)
	if route == "concealed":
		settings.visibility = Hearts.Visibility.CONCEALED
	_check(settings.commentary == Commentary.Level.FULL, "a new table talks at the full level")
	_check(settings.bots == PlaySettings.Bots.TEACHING, "and seats the teaching bots")
	var runner: HeartsRunner = HeartsRunner.new()
	var expected: MatchResult = runner.run(settings.make_setup())
	_check(expected != null and runner.failure.is_empty(), "the runner plays the seed")
	if expected == null:
		return
	_check(
		not expected.cues_of(NarrativeCue.STANDOUT_PLAY).is_empty(),
		"the seed holds a play the judge finds outstanding"
	)
	_todo = _learner_actions(expected)
	_start(settings)
	_watch_frames()
	_check(_stage.hud.tools.text().contains("Commentary: full"), "the table says how much it says")
	_check(_stage.hud.tools.button(&"trick").disabled, "there is no trick to look back at yet")
	var turn: int = 0
	while await _to_input() and _phase(_stage) != HandObservation.Phase.HAND_RESULT_LINE:
		match _phase(_stage):
			HandObservation.Phase.TEACHING_LINE:
				await _hear()
			HandObservation.Phase.PASS_INPUT:
				await _pass_scripted()
			HandObservation.Phase.LEARNER_INPUT:
				turn += 1
				await _teach_turn(turn)
			_:
				break
	_check(turn == 13, "thirteen turns were played: %d" % turn)
	_check(_heard.has("Table"), "the table explained the rules")
	_check(_praise_heard == 1, "the learner was praised once: %d" % _praise_heard)
	if _concealed:
		# A bot's reason would speak of a hand nobody sees, so none is
		# given. Only praise puts a character in the waiting balloon.
		_check(_reasons_heard == 0, "no bot explained a play from a hidden hand")
		_check(_heard.size() == 2, "one character spoke, to praise: %s" % str(_heard.keys()))
	else:
		_check(_reasons_heard > 3, "the bots explained their plays: %d" % _reasons_heard)
		for speaker: String in SPEAKERS:
			_check(_heard.has(speaker), "%s spoke during the hand" % speaker)
	_check(_quiet, "the commentary was switched off during the hand")
	if _concealed:
		_check_frames(FRAMES_SEARCHED)
	await _score_and_compare("teach-%s" % route)


## One line in the balloon: who says it, where it stands, what it raises
## and, with hands concealed, that it gives nothing away. Then it is
## answered, by a click on the table or by Enter.
func _hear() -> void:
	await _until(_stage.talk.is_waiting)
	await _pause(0.3)
	var line: LessonLine = _line
	var speaker: String = _stage.lines.speaker_shown
	var words: String = _stage.lines.text_shown
	var key: String = String(line.key) if line != null else "?"
	var first: bool = not _heard.has(speaker)
	_heard[speaker] = _heard.get(speaker, 0) + 1
	_check(not _quiet, "nothing is said once the commentary is off: %s" % key)
	_check(
		_skip_mark < 0 or _lines_shown <= _skip_mark,
		"nothing new is said between skip and the learner's turn: %s" % key
	)
	_check(SPEAKERS.has(speaker), "%s: the balloon names its speaker: %s" % [key, speaker])
	_check(not words.is_empty() and not words.contains("{"), "%s is worded: %s" % [key, words])
	_check(
		_stage.talk.badge_text() == SpeakerStyle.SHAPE_NAMES[SpeakerStyle.shape(speaker)],
		"%s: %s carries the mark %s" % [key, speaker, _stage.talk.badge_text()]
	)
	_check(_stage.hud.line_text().is_empty(), "%s: the strip is empty under the balloon" % key)
	_check_room(key)
	if line != null:
		var own: bool = not _stage.lines.characters.cue_for(line).is_empty()
		var named: String = BalloonLinePresenter.SPEAKER_NAMES[line.speaker] if own else "Table"
		_check(speaker == named, "%s is said by %s: %s" % [key, named, speaker])
		if not own and line.speaker != Hearts.Speaker.TABLE:
			_check(words == line.rule_text, "%s: the table says the rule's own words" % key)
		# Exactly the line's cards stand raised: all of them and no other.
		var wanted: Array[String] = []
		for card: PlayingCard in line.cards:
			wanted.append(String(card.id))
		var raised: Array[String] = _ids(_stage.board.highlighted_ids())
		wanted.sort()
		raised.sort()
		_check(raised == wanted, "%s raises exactly %s: %s" % [key, wanted, raised])
		if key.begins_with("reason_"):
			_reasons_heard += 1
		if line.decision != null:
			var seen: HandObservation = _stage.session.observe()
			_check(
				seen.has_active_seat and Hearts.speaker_for(seen.active_seat) == line.speaker,
				"the acting seat explains"
			)
			for seat: Hearts.Seat in Hearts.seats():
				var plate: String = _stage.hud.plate_text(seat)
				var active: bool = plate.contains("playing") or plate.contains("your turn")
				_check(
					active == (Hearts.speaker_for(seat) == line.speaker),
					"only the acting bot is marked"
				)
		if line.is_praise():
			_praise_heard += 1
			_check(_stage.board.trick_card_ids().size() == 4, "praise holds the trick")
			_check(_stage.talk.footer_text() == line.rule_text, "the facts accompany praise")
			_check(speaker != "Table", "praise is a character's: %s" % speaker)
			_check(line.speaker != Hearts.Speaker.TABLE, "and the session names the character")
			# Hold the name plate glow for the capture,
			# a kept image, then run on.
			var fx: TableFx = _stage.board.fx
			_check(fx.count_of(TableFx.Kind.PRAISE) == 1, "the praised play lights the name plate")
			await _talk_shot("03-praise")
			fx.release()
	_check_table("the line %s" % key)
	if key == String(LessonLine.INTRO_OBJECTIVE):
		await _talk_shot("00-objective")
	elif key == String(LessonLine.EXPLAIN_PASSING):
		await _talk_shot("00b-three-lines")
	elif first and speaker != "Table":
		await _talk_shot("01-says-%s" % speaker.to_lower())
	elif line != null and speaker == "Table" and line.speaker != Hearts.Speaker.TABLE:
		if _once("table-for-a-bot"):
			await _talk_shot("02-table-for-a-bot")
	await _answer_line()


func _answer_line() -> void:
	var step: int = _stage.session.observe().step_id
	if _pointer:
		await _click(Vector2(640.0, 250.0))
	else:
		await _key(KEY_ENTER)
	# A host may clear its table away on the answer.
	await _until(
		func() -> bool: return not _story_table_stands() or _stage.session.observe().step_id != step
	)


## The balloon stands between the trick and the learner's cards and
## covers neither.
func _check_room(key: String) -> void:
	var box: Rect2 = _stage.talk.home_rect()
	_check(_screen().encloses(box), "%s: the balloon is on screen: %s" % [key, box])
	_check(box.end.y <= HAND_TOP, "%s: the balloon ends above the learner's cards: %s" % [key, box])
	for card_id: StringName in _stage.board.trick_card_ids():
		var card: Rect2 = _stage.board.card_node(card_id).get_global_rect()
		_check(not box.intersects(card), "%s: the balloon %s leaves %s clear" % [key, box, card_id])
	for card_id: StringName in _learner_ids():
		var card: Rect2 = _stage.board.card_node(card_id).get_global_rect()
		_check(not box.intersects(card), "%s: the balloon %s leaves the hand clear" % [key, box])


func _pass_scripted() -> void:
	var action: HandAction = _todo.pop_front()
	var before: String = _digest()
	for card: PlayingCard in action.cards:
		await _pick(card.id)
	_check_table("the pass chosen")
	await _confirm_pass()
	await _until(func() -> bool: return _digest() != before)


func _teach_turn(turn: int) -> void:
	_skip_mark = -1
	_check_table("turn %d" % turn)
	if turn == LOOK_BACK_TURN:
		await _look_back()
	if turn == RULES_TURN:
		await _read_rules()
	if turn == QUIET_TURN:
		await _switch_off()
	var action: HandAction = _todo.pop_front()
	var before: String = _digest()
	await _pick(action.cards[0].id)
	await _until(func() -> bool: return _digest() != before)
	if turn == SKIP_TURN:
		await _skip_the_talk()


## T, or its button: the last trick as it was played, and back.
func _look_back() -> void:
	var view: TrickView = _stage.session.previous_trick()
	var panel: TrickPanel = _stage.trick_panel
	_check(
		view != null and not _stage.hud.tools.button(&"trick").disabled, "a trick can be looked at"
	)
	if view == null:
		return
	var focused: StringName = _stage.board.focused_card_id()
	var step: int = _stage.session.observe().step_id
	var digest: String = _digest()
	if _pointer:
		await _click(_stage.hud.tools.button(&"trick").get_global_rect().get_center())
	else:
		await _key(KEY_T)
	_check(panel.is_open(), "the last trick opens")
	await _pause(0.3)
	var played: Array[StringName] = []
	for play: TrickPlay in view.plays:
		played.append(play.card.id)
	_check(panel.card_ids() == played, "it shows the four cards in the order played")
	_check(panel.title_text().contains("Trick %d" % view.number), "it names the trick")
	_check(panel.summary_text() == view.summary, "it says who took it and why")
	_check(panel.tag_texts().size() == 4 and panel.tag_texts()[0].contains("led"), "and who led")
	_check(_screen().encloses(panel.box()), "the panel is on screen")
	if _concealed:
		_check(view.decisions.is_empty(), "a concealed table is given no bot's reasons")
	# Every card on it was played face up, so the scan holds as it stands.
	_check_table("the last trick")
	await _talk_shot("04-last-trick")
	# The table under the panel hears nothing.
	await _key(KEY_R)
	await _key(KEY_LEFT)
	_check(panel.is_open() and _digest() == digest, "no key reaches the table under it")
	if _pointer:
		await _click(Vector2(640.0, 660.0))
	else:
		await _key(KEY_ESCAPE)
	_check(not panel.is_open() and panel.card_ids().is_empty(), "it closes and holds no card")
	_check(_stage.session.observe().step_id == step, "looking back asked nothing of the session")
	_check(_digest() == digest, "and changed nothing in it")
	if not _pointer:
		_check(_stage.board.focused_card_id() == focused, "the keyboard is back on its card")


## H, or its button: the rules of this match, read rule by rule.
func _read_rules() -> void:
	var step: int = _stage.session.observe().step_id
	var digest: String = _digest()
	var focused: StringName = _stage.board.focused_card_id()
	if _pointer:
		await _click(_stage.hud.tools.button(&"rules").get_global_rect().get_center())
	else:
		await _key(KEY_H)
	var page: RulesScreen = _stage.rules_screen
	_check(page != null, "the rules page opens over the table")
	if page == null:
		return
	await _pause(0.3)
	var reference: Array[RuleReferenceEntry] = _stage.session.rules_reference()
	_check(page.entries.size() == reference.size(), "one page per rule of the session's reference")
	for index: int in range(reference.size()):
		_check(page.selected_index() == index, "Down reaches rule %d" % index)
		_check(page.page_text().contains(reference[index].text), "it states the rule")
		_check(
			page.page_cards() == RulesScreen.cards_of(reference[index].example),
			"its example is drawn with the example's cards: %s" % str(page.page_cards())
		)
		for face: LessonCardFace in page.page_faces():
			_check(_screen().encloses(face.get_global_rect()), "its cards are on screen")
		# With hands concealed too: the page is the rules' own and names
		# no card for having been dealt.
		_check_table("the rules page, rule %d" % index)
		if page.selected_key() in [&"passing", &"first_trick", &"shooting_the_moon"]:
			await _talk_shot("05-rules-%s" % page.selected_key())
		await _key(KEY_DOWN)
	await _key(KEY_R)
	_check(_stage.rules_screen != null and _digest() == digest, "no key reaches the table under it")
	if _pointer:
		await _click(page.back_button().get_global_rect().get_center())
	else:
		await _key(KEY_ESCAPE)
	await _pause(0.2)
	_check(_stage.rules_screen == null, "the page closes")
	_check(_stage.session.observe().step_id == step and _digest() == digest, "nothing moved")
	if not _pointer:
		_check(_stage.board.focused_card_id() == focused, "the keyboard is back on its card")
	_check_table("back from the rules page")


## S, or its button, after the learner's card: whatever is on screen
## still waits, and nothing more is said before the learner's next turn.
func _skip_the_talk() -> void:
	_skip_mark = _lines_shown
	if _pointer:
		await _click(_stage.hud.tools.button(&"skip").get_global_rect().get_center())
	else:
		await _key(KEY_S)
	_check(_stage.commentary() == Commentary.Level.FULL, "skip leaves the level as it is")


## C, or its button, at the learner's turn: off from the next line on.
func _switch_off() -> void:
	var digest: String = _digest()
	_check(_stage.commentary() == Commentary.Level.FULL, "the table talked until now")
	if _pointer:
		await _click(_stage.hud.tools.button(&"talk").get_global_rect().get_center())
	else:
		await _key(KEY_C)
	_check(_stage.commentary() == Commentary.Level.OFF, "one step takes full to off")
	_check(_stage.hud.tools.text().contains("Commentary: off"), "the button says so")
	_check(_digest() == digest, "the level moves no card")
	_quiet = true
	await _talk_shot("06-commentary-off")


## The table may say something about the score once it is answered.
func _after_score() -> void:
	await get_tree().process_frame
	var guard: int = 0
	while guard < 20 and _story_table_stands():
		guard += 1
		if _phase(_stage) != HandObservation.Phase.TEACHING_LINE:
			break
		await _hear()


func _story_table_stands() -> bool:
	return is_instance_valid(_stage) and _stage.is_inside_tree() and not _stage.is_closed()


func _at_input() -> bool:
	if _phase(_stage) == HandObservation.Phase.TEACHING_LINE:
		return _stage.talk.is_waiting()
	return super()


func _on_stage_made() -> void:
	_stage.lines.line_shown.connect(_on_line_shown)


func _on_line_shown(_step_id: int, line: LessonLine) -> void:
	if line.kind == LessonLine.Kind.REMARK:
		if _shots_wanted and not _remark_seen:
			_remark_seen = true
			_shot("02b-public-remark")
		return
	if line.is_praise():
		_hold_praise.call_deferred()
	_line = line
	_lines_shown += 1
	_keys.append(line.key)


## Stops the reward of a praised play at one moment, whenever the run gets
## round to looking at it.
func _hold_praise() -> void:
	if is_instance_valid(_stage) and not _stage.is_closed():
		_stage.board.fx.hold_at(TableFx.Kind.PRAISE, PRAISE_MOMENT)


## A capture of the table while a line or a page waits. Several of these
## are kept images, so the glints have ended first.
func _talk_shot(checkpoint: String) -> void:
	if _shots_wanted:
		await _rest()
		await _shot(checkpoint)


#endregion

#region The host story


func _drive_story(route: String) -> void:
	var shown_hands: Hearts.Visibility = Hearts.Visibility.OPEN
	if route == "concealed":
		shown_hands = Hearts.Visibility.CONCEALED
	var seed_value: int = 0
	var whole: MatchResult = null
	var runner: HeartsRunner = HeartsRunner.new()
	for candidate: int in range(1, 60):
		var found: MatchResult = runner.run(HostHandStory.make_setup(candidate, shown_hands))
		var queens: Array[NarrativeCue] = found.cues_of(NarrativeCue.QUEEN_TAKEN)
		if queens.size() == 2 and not Hearts.is_learner(queens[0].recipient):
			seed_value = candidate
			whole = found
			break
	_check(whole != null, "a seed under 60 gives a bot the queen in the first hand")
	if whole == null:
		return
	_todo = _learner_actions(whole)
	var packed: PackedScene = load(HOST_PATH) as PackedScene
	_story = packed.instantiate() as HostHandStory
	_story.match_seed = seed_value
	_story.visibility = shown_hands
	# The rain stands still, so the story's checkpoints are the same frame
	# in every run and the kept image of the choice can be compared.
	_story.rain.held_at = RAIN_MOMENT
	_watch_frames()
	_story.line_shown.connect(_said.append)
	_story.hand_started.connect(_adopt)
	get_tree().root.add_child(_story)
	get_tree().current_scene = _story
	await _until(func() -> bool: return _said.size() == 1)
	await _pause(0.4)
	await _shot("00-intro")
	await _story_enter(2)
	await _story_enter(0)
	await _until(func() -> bool: return _story.stage != null)
	_check(_story.hands_started == 1 and _story.stage.hosted, "the story opens a table of its own")
	_check(_stage.commentary() == Commentary.Level.FULL, "with everything explained")
	_check(_stage.hud.facts_text().contains("Hand 1 of 2"), "for a match of two hands")
	await _story_hand("01-first-hand")
	await _until(_stage.hud.is_score_ready)
	_check(_stage.hud.advance_text.contains("Continue"), "the score is the story's to follow")
	_check(_story.stored.is_empty(), "nothing is stored before the score is answered")
	await _pause(0.9)
	await _shot("02-first-score")
	var first: HandStage = _stage
	await _key(KEY_ENTER)
	await _after_score()
	await _until(func() -> bool: return _story.stage == null)
	await _pause(0.4)
	# Freed, not set aside: a table out of the tree but alive does not pass.
	_check(not is_instance_valid(first), "the table is gone, freed with its session")
	_check(
		get_tree().root.find_children("*", "Card", true, false).is_empty(), "and no card with it"
	)
	var copied: Dictionary = str_to_var(var_to_str(_story.stored))
	var mark: HandBoundary = HandBoundary.from_data(copied)
	_check(mark.problems.is_empty(), "the snapshot is plain data that reads back")
	_check(mark.hands_played == 1 and mark.next_hand_number == 2, "one hand in, one to come")
	_check(not mark.match_over, "the match is not over")
	_check(mark.introduced_concepts.has(LessonLine.CONCEPT_OBJECTIVE), "it holds what was taught")
	var queen: NarrativeCue = whole.cues_of(NarrativeCue.QUEEN_TAKEN)[0]
	var state: Dictionary = _story.story_state()
	_check(
		str(state["queen_taker"]) == String(Hearts.seat_key(queen.recipient)),
		"the story knows who took the queen: %s" % str(state["queen_taker"])
	)
	_check(_story.biscuits == 1, "a fresh cue earns its reward once")
	# V2 of the v0.3 review: hand one is held to the runner's hand one in
	# full, not to a few numbers that two different hands could share.
	var first_same: bool = _story_hand_matches(0, whole, runner, mark)
	await _until(func() -> bool: return _said.size() == 3)
	_check(_said[2].contains(HandText.seat_name(queen.recipient)), "and says so: %s" % _said[2])
	_check(
		_said[2].contains(HeartsRuleText.points_text(mark.totals[Hearts.Seat.LEARNER])),
		"with the learner's score from the snapshot"
	)
	await _pause(0.4)
	await _shot("03-between")
	await _story_enter(4)
	await _story_enter(0)
	await _until(_story.is_choice_shown)
	await _pause(0.3)
	await _shot("04-choice")
	await _key(KEY_ENTER)
	await _until(func() -> bool: return _said.size() == 5)
	await _pause(0.3)
	var shown: int = _lines_shown
	await _key(KEY_ENTER)
	await _until(func() -> bool: return _story.stage != null)
	_check(_story.hands_started == 2 and _stage != first, "a second table is opened")
	_check(_stage.setup.first_hand_number == 2, "for the hand that was due")
	_check(_stage.hud.facts_text().contains("Hand 2 of 2"), "and the table counts it so")
	await _story_hand("05-resumed-hand")
	for seat: Hearts.Seat in Hearts.seats():
		_check(
			_stage.hud.plate_totals[seat] == str(mark.totals[seat]),
			"the plate of seat %d carries the stored total on" % seat
		)
	_check(_objective_lines_since(shown) == 0, "the aim of the game is not explained twice")
	await _until(_stage.hud.is_score_ready)
	await _pause(0.9)
	await _shot("06-match-score")
	await _key(KEY_ENTER)
	await _after_score()
	await _until(func() -> bool: return _story.stage == null and _story.result != null)
	var result: MatchResult = _story.result
	if result == null:
		return
	var last: HandBoundary = HandBoundary.from_data(_story.stored)
	var same: bool = (
		first_same
		and _story_hand_matches(1, whole, runner, last)
		and result.totals == whole.totals
		and result.winners == whole.winners
		and result.hands.size() == 1
		and result.hands[0].fingerprint() == whole.hands[1].fingerprint()
	)
	_check(same, "the resumed match ends as the uninterrupted one does, hand for hand")
	var resumed_cues: Array[StringName] = result.cue_ids
	for cue_id: StringName in resumed_cues:
		_check(whole.cue_ids.has(cue_id), "the cue %s is one of the whole match" % cue_id)
	var plays: PackedStringArray = PackedStringArray()
	for actions: PackedStringArray in _story_actions:
		plays.append("; ".join(actions))
	print(
		(
			"drive: hand outcome route=story-%s seed=%d plays=%s totals=%s cues=%s runner=%s"
			% [
				route,
				seed_value,
				"|".join(plays).sha256_text().left(16),
				str(result.totals),
				str(_story_cues),
				"same" if same else "DIFFERENT"
			]
		)
	)
	_check(HandBoundary.from_data(_story.stored).match_over, "the last snapshot says it is over")
	await _until(func() -> bool: return _said.size() == 6)
	_check(
		_said[5].contains(HeartsRuleText.points_text(whole.totals[Hearts.Seat.LEARNER])),
		"the ending tells the learner's total: %s" % _said[5]
	)
	await _pause(0.4)
	await _shot("07-ending")
	await _key(KEY_ENTER)
	await _until(func() -> bool: return _story.beat == HostHandStory.Beat.ENDED)
	_check(_story.stage == null and not _story.is_choice_shown(), "the story has ended")
	if shown_hands == Hearts.Visibility.CONCEALED:
		_check_frames(FRAMES_SEARCHED)
	await _pause(0.3)
	await _shot("08-ended")


## Plays the hand on the story's table to its score, hearing every line.
func _story_hand(checkpoint: String) -> void:
	var taken: bool = false
	var turn: int = 0
	while await _to_input() and _phase(_stage) != HandObservation.Phase.HAND_RESULT_LINE:
		match _phase(_stage):
			HandObservation.Phase.TEACHING_LINE:
				await _hear()
			HandObservation.Phase.PASS_INPUT:
				for seat: Hearts.Seat in Hearts.seats():
					_dealt[seat] = _stage.board.hand_card_ids(seat)
				await _pass_scripted()
			HandObservation.Phase.LEARNER_INPUT:
				turn += 1
				if turn == 1:
					_note_story_passes()
				if not taken:
					taken = true
					await _pause(0.5)
					await _shot(checkpoint)
					# The rest of the hand at the brisk pace, as F sets it.
					await _key(KEY_F)
				_check_table("the story's hand, turn %d" % turn)
				var action: HandAction = _todo.pop_front()
				var before: String = _digest()
				await _pick(action.cards[0].id)
				await _until(func() -> bool: return _digest() != before)
			_:
				break
	_check(turn == 13, "the story's hand has thirteen turns: %d" % turn)


## The story's table becomes the table this run reads and plays.
func _adopt(table: HandStage) -> void:
	_stage = table
	_shots_wanted = false
	_settled = 0
	_seen.clear()
	# Read from the story: the table has no setup yet. The search takes in
	# the host's own words and buttons around the table.
	_concealed = _story.visibility == Hearts.Visibility.CONCEALED
	_scan_top = _story
	_stage.match_finished.connect(_results.append)
	_stage.board.card_played.connect(_on_card_played)
	_stage.board.table_rebuilt.connect(_on_table_rebuilt)
	_stage.lines.line_shown.connect(_on_line_shown)
	_dealt.clear()
	_story_actions.append(PackedStringArray())
	_story_cues.append(PackedStringArray())
	_stage.board.card_played.connect(_on_story_play)
	_stage.session.cues_released.connect(_on_story_beat)


func _on_story_play(card_id: StringName, seat: Hearts.Seat) -> void:
	_story_actions[-1].append("play %s %s" % [Hearts.seat_key(seat), card_id])


func _on_story_beat(beat: CueBeat) -> void:
	for cue_id: StringName in beat.ids():
		_story_cues[-1].append(String(cue_id))


## At the learner's first turn of an open hand: what each seat gave away
## is what it was dealt and neither holds now nor has played since.
func _note_story_passes() -> void:
	if _dealt.is_empty():
		return
	var passes: PackedStringArray = PackedStringArray()
	for seat: Hearts.Seat in Hearts.seats():
		# A concealed table shows no bot's cards, so no bot's pass.
		if _concealed and not Hearts.is_learner(seat):
			continue
		var kept: Array[StringName] = _stage.board.hand_card_ids(seat)
		var given: PackedStringArray = PackedStringArray()
		var before: Array = _dealt[seat]
		for card_id: StringName in before:
			var played: String = "play %s %s" % [Hearts.seat_key(seat), card_id]
			if not kept.has(card_id) and not _story_actions[-1].has(played):
				given.append(String(card_id))
		given.sort()
		passes.append("pass %s %s" % [Hearts.seat_key(seat), ",".join(given)])
	_story_actions[-1] = passes + _story_actions[-1]


## A hand's accepted actions in the form the scene can be read in: each
## seat's pass with its cards sorted, by seat, then every play in order.
##
## With the hands concealed the table shows the learner's pass alone, so
## [param learner_only] leaves the bots' passes out. Every play is public
## in both modes and all fifty-two are compared.
static func _canonical(actions: Array[HandAction], learner_only: bool) -> PackedStringArray:
	var passes: Dictionary[Hearts.Seat, String] = {}
	var plays: PackedStringArray = PackedStringArray()
	for action: HandAction in actions:
		if action.kind == HandAction.Kind.PASS and learner_only:
			if not Hearts.is_learner(action.seat):
				continue
		var ids: PackedStringArray = PackedStringArray()
		for card: PlayingCard in action.cards:
			ids.append(String(card.id))
		if action.kind == HandAction.Kind.PASS:
			ids.sort()
			passes[action.seat] = "pass %s %s" % [Hearts.seat_key(action.seat), ",".join(ids)]
		else:
			plays.append("play %s %s" % [Hearts.seat_key(action.seat), ids[0]])
	var found: PackedStringArray = PackedStringArray()
	for seat: Hearts.Seat in Hearts.seats():
		if passes.has(seat):
			found.append(passes[seat])
	return found + plays


## Holds one hand the story played to the same hand of the uninterrupted
## headless match: every pass and play as the table showed them, the cues
## released, and the stored snapshot's facts with its cue ledger in order.
func _story_hand_matches(
	index: int, whole: MatchResult, runner: HeartsRunner, mark: HandBoundary
) -> bool:
	var number: int = index + 1
	if _story_actions.size() <= index or whole.hands.size() <= index:
		_check(false, "hand %d was played at a table of the story" % number)
		return false
	var record: HandRecord = whole.hands[index]
	var actions: bool = _story_actions[index] == _canonical(record.actions, _concealed)
	_check(
		actions,
		(
			"hand %d was passed and played as the runner's: %s"
			% [number, "; ".join(_story_actions[index])]
		)
	)
	var raised: PackedStringArray = PackedStringArray()
	for cue: NarrativeCue in record.cues:
		raised.append(String(cue.id))
	var released: PackedStringArray = _story_cues[index].duplicate()
	raised.sort()
	released.sort()
	var cues: bool = released == raised
	_check(cues, "hand %d released the runner's cues: %s" % [number, released])
	var facts: bool = (
		runner.boundaries.size() > index
		and mark.fingerprint() == runner.boundaries[index].fingerprint()
	)
	_check(facts, "the snapshot after hand %d is the runner's, cue ledger and all" % number)
	return actions and cues and facts


## Answers the story's line once it has been up long enough to read, and
## waits for the line numbered [param next], or for nothing when zero.
func _story_enter(next: int) -> void:
	await _pause(0.35)
	await _key(KEY_ENTER)
	if next > 0:
		await _until(func() -> bool: return _said.size() >= next)


func _objective_lines_since(shown: int) -> int:
	return _keys.slice(shown).count(LessonLine.INTRO_OBJECTIVE)

#endregion
