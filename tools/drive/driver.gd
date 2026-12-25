# SPDX-License-Identifier: MPL-2.0
extends "drive_kit.gd"
## Scripted rendered run of the example scenes. It sends real key and mouse
## events through the engine's input queue, waits for the scene to react,
## saves a screenshot at each named checkpoint and checks what it sees.
##
## Started by tools/drive/drive.gd, which documents the arguments. The
## route names the learner's first club and the input method is a separate
## argument. A lesson run plays its first club, restarts and plays the other
## club by the same method. Each finished run prints one outcome line, and
## tools/dev.py requires both clubs by both methods with the same outcome.
## Exit code 0 means every check passed.

const LESSON_PATH: String = "res://examples/lesson/lesson.tscn"
const HOST_PATH: String = "res://examples/host/host.tscn"
const MINIMUM_CHECKS: int = 60
const HAND_SCENES: Array[String] = ["menu", "play"]
const DUEL_SCENE: String = "duel"
const TEACH_SCENES: Array[String] = ["teach", "story"]
const DESCRIPTIONS: Dictionary[String, String] = {
	"5C": "Five of clubs. Can play. Follows clubs.",
	"KC": "King of clubs. Can play. Follows clubs.",
	"4S": "Four of spades. Cannot play. Follow clubs.",
	"8H": "Eight of hearts. Cannot play. Follow clubs.",
}


func _ready() -> void:
	super()
	var scene_name: String = _arguments.get("scene", "lesson")
	if scene_name in HAND_SCENES or scene_name in TEACH_SCENES or scene_name == DUEL_SCENE:
		# The menu and the full hand have a driver of their own beside this
		# one, the talking table and its host story one more, and the
		# two-player tables theirs.
		var own: Script = get_script()
		var file: String = "teach_driver.gd" if scene_name in TEACH_SCENES else "hand_driver.gd"
		if scene_name == "menu":
			file = "menu_driver.gd"
		elif scene_name == DUEL_SCENE:
			file = "duel_driver.gd"
		var hand_script: GDScript = (
			load(own.resource_path.get_base_dir().path_join(file)) as GDScript
		)
		var hand: Node = hand_script.new()
		hand.name = "HandDriver"
		add_child(hand)
		return
	_run.call_deferred()


func _run() -> void:
	var scene_name: String = _arguments.get("scene", "lesson")
	var route: String = _arguments.get("route", "king")
	var method: String = _arguments.get("input", "pointer")
	var pointer: bool = method == "pointer"
	_check(method in ["pointer", "keyboard"], "--input is pointer or keyboard, not %s" % method)
	_check(route in ["king", "five"], "--route is king or five, not %s" % route)
	_announce(scene_name, route, method)
	if scene_name == "host":
		await _drive_host(route, pointer)
	else:
		await _drive_lesson(route, pointer)
	await _finish(MINIMUM_CHECKS)


#region Lesson


## The runs below know the cards of the one arranged trick, so they ask for
## it. A player gets another trick every time.
static func _set_written_trick(scene: Node) -> void:
	scene.set("trick", load(HeartsFixture.LAST_CLUB_PATH))


func _drive_lesson(route: String, pointer: bool) -> void:
	var stage: LessonStage = _open(LESSON_PATH, _set_written_trick) as LessonStage
	var other: String = "five" if route == "king" else "king"
	await _play_lesson(stage, route, pointer, true, true)
	if pointer:
		# Pointer: press the button on the result panel.
		var button: Button = (
			(
				stage
				. find_child("ResultPanel", true, false)
				. find_children("*", "Button", true, false)[0]
			)
			as Button
		)
		await _click(button.global_position + button.size * 0.5)
	else:
		await _key(KEY_R)
	await _until(func() -> bool: return _phase(stage) == LessonObservation.Phase.NPC_LINE)
	await _pause(0.65)
	_check(not stage.is_result_shown(), "restart hides the result panel")
	_check(stage.session.observe().cards_in_hands == 16, "restart restores sixteen cards")
	_check(stage.session.observe().cue_ids.is_empty(), "restart empties the cue ledger")
	_check(stage.board.trick_card_ids().is_empty(), "restart clears the trick")
	_check(stage.board.score_text(Hearts.Seat.WILLIAM) == "0 points", "restart resets the score")
	await _shot("14-restarted")
	_prefix = "%s-then-%s" % [_prefix, other]
	await _play_lesson(stage, other, pointer, false, false)
	await _restart_in_flight(stage, pointer)


