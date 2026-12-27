# SPDX-License-Identifier: MPL-2.0
class_name HandStage
extends Control
## A full hand of Hearts as a scene: a Simple Cards table, a strip of text
## and one [HandSession] between them. Three bots, a pass, thirteen tricks
## and the score, for one hand or a match.
##
## The scene only wires things up. The session owns the rules, the turn
## order and the score. The typed result arrives through
## [signal match_finished], whatever the length.
##
## Commentary is the session's. A line that waits for the learner, a rule
## explained, a bot's reason, a reaction to the score or praise, shows in
## a balloon between the trick and the learner's cards with its speaker
## named, while the session raises the cards it is about. Enter, Space or
## a click goes on.
##
## Keys: R deals the current hand again, S skips the talk until the
## learner's turn, C changes how much the table says, T looks back at the
## last trick, H opens the rules of this match, O the settings,
## F switches the pace, M mutes, V reduces motion and Esc pauses. The table
## asks before it deals a hand again that was begun. A host or the menu
## listens to [signal exit_requested], which the pause leads to.

## The match ended. Emitted once per run of its last hand.
signal match_finished(result: MatchResult)
## The learner asked to leave the table.
signal exit_requested
## At a hosted table: the learner answered the score of the last hand.
signal continue_requested

const KEYS: Array[Key] = [
	KEY_V, KEY_M, KEY_F, KEY_S, KEY_R, KEY_ESCAPE, KEY_C, KEY_T, KEY_H, KEY_A, KEY_O, KEY_N, KEY_G
]
const KEYS_KEYS: Array[Key] = [KEY_QUESTION, KEY_F1]
const BALLOON_SCENE: PackedScene = preload("res://examples/shared/balloon/lesson_balloon.tscn")
## The balloon fills the band between the trick and the learner's cards
## and grows upward from its lower edge when a line needs more room.
const BALLOON_BOX: Rect2 = Rect2(140.0, 478.0, 1000.0, 64.0)

## When false the stage waits for [method begin].
@export var autostart: bool = true
## True when a host story runs the table: the score is answered with
## "Continue" and the stage starts no match of its own after the last.
## Set before the stage enters the tree.
@export var hosted: bool = false

@export var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		if _board != null:
			if value:
				_edge.clear()
			_board.reduced_motion = value
			_hud.reduced_motion = value
			_balloon.reduced_motion = value
			_chat.reduced_motion = value
			_room.set_still(value)
			_update_help()

## What the table shows to help. A host may set a level of its own before
## the stage enters the tree, and the table follows every change.
var aids: TableAids = TableAids.new()
## The settings all games share, while they are open.
var settings_page: TableSettings
## The pause, or the question before a hand is dealt again, while it is up.
var pause_menu: PauseMenu
## What the pause says becomes of the match when the learner leaves. Whoever
## opened the table knows. Empty says nothing.
var leave_note: String = ""

## The choices a new match is made from. The menu hands its own in.
var settings: PlaySettings = PlaySettings.new()

var muted: bool:
	get:
		return _board.sound.muted
	set(value):
		_board.sound.muted = value
		_update_help()

var fast: bool:
	get:
		return _board.fast
	set(value):
		if value:
			_edge.clear()
		_board.fast = value
		_hud.quick = value
		_balloon.fast = value
		settings.fast = value
		_update_help()

var board: HandBoard:
	get:
		return _board

var hud: HandHud:
	get:
		return _hud

var lines: HandLinePresenter:
	get:
		return _lines

## The balloon commentary is shown in.
var talk: LessonBalloon:
	get:
		return _balloon

var trick_panel: TrickPanel:
	get:
		return _trick_panel

## What the others say in passing.
var chat: TableTalk:
	get:
		return _chat

## The rules page while it is open over the table, else null.
var rules_screen: RulesScreen:
	get:
		return _rules

var session: HandSession:
	get:
		return _session