## R while the led card is in the air: the lesson starts over and nothing
## of the interrupted run is left, neither a card, a mark nor a cue.
func _restart_in_flight(stage: LessonStage, pointer: bool) -> void:
	await _key(KEY_R)
	await _until(func() -> bool: return _line(stage) == &"reason_create_void")
	await _pause(0.6)
	await _advance(pointer)
	await _until(func() -> bool: return _line(stage) == &"remark_void_holds_queen")
	await _pause(0.4)
	# A slow card, so a slow machine still finds it in the air.
	var usual: float = stage.board.move_seconds
	stage.board.move_seconds = 4.0
	await _advance(pointer)
	await _until(func() -> bool: return stage.board.trick_card_ids().size() == 1)
	_check(_phase(stage) == LessonObservation.Phase.ANIMATING, "the led card is in the air")
	stage.board.move_seconds = usual
	await _key(KEY_R)
	var observation: LessonObservation = stage.session.observe()
	_check(observation.cards_in_hands == 16, "restart in flight restores sixteen cards")
	_check(observation.cue_ids.is_empty(), "restart in flight leaves no cue")
	_check(stage.board.trick_card_ids().is_empty(), "restart in flight clears the trick")
	_check(not stage.is_result_shown(), "restart in flight shows no result")
	await _until(func() -> bool: return _line(stage) == &"reason_create_void")
	await _pause(0.6)
	_check(_ids(stage.board.highlighted_ids()) == ["JC"], "only the new line's mark is up")
	_check(
		_ids(stage.board.hand_card_ids(Hearts.Seat.WILLIAM)).has("JC"),
		"the led card is back in William's hand"
	)
	_check(stage.session.observe().refusal_count == 0, "the restarted run starts clean")
	await _shot("15-restarted-in-flight")