## The result of the last finished match, or null.
var result: MatchResult:
	get:
		return _result

## The setup of the match on the table, or null.
var setup: HandSetup:
	get:
		return _setup

## How many matches this table has begun. "Play again" begins another one and
## dealing a hand again does not.
var match_number: int:
	get:
		return _begins

var _room: TableRoom = TableRoom.new(&"hearts")
var _board: HandBoard
var _hud: HandHud
var _balloon: LessonBalloon
var _trick_panel: TrickPanel
var _chat: TableTalk = TableTalk.new()
var _edge: EdgeLight = EdgeLight.new()
var _rules: RulesScreen
var _table: HandTable
var _lines: HandLinePresenter
var _session: HandSession
var _setup: HandSetup
## The setup a host handed to [method begin], or null for a match made
## from [member settings].
var _host_setup: HandSetup
var _result: MatchResult
var _begins: int = 0
## True once the learner passed or played in the hand on the table.
var _begun: bool = false
## True while a page was opened from the pause and leads back to it.
var _from_pause: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_hud.hosted = hosted
	_table = HandTable.new(_board, _hud, _room)
	_lines = HandLinePresenter.new(_hud, _balloon)
	_session = HandSession.new(_table, _lines)
	_lines.line_shown.connect(_board.react)
	_lines.line_shown.connect(_on_line_shown)
	_lines.dismissed.connect(_on_dismissed)
	_balloon.advance_requested.connect(_board.sound.click)
	_balloon.exempt = _hud.tools.controls()
	_board.table_rebuilt.connect(_update_tools)
	_hud.tools.advice_pressed.connect(show_advice)
	_hud.tools.hint_pressed.connect(_hint)
	_hud.tools.notes_pressed.connect(open_rules.bind(true))
	_hud.tools.pause_pressed.connect(pause)
	_hud.tools.trick_pressed.connect(show_previous_trick)
	_hud.tools.rules_pressed.connect(open_rules)
	_hud.tools.settings_pressed.connect(open_settings)
	_hud.tools.talk_pressed.connect(cycle_commentary)
	_hud.tools.skip_pressed.connect(skip_to_turn)
	_hud.tools.keys_pressed.connect(toggle_keys)
	_trick_panel.closed.connect(_on_overlay_closed)
	_trick_panel.review_requested.connect(open_rules.bind(true))
	_hud.advance_pressed.connect(_board.sound.click)
	_hud.advance_pressed.connect(_on_advance_pressed)
	_hud.menu_pressed.connect(pause)
	_session.finished.connect(_on_session_finished)
	_session.cues_released.connect(_on_cues)
	_session.hand_completed.connect(_on_hand_completed)
	_board.table_rebuilt.connect(_chat.start_hand)
	_board.table_rebuilt.connect(func() -> void: _begun = false)
	_board.pass_finished.connect(func(_token: int) -> void: _begun = true)
	_board.card_played.connect(_on_card_played)
	fast = settings.fast
	aids.changed.connect(_apply_aids)
	_apply_aids()
	if autostart:
		begin()


func _exit_tree() -> void:
	if _session != null:
		_remember_lessons()
		_session.close()


## Starts a match. With no setup, one is made from [member settings]. When
## the report is not ok nothing was dealt, and a closed session starts
## nothing.
##
## The table describes the match it was given: the rules line and the facts
## are written from the setup and the rules snapshot the session accepted,
## not from [member settings]. "Play again" starts the same kind of match.
## A host's setup is played again as it is, so the same seed or deal comes
## back. A match made from the settings is made from them again: a typed
## seed deals the same hand and an empty one draws a new seed.
func begin(hand_setup: HandSetup = null) -> SetupReport:
	var chosen: HandSetup = hand_setup if hand_setup != null else settings.make_setup()
	var check: SetupReport = chosen.validate()
	if not check.is_ok():
		push_error("HandStage: the setup is not valid: %s" % str(check.issues))
		return check
	if is_closed():
		return check
	# Nothing of the match before stays up: not its last trick, not its rules.
	close_overlay()
	_begins += 1
	_confetti_off()
	var mine: int = _begins
	_setup = chosen
	_host_setup = hand_setup
	_result = null
	# Written before the first card is shown, then again from the snapshot
	# the session itself accepted.
	_show_setup(chosen, check.rules)
	var report: SetupReport = _session.start(chosen)
	# A listener to a hook may have begun another match meanwhile.
	if mine == _begins and report.is_ok():
		_show_setup(chosen, report.rules)
		_update_tools()
	return report


## Goes on with a match a host stored between two hands. What follows it is
## a match from [member settings] again, not the stored one once more.
func resume(mark: HandBoundary) -> SetupReport:
	var report: SetupReport = begin(HandSetup.resuming(mark))
	_host_setup = null
	return report


## True once the session was closed. The stage then starts nothing more.
func is_closed() -> bool:
	return _session.observe().phase == HandObservation.Phase.CLOSED


## Deals the current hand again from its recorded deal.
func restart() -> void:
	close_overlay()
	_result = null
	_session.restart()


## Esc: the table stands still and asks what the learner wants. A match that
## is over has nothing to lose and is left at once.
func pause() -> void:
	if is_overlay_open():
		return
	if _result != null or is_closed():
		exit_requested.emit()
	else:
		_show_menu(
			PauseMenu.for_pause(
				leave_note,
				(
					aids.shows(TableAids.ADVICE)
					and (
						session.observe().phase
						in [HandObservation.Phase.PASS_INPUT, HandObservation.Phase.LEARNER_INPUT]
					)
				)
			)
		)


## R: deals the hand again at once while nothing of the learner's is lost
## by it, and asks first when something is.
func ask_restart() -> void:
	if is_overlay_open():
		return
	if _begun and _result == null and not is_closed():
		_show_menu(PauseMenu.for_restart())
	else:
		restart()


func _show_menu(menu: PauseMenu) -> void:
	pause_menu = menu
	pause_menu.z_index = 400
	pause_menu.chosen.connect(_on_pause_chosen)
	_cover(true)
	_freeze(true)
	add_child(pause_menu)


func _on_pause_chosen(choice: StringName) -> void:
	close_overlay()
	match choice:
		PauseMenu.SETTINGS:
			_from_pause = true
			open_settings()
		PauseMenu.HINT:
			_hint()
		PauseMenu.RULES, PauseMenu.NOTES:
			_from_pause = true
			open_rules(choice == PauseMenu.NOTES)
		PauseMenu.AGAIN:
			restart()
		PauseMenu.LEAVE:
			exit_requested.emit()


## Stops every card, line and count where it is, or lets them go on. The
## session waits for the table, so the whole hand stands still.
func _freeze(on: bool) -> void:
	for part: Node in [_board, _hud, _balloon, _chat]:
		part.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func _on_card_played(_card_id: StringName, seat: Hearts.Seat) -> void:
	_begun = _begun or Hearts.is_learner(seat)


## Hurries to the learner's turn: the bots' cards and the sweeps happen at
## once and the session plans no commentary until the learner must act or
## the score is up. As the session defines it, a line already on screen
## still waits for its advance, and nothing skipped counts as taught.
##
## The table hurries exactly as long as the session keeps quiet: from a
## request the session took, made at any moment, the learner's own turn
## and the choice of a pass included, until the learner is next asked to
## act. At the score the session takes no skip, and the table hurries
## nothing.
func skip_to_turn() -> void:
	if is_overlay_open():
		return
	_balloon.reset_transition()
	if _session.skip_to_learner():
		_board.skipping = true


## How much the table says now.
func commentary() -> Commentary.Level:
	return _session.commentary()