## Plays one run by one input method. With [param thorough] it stops at
## every checkpoint.
## [param fresh] is true for the first run of a session, which opens on the
## objective. A restart does not repeat it.
func _play_lesson(
	stage: LessonStage, route: String, pointer: bool, thorough: bool, fresh: bool
) -> void:
	var session: LessonSession = stage.session
	var board: TableBoard = stage.board
	var learner_card: String = "KC" if route == "king" else "5C"
	var taker: Hearts.Seat = Hearts.Seat.LEARNER if route == "king" else Hearts.Seat.WILLIAM
	var start_print: String = session.observe().state_fingerprint

	if thorough:
		await _pause(0.14)
		await _shot("00-deal")
	if fresh:
		await _read_objective(stage, pointer)
	await _until(func() -> bool: return _line(stage) == &"reason_create_void")
	await _pause(0.6)
	_check(
		session.observe().phase == LessonObservation.Phase.NPC_LINE,
		"a run that already stated the objective opens on William"
	)
	_check(_ids(board.highlighted_ids()) == ["JC"], "William's plan marks J of clubs")
	_check(stage.balloon.speaker_text() == CastNames.of(&"william"), "William speaks first")
	if thorough:
		await _shot("01-william-plan")
	await _advance(pointer)
	await _until(func() -> bool: return _line(stage) == &"remark_void_holds_queen")
	await _pause(0.4)
	_check(
		_ids(board.highlighted_ids()) == ["JC", "QS"], "the remark marks J of clubs and Q of spades"
	)
	_check(board.trick_card_ids().is_empty(), "no card moves before the learner advances")
	if thorough:
		await _shot("02-william-remark")
	await _advance(pointer)
	if thorough:
		await _shot("02b-flight")
	await _until(func() -> bool: return _line(stage) == &"reason_preserve_low")
	if thorough:
		await _pause(0.13)
		await _shot("02c-raised")
	await _pause(0.5)
	_check(_ids(board.trick_card_ids()) == ["JC"], "J of clubs is led")
	_check(
		_ids(board.highlighted_ids()) == ["JC", "3C", "9C"],
		"Emily's line marks J, 3 and 9 of clubs"
	)
	var before_emily: String = session.observe().state_fingerprint
	if thorough:
		await _shot("03-emily-line")
		# Reading the lesson changes nothing, and nothing moves while she speaks.
		await _pause(0.6)
		_check(
			session.observe().state_fingerprint == before_emily, "state holds during Emily's line"
		)
		_check(
			_ids(board.highlighted_ids()) == ["JC", "3C", "9C"], "marks hold during Emily's line"
		)
		# A double press advances once. It must not also play a learner card.
		await _double_press(pointer)
	else:
		await _advance(pointer)
	await _until(func() -> bool: return _phase(stage) == LessonObservation.Phase.LEARNER_INPUT)
	await _pause(0.5)
	_check(_ids(board.trick_card_ids()) == ["JC", "9C"], "Emily plays 9 of clubs, once")
	_check(
		_ids(board.hand_card_ids(Hearts.Seat.LEARNER)).size() == 4,
		"the advance press played no learner card"
	)
	_check(_ids(board.highlighted_ids()) == ["5C", "KC"], "the prompt marks both clubs")
	_check(board.is_input_enabled(), "the table takes input on the learner's turn")
	_check(
		stage.goal_text() == "Lowest score wins. Hearts cost 1, the queen of spades costs 13.",
		"the goal reminder is up on the learner's turn: %s" % stage.goal_text()
	)
	if thorough:
		await _shot("04-learner-prompt")
		await _inspect_by_keyboard(stage)
		if pointer:
			await _refuse_by_pointer(stage)
		else:
			await _refuse_by_keyboard(stage)
		if pointer:
			await _hover_edges_by_pointer(stage)
	var before_play: String = session.observe().state_fingerprint
	if pointer:
		# The first run plays by a click on the top strip of the raised,
		# marked club, the run after the restart by one on its bottom strip.
		await _click(_edge_point(board, learner_card, thorough))
	else:
		await _focus_by_keyboard(board, learner_card)
		await _key(KEY_ENTER)
		# A second Enter right away must not play another card.
		await _key(KEY_ENTER)
	await _until(func() -> bool: return _line(stage) == &"reason_discard_queen")
	await _pause(0.5)
	_check(session.observe().state_fingerprint != before_play, "a legal club is committed")
	_check(
		_ids(board.trick_card_ids()) == ["JC", "9C", learner_card],
		"the learner's club is in the trick"
	)
	_check(
		_ids(board.hand_card_ids(Hearts.Seat.LEARNER)).size() == 3,
		"exactly one learner card left the hand"
	)
	_check(_ids(board.highlighted_ids()) == ["QS"], "James's line marks the queen of spades")
	if thorough:
		await _shot("11-james-line")
	if thorough and pointer:
		await _drag_during_speech(stage, learner_card)
	else:
		await _advance(pointer)
	await _until(func() -> bool: return _line(stage) == &"result_queen_taken")
	if thorough:
		await _pause(0.18)
		await _shot("11b-queen-burst")
		await _pause(0.19)
		await _shot("11c-score-count")
	await _pause(0.5)
	_check(board.trick_card_ids().size() == 4, "four cards are in the trick")
	_check(stage.balloon.speaker_text() == CastNames.of(&"william"), "William voices the result")
	var footer: String = stage.balloon.footer_text()
	_check(
		footer.contains("was the highest club"), "the result says why the club wins: %s" % footer
	)
	_check(
		footer.contains("The queen of spades adds 13 points."), "the result says why it costs 13"
	)
	_check(
		footer.ends_with("Points count against whoever takes them."),
		"the result says who bears the points"
	)
	if thorough:
		await _shot("12-result-line")
	await _advance(pointer)
	await _until(func() -> bool: return stage.is_result_shown())
	if thorough:
		await _shot("12b-sweep")
	await _pause(0.55)
	var result: LessonResult = session.result()
	_check(
		result != null and result.queen_recipient == taker, "the queen goes to the expected seat"
	)
	var expected: Array[int] = [0, 0, 0, 0]
	expected[taker] = 13
	_check(
		result != null and result.score_deltas == expected, "score deltas are %s" % str(expected)
	)
	_check(result != null and result.cue_ids.size() == 1, "one cue is emitted")
	_check(board.score_text(taker) == "13 points", "the table shows 13 points for the taker")
	_check(board.trick_card_ids().is_empty(), "the trick is cleared after the result")
	_check(session.observe().state_fingerprint != start_print, "the position changed")
	print("drive: route=%s result: %s" % [route, stage.result_text().replace("\n", " | ")])
	if result != null:
		print(
			(
				"drive: outcome card=%s input=%s recipient=%s deltas=%s cues=%s"
				% [
					learner_card,
					"pointer" if pointer else "keyboard",
					Hearts.seat_key(result.queen_recipient) if result.queen_taken else &"none",
					str(result.score_deltas),
					str(result.cue_ids),
				]
			)
		)
	await _shot("13-score")