## Changes how much the table says, from the next line on. The line on
## screen still waits. Nothing else changes: not a card, not a score, not
## the rules page. A match made from [member settings] keeps the level
## for the next one.
func set_commentary(level: Commentary.Level) -> void:
	_session.set_commentary(level)
	if _host_setup == null:
		settings.commentary = _session.commentary()
	_update_tools()


## Off, rules only, full, and round again.
func cycle_commentary() -> void:
	if is_overlay_open():
		return
	var levels: Array[Commentary.Level] = Commentary.levels()
	_board.sound.click()
	set_commentary(levels[(levels.find(commentary()) + 1) % levels.size()])


## Emily’s advice for the turn, with the cards it is about lit. The
## learner still chooses. Nothing happens when it is not their turn.
func show_advice() -> void:
	if is_overlay_open() or is_closed() or not aids.shows(TableAids.ADVICE):
		return
	var advice: HandAdvice = _session.advise()
	if advice == null:
		return
	session.journal.assisted = true
	var ids: Array[StringName] = []
	for card: PlayingCard in advice.cards:
		ids.append(card.id)
	_board.sound.click()
	_board.set_highlights(ids)
	# In the strip and not in a balloon over it: the reason a card is refused
	# is shown there too and must stay readable.
	_hud.set_line("%s’s advice: %s" % [CastNames.of(&"emily"), _as_advice(advice.text)])


func _hint() -> void:
	if is_closed() or not aids.shows(TableAids.ADVICE):
		return
	var seen: HandObservation = session.observe()
	var passing: bool = seen.phase == HandObservation.Phase.PASS_INPUT
	if not passing and seen.phase != HandObservation.Phase.LEARNER_INPUT:
		return
	var book: TableJournal = session.journal
	if book.hint_level >= 2:
		show_advice()
		return
	var hints: Array[String] = [
		"Who is taking this trick?",
		"If points threaten, duck when you can. Otherwise spend a dangerous high card safely."
	]
	if passing:
		hints = [
			"Count your spades.",
			"Guard high spades with low ones. Passing a short suit can give you a void."
		]
	elif seen.trick.is_empty():
		hints = [
			"Which suit is safe to lead?",
			"A low lead can hand control to another seat. Check for known voids."
		]
	book.assisted = true
	var next: String = "G · More" if book.hint_level == 0 else "G · Advice"
	_hud.set_line(hints[book.hint_level] + "   " + next)
	book.hint_level += 1


## A reason says what the learner does. Advice asks for it: "You play the
## seven" becomes "Play the seven".
static func _as_advice(reason: String) -> String:
	for verb: String in ["play", "lead", "pass", "discard", "risk"]:
		var start: String = "You %s " % verb
		if reason.begins_with(start):
			return verb.capitalize() + " " + reason.trim_prefix(start)
	return reason


## Shows the last finished trick of the hand in play, or every trick of a
## hand that is scored. Reading it asks nothing of the session, and closing
## it gives the keyboard back to whatever waits for the learner then.
func show_previous_trick() -> void:
	if is_overlay_open() or is_closed():
		return
	var views: Array[TrickView] = _session.tricks_to_review()
	if views.is_empty():
		return
	_cover(true)
	_trick_panel.open_all(views)
	_open_edge(_trick_panel.box())


## Opens the rules of the match in play over the table.
func open_rules(notes: bool = false) -> void:
	if is_overlay_open() or is_closed() or _setup == null:
		return
	_rules = RulesScreen.new()
	_rules.name = "RulesScreen"
	_rules.entries = _session.rules_reference()
	_rules.subtitle = "The rules of the match on the table. Up and Down choose a rule."
	if notes:
		_rules.heading_text = "Notebook"
		_rules.entries = session.journal.pages(session.journal.history.size() == 13)
		_rules.subtitle = "Public tricks and voids. Review the turning point after the hand."
	_rules.z_index = 400
	_rules.back_requested.connect(_close_page)
	_cover(true)
	add_child(_rules)
	_open_edge(Rect2(32, 0, 1216, 54))