## A drag while James speaks. Dragging is not supported: the press counts
## as the one click that answers the line, and no card follows the pointer
## or is played.
func _drag_during_speech(stage: LessonStage, learner_card: String) -> void:
	var board: TableBoard = stage.board
	var held: Array[String] = _ids(board.hand_card_ids(Hearts.Seat.LEARNER))
	var card_id: String = held[0]
	var home: Vector2 = board.card_node(StringName(card_id)).global_position
	var refusals: int = stage.session.observe().refusal_count
	await _drag(_card_point(board, card_id), Vector2(640.0, 290.0))
	await _until(func() -> bool: return _line(stage) == &"result_queen_taken")
	await _pause(0.3)
	_check(_ids(board.hand_card_ids(Hearts.Seat.LEARNER)) == held, "a drag moves no learner card")
	_check(
		board.card_node(StringName(card_id)).global_position.distance_to(home) < 1.0,
		"the dragged card is where it was"
	)
	_check(
		_ids(board.trick_card_ids()).slice(0, 3) == ["JC", "9C", learner_card],
		"a drag adds no learner card to the trick"
	)
	_check(stage.session.observe().refusal_count == refusals, "a drag is not a card choice")


## Keyboard alone: focus every learner card and read its caption.
## The table states the objective first and marks every penalty card.
func _read_objective(stage: LessonStage, pointer: bool) -> void:
	await _until(func() -> bool: return _line(stage) == &"intro_objective")
	await _pause(0.6)
	var text: String = stage.balloon.line_text()
	_check(stage.balloon.speaker_text() == "Table", "the table states the objective")
	_check(
		(
			text.contains("Every heart you take costs 1 and the queen of spades costs 13.")
			and text.contains("Lowest score wins")
		),
		"the objective names the costs and the aim: %s" % text
	)
	_check(
		_ids(stage.board.highlighted_ids()) == ["KH", "5H", "8H", "QS", "2H"],
		"the objective marks every heart and the queen of spades"
	)
	_check(stage.board.trick_card_ids().is_empty(), "no card moves during the objective")
	_check(not stage.board.is_input_enabled(), "the table takes no card during the objective")
	await _shot("00-objective")
	await _advance(pointer)


func _inspect_by_keyboard(stage: LessonStage) -> void:
	var board: TableBoard = stage.board
	var order: Array[String] = ["5C", "KC", "4S", "8H"]
	for index: int in range(order.size()):
		var card_id: String = order[index]
		if index > 0:
			await _key(KEY_RIGHT)
		_check(String(board.focused_card_id()) == card_id, "keyboard focus reaches %s" % card_id)
		_check(
			board.caption_text() == DESCRIPTIONS[card_id],
			"focus on %s reads '%s'" % [card_id, board.caption_text()]
		)
		var node: Card = board.card_node(StringName(card_id))
		var spoken: String = "%s. %s" % [node.accessibility_name, node.accessibility_description]
		_check(
			spoken == DESCRIPTIONS[card_id], "%s is named the same for assistive tools" % card_id
		)
		_check(node.tooltip_text.is_empty(), "%s opens no tooltip popup" % card_id)
		_check(
			not node.accessibility_description.is_empty(),
			"%s has an accessibility description" % card_id
		)
		await _shot("%02d-focus-%s" % [5 + index, card_id.to_lower()])


func _refuse_by_keyboard(stage: LessonStage) -> void:
	var before: LessonObservation = stage.session.observe()
	await _focus_by_keyboard(stage.board, "4S")
	await _key(KEY_ENTER)
	await _pause(0.5)
	_check_refusal(stage, before, "4S", 1)
	await _shot("09-refused-4s-keyboard")
	await _focus_by_keyboard(stage.board, "8H")
	await _key(KEY_SPACE)
	await _pause(0.5)
	_check_refusal(stage, before, "8H", 2)
	await _shot("10-refused-8h-keyboard")


func _refuse_by_pointer(stage: LessonStage) -> void:
	var board: TableBoard = stage.board
	var before: LessonObservation = stage.session.observe()
	await _click(_card_point(board, "4S"))
	await _pause(0.5)
	_check_refusal(stage, before, "4S", 1)
	await _shot("09-refused-4s-pointer")
	# A double click on an illegal card is two refusals and still no play.
	await _click(_card_point(board, "8H"))
	await _click(_card_point(board, "8H"))
	await _pause(0.5)
	_check_refusal(stage, before, "8H", 3)
	await _shot("10-refused-8h-pointer")
	# The pointer leaves the hand, Simple Cards drops focus, and the first
	# navigation key has to bring it back.
	await _move(Vector2(200.0, 150.0))
	await _pause(0.3)
	_check(String(board.focused_card_id()) == "", "focus is dropped when the pointer leaves")
	await _key(KEY_LEFT)
	_check(String(board.focused_card_id()) != "", "a navigation key recovers focus")