## The settings all games share, over the table.
func open_settings() -> void:
	if is_overlay_open() or is_closed():
		return
	settings_page = TableSettings.new()
	settings_page.aids = aids
	settings_page.muted = muted
	settings_page.reduced_motion = reduced_motion
	settings_page.fast = fast
	settings_page.back_text = "Back to the table (Esc)"
	settings_page.z_index = 400
	settings_page.switched.connect(_take_switches)
	settings_page.back_requested.connect(_close_page)
	_cover(true)
	add_child(settings_page)
	_open_edge(Rect2(32, 0, 1216, 54))


func _take_switches() -> void:
	muted = settings_page.muted
	reduced_motion = settings_page.reduced_motion
	fast = settings_page.fast


## Shows what the aids ask for now, in the middle of a turn too.
func _apply_aids() -> void:
	_board.dims_cards = aids.shows(TableAids.DIMMING)
	_board.preview_pass = aids.shows(TableAids.REMINDERS)
	_hud.reminders = aids.shows(TableAids.REMINDERS)
	_hud.tools.follow(aids)


## The list of keys, and the buttons with it where they fold into one.
func toggle_keys() -> void:
	_hud.keys.toggle()
	_hud.tools.unfold(_hud.keys.visible)


func _open_edge(box: Rect2) -> void:
	if _from_pause:
		_freeze(true)
		return
	_board.sound.click()
	if not reduced_motion and not fast:
		_edge.flash([box], 0.25)


## True while the last trick, the rules or the settings cover the table.
func is_overlay_open() -> bool:
	return _rules != null or settings_page != null or pause_menu != null or _trick_panel.is_open()


## Closes the rules or the settings and goes back to where they were opened.
func _close_page() -> void:
	var paused: bool = _from_pause
	close_overlay()
	if paused:
		pause()


## Takes down whatever covers the table and gives the input back.
func close_overlay() -> void:
	if _trick_panel.is_open():
		_trick_panel.close()
	var screen: Control = _rules
	if screen == null:
		screen = settings_page
	if screen == null:
		screen = pause_menu
	if screen == null:
		return
	_rules = null
	settings_page = null
	pause_menu = null
	_from_pause = false
	_freeze(false)
	remove_child(screen)
	screen.queue_free()
	_on_overlay_closed()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if pause_menu != null and PauseMenu.LET_THROUGH.has(key.keycode):
		pass
	elif is_overlay_open():
		# The panel over the table has the keyboard. Esc and its own key
		# close it. No other key reaches the table under it.
		get_viewport().set_input_as_handled()
		if key.keycode in [KEY_ESCAPE, KEY_T, KEY_H, KEY_N]:
			_close_page()
		return
	if key.keycode in KEYS_KEYS or key.unicode == 63:
		get_viewport().set_input_as_handled()
		toggle_keys()
		return
	if not KEYS.has(key.keycode):
		return
	# Handled first: leaving the table frees it, viewport and all.
	get_viewport().set_input_as_handled()
	match key.keycode:
		KEY_C:
			cycle_commentary()
		KEY_A:
			show_advice()
		KEY_N:
			open_rules(true)
		KEY_G:
			_hint()
		KEY_T:
			show_previous_trick()
		KEY_H:
			open_rules()
		KEY_O:
			open_settings()
		KEY_V:
			reduced_motion = not reduced_motion
		KEY_M:
			muted = not muted
		KEY_F:
			fast = not fast
		KEY_S:
			skip_to_turn()
		KEY_R:
			ask_restart()
		KEY_ESCAPE:
			pause()


## A closed session leaves the table as it stood, with nothing running and
## nothing to press: no score button can start a match on it.
func _on_dismissed() -> void:
	if is_closed():
		close_overlay()
		_board.cancel_motion()
		_room.set_still(true)
		_chat.hush()
		_hud.hide_scores()
		_hud.tools.shut()