## The visible top and bottom strips of both raised, marked clubs take the
## pointer: focus stays, the caption reads the card, and what is drawn
## under the pointer is the card's own border.
func _hover_edges_by_pointer(stage: LessonStage) -> void:
	var board: TableBoard = stage.board
	for card_id: String in ["5C", "KC"]:
		var face: LessonCardFace = board.card_node(StringName(card_id)).get_layout()
		for top: bool in [true, false]:
			var strip: String = "top" if top else "bottom"
			var point: Vector2 = _edge_point(board, card_id, top)
			await _move(point)
			# Longer than a focus or highlight animation, and longer than the
			# engine waits before it would open a tooltip.
			await _pause(0.7)
			var what: String = "the %s strip of %s" % [strip, card_id]
			_check(String(board.focused_card_id()) == card_id, "%s keeps focus" % what)
			_check(board.caption_text() == DESCRIPTIONS[card_id], "%s reads the card" % what)
			_check(face.highlighted and face.focus_ring, "%s is marked and focused" % what)
			_check(face.art_shift() == Vector2.ZERO, "%s is drawn where it is hit" % what)
			await RenderingServer.frame_post_draw
			var seen: Color = get_viewport().get_texture().get_image().get_pixelv(Vector2i(point))
			var gold: Color = TableSkin.worn().accent
			var off: float = absf(seen.r - gold.r) + absf(seen.g - gold.g) + absf(seen.b - gold.b)
			_check(off < 0.2, "%s shows the card's gold border, saw %s" % [what, seen.to_html()])
			await _shot("10b-edge-%s-%s" % [strip, card_id.to_lower()])
	_check(board.trick_card_ids().size() == 2, "hovering the strips played no card")


func _check_refusal(
	stage: LessonStage, before: LessonObservation, card_id: String, refusals: int
) -> void:
	var after: LessonObservation = stage.session.observe()
	var board: TableBoard = stage.board
	_check(
		after.state_fingerprint == before.state_fingerprint,
		"refusing %s changes no state" % card_id
	)
	_check(after.refusal_count == before.refusal_count + refusals, "%s is refused" % card_id)
	_check(after.phase == LessonObservation.Phase.LEARNER_INPUT, "the turn is not forfeited")
	_check(
		_ids(board.hand_card_ids(Hearts.Seat.LEARNER)).has(card_id),
		"%s stays in the hand" % card_id
	)
	_check(board.trick_card_ids().size() == 2, "the trick still holds two cards")
	_check(_ids(board.highlighted_ids()) == ["5C", "KC"], "both clubs are marked after a refusal")
	_check(
		stage.balloon.line_text().contains("Clubs were led. Play one of your clubs."),
		"the refusal explains the rule: %s" % stage.balloon.line_text()
	)


func _focus_by_keyboard(board: TableBoard, card_id: String) -> void:
	var order: Array[StringName] = board.hand_card_ids(Hearts.Seat.LEARNER)
	if String(board.focused_card_id()) == "":
		await _key(KEY_LEFT)
	var guard: int = 0
	while String(board.focused_card_id()) != card_id and guard < 8:
		var at: int = order.find(board.focused_card_id())
		var target: int = order.find(StringName(card_id))
		await _key(KEY_RIGHT if target > at else KEY_LEFT)
		guard += 1
	_check(String(board.focused_card_id()) == card_id, "keyboard reaches %s" % card_id)


#endregion

#region Host


func _drive_host(route: String, pointer: bool) -> void:
	var host: HostStory = _open(HOST_PATH, _set_written_trick) as HostStory
	var other: String = "five" if route == "king" else "king"
	for index: int in range(3):
		await _until(func() -> bool: return host.balloon.is_waiting())
		await _pause(0.4)
		_check(host.balloon.speaker_text() == "Aunt Clara", "the host speaks line %d" % (index + 1))
		_check(host.stage == null, "the lesson has not started during host line %d" % (index + 1))
		await _shot("01-intro-%d" % (index + 1))
		var said: String = host.balloon.line_text()
		await _key(KEY_SPACE)
		await _until(func() -> bool: return host.balloon.line_text() != said)
	await _host_lesson(host, route, pointer, 1)
	await _host_lesson(host, other, not pointer, 2)
	_check(host.results.size() == 2, "the host holds one result per lesson")
	_check(host.results[1].cue_ids.size() == 1, "the second lesson has a fresh cue ledger")
	_check(host.results[0] != host.results[1], "each lesson hands back its own result")
	# Leave by pointer.
	var leave: Button = host.find_children("*", "Button", true, false)[1] as Button
	await _click(leave.global_position + leave.size * 0.5)
	await _pause(0.3)
	_check(host.beat == HostStory.Beat.ENDED, "the host story ends when the learner leaves")
	await _shot("05-ended")


func _host_lesson(host: HostStory, route: String, pointer: bool, number: int) -> void:
	await _until(func() -> bool: return host.stage != null)
	_check(host.lessons_started == number, "lesson %d is started by the host" % number)
	var stage: LessonStage = host.stage
	var stage_id: int = stage.get_instance_id()
	var suffix: String = "%d-%s" % [number, route]
	var saved_prefix: String = _prefix
	_prefix = "%s-lesson%s" % [saved_prefix, suffix]
	await _play_lesson(stage, route, pointer, false, true)
	_prefix = saved_prefix
	var result: LessonResult = stage.session.result()
	await _key(KEY_ENTER)
	await _until(func() -> bool: return host.stage == null and host.balloon.is_waiting())
	await _pause(0.4)
	_check(not is_instance_id_valid(stage_id), "the lesson stage is freed")
	_check(
		get_tree().root.find_children("*", "LessonStage", true, false).is_empty(),
		"no lesson node is left in the tree"
	)
	_check(
		host.results.size() == number and host.results[number - 1] == result,
		"the host got the typed result"
	)
	var learner_took: bool = route == "king"
	_check(
		host.closing_recipient() == ("learner" if learner_took else "william"),
		"the closing branch is chosen for %s" % host.closing_recipient()
	)
	var closing: String = host.balloon.line_text()
	var wanted: String = (
		"So the queen came home with you." if learner_took else "William has the queen"
	)
	_check(closing.contains(wanted), "the closing line fits the result: %s" % closing)
	_check(closing.contains("13 points"), "the closing line reads the points from the result")
	print("drive: host lesson %d route=%s closing: %s" % [number, route, closing])
	await _shot("0%d-closing-%s" % [number + 1, "learner" if learner_took else "william"])
	await _key(KEY_SPACE)
	await _until(func() -> bool: return host.is_choice_shown())
	await _pause(0.3)
	if number == 1:
		await _shot("03-choice")
		# The first button has focus: Enter starts the lesson a second time.
		await _key(KEY_ENTER)


#endregion

#endregion

#region Reading the lesson


func _phase(stage: LessonStage) -> LessonObservation.Phase:
	return stage.session.observe().phase


## The key of the line that is on screen and waiting, or an empty name.
func _line(stage: LessonStage) -> StringName:
	if not stage.balloon.is_waiting():
		return &""
	return stage.session.observe().line_key


func _card_point(board: TableBoard, card_id: String) -> Vector2:
	var node: Card = board.card_node(StringName(card_id))
	return node.global_position + Vector2(48.0, 90.0)


## A point three pixels inside the top or bottom edge of a card's rectangle.
func _edge_point(board: TableBoard, card_id: String, top: bool) -> Vector2:
	var node: Card = board.card_node(StringName(card_id))
	return node.global_position + Vector2(48.0, 3.0 if top else TableBoard.CARD_SIZE.y - 3.0)


func _advance(pointer: bool) -> void:
	if pointer:
		await _click(Vector2(640.0, 630.0))
	else:
		await _key(KEY_SPACE)


## Two presses in one frame. Presses with a wait between them are two single
## ones on a slow machine, and the second may then play a card by right.
func _double_press(pointer: bool) -> void:
	if pointer:
		await _move(Vector2(640.0, 630.0))
	for count: int in range(2):
		for pressed: bool in [true, false]:
			if pointer:
				var click: InputEventMouseButton = InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.position = Vector2(640.0, 630.0)
				click.global_position = click.position
				click.pressed = pressed
				Input.parse_input_event(click)
			else:
				var key: InputEventKey = InputEventKey.new()
				key.keycode = KEY_SPACE
				key.physical_keycode = KEY_SPACE
				key.pressed = pressed
				Input.parse_input_event(key)
	await _pause(0.12)

#endregion