func _on_overlay_closed() -> void:
	_edge.clear()
	_cover(false)


## While the last trick or the rules page is up, nothing under it takes a
## key, a click or keyboard focus, whatever the session does meanwhile:
## not a card, not the pass button, not the score, not a waiting line.
## When the cover goes, whichever of them is waiting has the keyboard.
func _cover(on: bool) -> void:
	_balloon.paused = on
	_board.covered = on
	_hud.covered = on


func _on_line_shown(_step_id: int, line: LessonLine) -> void:
	_chat.give_way_to(line.speaker)
	if _hud.is_score_shown():
		var talks: bool = _session.commentary() != Commentary.Level.OFF
		_hud.look_back = Hindsight.find(_session.tricks_to_review()) if talks else null
	_update_tools()


func _update_tools() -> void:
	if is_closed():
		_hud.tools.shut()
		return
	_hud.tools.update(
		PlaySettings.COMMENTARY_TEXTS[_session.commentary()].to_lower(),
		_session.tricks_to_review().size()
	)


func _on_cues(beat: CueBeat) -> void:
	if _session.commentary() == Commentary.Level.FULL:
		_chat.hear(beat)


func _on_hand_completed(_mark: HandBoundary) -> void:
	_remember_lessons()


## What this match explained is not explained again in the next one the
## learner starts. A host keeps that for itself.
func _remember_lessons() -> void:
	if _host_setup != null:
		return
	for concept: StringName in _session.introduced_concepts():
		if not settings.introduced.has(concept):
			settings.introduced.append(concept)


func _confetti_off() -> void:
	for old: Node in find_children("Confetti*", "Confetti", false, false):
		old.queue_free()


func _on_session_finished(match_result: MatchResult) -> void:
	_result = match_result
	if match_result.winners.has(Hearts.Seat.LEARNER) and not reduced_motion:
		var shower: Confetti = Confetti.new(Rect2(0.0, 0.0, 1280.0, 640.0))
		shower.z_index = 190
		add_child(shower)
	match_finished.emit(match_result)


## The score of the last hand is answered by a new match of the same kind.
## Earlier hands are answered by the session dealing the next one.
func _on_advance_pressed() -> void:
	if _result == null or is_closed():
		return
	if hosted:
		continue_requested.emit()
	else:
		begin(_host_setup)


func _show_setup(shown: HandSetup, rules: HeartsRulesSnapshot) -> void:
	_hud.show_setup(shown, rules, PlaySettings.snapshot_line(rules, settings.catalog))


func _update_help() -> void:
	_hud.set_help(muted, reduced_motion, fast)


func _build() -> void:
	_room.seat(CastNames.of(&"james"), Vector2(240.0, 206.0), 2.7)
	_room.seat(CastNames.of(&"william"), Vector2(640.0, 140.0), 2.4)
	_room.seat(CastNames.of(&"emily"), Vector2(1040.0, 206.0), 2.7)
	add_child(_room)
	_board = HandBoard.new()
	_board.name = "HandBoard"
	add_child(_board)
	_hud = HandHud.new()
	_hud.name = "HandHud"
	add_child(_hud)
	_balloon = BALLOON_SCENE.instantiate() as LessonBalloon
	_balloon.name = "TalkBalloon"
	_balloon.compact = true
	_balloon.z_index = 150
	add_child(_balloon)
	_balloon.place(BALLOON_BOX)
	_trick_panel = TrickPanel.new()
	_trick_panel.name = "TrickPanel"
	add_child(_trick_panel)
	_chat.z_index = 140
	add_child(_chat)
	_edge.z_index = 410
	add_child(_edge)
	_room.set_still(reduced_motion)
	_board.reduced_motion = reduced_motion
	_hud.reduced_motion = reduced_motion
	_balloon.reduced_motion = reduced_motion
	_chat.reduced_motion = reduced_motion
