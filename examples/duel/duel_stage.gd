# SPDX-License-Identifier: MPL-2.0
@abstract class_name DuelStage
extends Control
## The table for a two-player game: everything Cassino, Cribbage and Gin
## Rummy have in common on screen.
##
## The stage pulls. Each frame it either waits for a pause to run out, for
## the learner to dismiss a line or for the learner's move, or it takes the
## next [DuelBeat] from the [DuelSession] and shows it. Nothing awaits, so
## closing the table, dealing again or opening the rules at any moment
## leaves nothing behind.
##
## A game's own stage says where the cards of a [DuelView] belong
## ([method _spots]), what the learner can do ([method _begin_turn]) and
## what an event looks like beyond the cards ([method _show]).

## A public reaction key for the host, released with its event.
signal public_moment(key: StringName)
## The learner wants to leave the table.
signal exit_requested
## The match is over and counted. Sent once.
signal match_finished(result: DuelResult)
## A deal is about to start: a good moment for a host to store the match.
signal deal_started
## A deal is counted and the match goes on: the next good moment.
signal deal_counted
## At a [member hosted] table the learner is done with the deal or the match
## and the host goes on from here. It may free the table at once.
signal continue_requested

const HAND_TOP: float = 562.0
const HAND_LEFT: float = 236.0
const HAND_RIGHT: float = 962.0
const PLATE_TOP: float = 58.0
## The middle of the other hand: backs held up close together, or faces at
## a face-up table.
const OTHER_AT: Vector2 = Vector2(491.0, 163.0)
const OTHER_SCALE: float = 0.5
const OTHER_STEP: float = 21.0
const OPEN_SCALE: float = 0.62
const OPEN_STEP: float = 38.0
const SITTER_AT: Vector2 = Vector2(491.0, 100.0)
## The rest of the pack, on the dealer's side of the table.
const PACK_AT: Array[Vector2] = [Vector2(40.0, 486.0), Vector2(690.0, 128.0)]
const PACK_KEY: StringName = &"pack"
## The longer a hand is dealt, the longer the learner waits for it.
const DEAL_STEP: float = 0.055
## How strongly the learner's hand is bent.
const HAND_ARC: float = 2400.0
const RAISE: float = 20.0
const MIDDLE: Rect2 = Rect2(20.0, 194.0, 942.0, 276.0)
const SIDE: Rect2 = Rect2(982.0, 166.0, 278.0, 376.0)
const BAND: Rect2 = Rect2(110.0, 462.0, 762.0, 78.0)
const BUBBLE: Rect2 = Rect2(668.0, 62.0, 592.0, 58.0)
const ACTIONS: Rect2 = Rect2(982.0, 552.0, 278.0, 150.0)
const MOVE_SECONDS: float = 0.34

## Set these before the stage enters the tree.
var setup: DuelSetup
var muted: bool = false
var reduced_motion: bool = false
var fast: bool = false
## What the table shows to help. A host may set a level of its own, and the
## table follows every change.
var aids: TableAids = TableAids.new()
## True when a story opened this table. After a deal and after the match the
## one way on is the story's: see [signal continue_requested].
var hosted: bool = false
## What the pause says becomes of the match when the learner leaves. The
## host of the table knows. Empty says nothing.
var leave_note: Callable

var session: DuelSession
var field: DuelField = DuelField.new()
var fx: TableFx = TableFx.new()
var sound: TableSound = TableSound.new()
var journal: DuelJournal
var balloon: LessonBalloon = LessonBalloon.new()
var bubble: LessonBalloon = LessonBalloon.new()
var plates: Array[DuelPlate] = []
var room: TableRoom
## The rules, the settings and the pause, whichever is over the table.
var covers: DuelCovers = DuelCovers.new(self)
var result_panel: DuelResultPanel
## True once the learner has made a move in the deal on the table.
var is_begun: bool = false
## What a host adds to the end of a match while it hears of it.
var remark: String = ""

## The view on screen.
var _view: DuelView
var _chosen: PlayingCard
var _acting: bool = false
var _hold: float = 0.0
var _steps: Array[Step] = []
var _marked: Array[PlayingCard] = []
var _reported: bool = false
var _dealing: bool = false
## True while a count is still being gone through: the new score is not
## shown before the end of it.
var _scores_wait: bool = false
var _title: Label
var _tools: HBoxContainer
var _switches: Label
## True while the buttons that fold into one are out.
var _unfolded: bool = false
var _tool_buttons: Dictionary[StringName, Button] = {}
var _story: Label
var _prompt: Label
var _action_box: VBoxContainer
var _actions: Array[Button] = []
var _action_keys: Array[StringName] = []
var _words: DuelCharacterLines
var _bubble_left: float = 0.0
var _talk_ticket: int = 0


## Something the stage does after a pause of its own: a count gone through
## card by card.
class Step:
	extends RefCounted
	var action: Callable
	var seconds: float

	func _init(what: Callable, how_long: float) -> void:
		action = what
		seconds = how_long


#region What a game's own stage supplies

## Where every card on the table belongs.
@abstract func _spots() -> Array[DuelSpot]

## The learner may move: say so and offer what there is.
@abstract func _begin_turn() -> void

## The learner pressed a card that is enabled.
@abstract func _on_card(card: PlayingCard) -> void

## The learner pressed one of the buttons beside the hand.
@abstract func _on_action(key: StringName) -> void


## Builds what only this game has on its table.
func _build_table() -> void:
	pass


## Shows an event beyond moving the cards. Returns how long to look at it.
func _show(_event: DuelEvent) -> float:
	return 0.9


## Brings the panels at the side up to date with the view.
func _refresh_side() -> void:
	pass


#endregion


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words = DuelCharacterLines.new()
	_build()
	sound.muted = muted
	add_child(sound)
	start()
	aids.changed.connect(_apply_aids)


## Starts the match of [member setup], or starts it over.
func start() -> void:
	journal = DuelJournal.new(Duel.GAME_KEYS[setup.rules.game])
	session = DuelSession.new(setup)
	_reported = false
	_reset()
	_refresh_tools()


#region The clock


func _process(delta: float) -> void:
	if _bubble_left > 0.0:
		_bubble_left -= delta
		if _bubble_left <= 0.0:
			bubble.clear()
	# A line that waits covers the band, and nothing shows through it. The
	# panel at the end would cut the words in half and says them itself.
	_story.visible = not balloon.is_waiting() and result_panel == null
	_prompt.visible = _story.visible
	if session == null or is_paused():
		return
	if _hold > 0.0:
		_hold -= delta * (2.6 if fast else 1.0)
		return
	if balloon.is_waiting() or _acting or result_panel != null:
		return
	if not _steps.is_empty():
		var step: Step = _steps.pop_front()
		_hold = step.seconds
		step.action.call()
		return
	_pull()


func _pull() -> void:
	var beat: DuelBeat = session.next()
	if beat == null:
		_settle()
	elif beat.event != null:
		_show_event(beat.event)
	else:
		_show_line(beat.line)


## True while something over the table takes the input.
func is_paused() -> bool:
	return covers.is_up()


## True when the table waits for the learner: to move, to read on or to
## go on after a deal.
func is_waiting() -> bool:
	return _acting or balloon.is_waiting() or result_panel != null


## True when the learner may choose cards now.
func is_choosing() -> bool:
	return _acting and session.is_learners_turn()


func _show_event(event: DuelEvent) -> void:
	_view = event.view if event.view != null else session.view()
	_marked = []
	_chosen = null
	if event.kind == &"deal":
		journal = DuelJournal.new(Duel.GAME_KEYS[setup.rules.game])
		field.clear()
		room.calm_down()
		deal_started.emit()
	journal.record(event)
	var cue: StringName = DuelReactions.key_for(event)
	if cue != &"":
		public_moment.emit(cue)
	_tell(event.text)
	_dealing = event.kind == &"deal" or event.kind == &"new_cards"
	_hold = _show(event)
	_dealing = false
	_feel(event, cue)
	_update_plates()
	_refresh_side()


## The other side shows how it takes a good or a bad moment. Everything it
## answers to lies open on the table.
func _feel(event: DuelEvent, cue: StringName) -> void:
	if cue == &"empty_hand_self":
		room.set_mood(setup.name_of_opponent(), CharacterArt.Mood.RUEFUL)
		return
	var peg: CribbageView = event.view as CribbageView
	var full: bool = event.kind == &"peg" and peg != null and peg.count == CribbagePeg.LIMIT
	var milestone: bool = full or (cue != &"" and event.kind != &"match_over")
	if not milestone and event.points < 5:
		return
	if milestone and not reduced_motion:
		plates[event.side].shine(0.42 if fast else 0.85)
	room.set_mood(
		setup.name_of_opponent(),
		CharacterArt.Mood.PLEASED if event.side == Duel.Seat.OPPONENT else CharacterArt.Mood.RUEFUL
	)


func _settle() -> void:
	_view = session.view()
	if session.is_match_over():
		_finish()
		return
	_acting = true
	_update_plates()
	_refresh_side()
	if session.is_deal_over():
		_offer_next_deal()
	else:
		_begin_turn()
	_redraw()
	focus_something()


## Whether the end of the match was reported.
func is_reported() -> bool:
	return _reported


func _offer_next_deal() -> void:
	journal.finish(_view)
	deal_counted.emit()
	_ask("")
	_offer(&"next", "Continue" if hosted else "Next deal")


## What a game has to say about how its match ended, beyond the score.
func _closing(_result: DuelResult) -> String:
	return ""


func _finish() -> void:
	_redraw()
	var result: DuelResult = session.result()
	if not _reported:
		_reported = true
		journal.finish(_view)
		remark = ""
		match_finished.emit(result)
	result_panel = DuelResultPanel.new()
	result_panel.result = result
	result_panel.remark = remark
	result_panel.closing = _closing(result)
	result_panel.hosted = hosted
	result_panel.figures = journal.measures
	result_panel.review_requested.connect(covers.open_rules.bind(true))
	result_panel.again_pressed.connect(play_again)
	result_panel.leave_pressed.connect(exit_requested.emit)
	result_panel.continue_pressed.connect(continue_requested.emit)
	add_child(result_panel)
	var won: bool = result.learner_won()
	room.set_mood(
		setup.name_of_opponent(), CharacterArt.Mood.RUEFUL if won else CharacterArt.Mood.PLEASED
	)
	if won and not reduced_motion:
		var shower: Confetti = Confetti.new(Rect2(20.0, 40.0, 942.0, 560.0))
		shower.z_index = 4
		add_child(shower)
	sound.play(TableSound.QUEEN if won else TableSound.FAN, -10.0, 1.25 if won else 0.8)


## Another match under the same rules with new cards.
func play_again() -> void:
	setup.mark = null
	setup.seed_value = randi_range(1, 999999999)
	setup.introduced = session.introduced.duplicate()
	setup.commentary = session.commentary
	start()


## The deal in play once more from its first card.
func deal_again() -> void:
	if session.is_match_over() or is_paused():
		return
	_reset()
	session.deal_again()


func _reset() -> void:
	for plate: DuelPlate in plates:
		plate.shine(0.0)
	if result_panel != null:
		remove_child(result_panel)
		result_panel.queue_free()
		result_panel = null
	_steps.clear()
	_scores_wait = false
	is_begun = false
	_hold = 0.0
	_acting = false
	_chosen = null
	_marked = []
	_view = session.view()
	_talk_ticket += 1
	_bubble_left = 0.0
	balloon.clear()
	bubble.clear()
	fx.clear()
	field.clear()
	_clear_actions()
	_tell("")
	_ask("")
	_update_plates()
	_refresh_side()


#endregion

#region Lines


func _show_line(line: DuelLine) -> void:
	match line.kind:
		DuelLine.Kind.LESSON, DuelLine.Kind.VERDICT:
			_marked = line.cards.duplicate()
			if line.is_praise:
				if not reduced_motion:
					fx.praise(plates[Duel.Seat.LEARNER].heart())
				sound.play(TableSound.TICK, -14.0, 1.6)
			_redraw()
			balloon.show_text(line.speaker, line.text, "", "", true)
		DuelLine.Kind.REASON:
			_marked = line.cards.duplicate()
			_say(line.speaker, line.text)
			_hold = 0.5
		DuelLine.Kind.REACTION:
			_react(line)


## Something said in passing beside the other side's plate.
func _say(speaker: String, text: String) -> void:
	if text.is_empty():
		return
	bubble.show_text(speaker, text, "", "", false)
	_bubble_left = 2.6 + text.length() * 0.045


func _react(line: DuelLine) -> void:
	_talk_ticket += 1
	var ticket: int = _talk_ticket
	var words: String = await _words.resolve(line.key, line.character, setup.seed_value)
	if ticket == _talk_ticket and is_inside_tree():
		_say(line.speaker, words)


## What Emily would do here, with her reason, once.
func advise(progressive: bool = false) -> void:
	if progressive:
		_hint()
		return
	if not is_choosing() or is_paused() or not aids.shows(TableAids.ADVICE):
		return
	var choice: DuelChoice = session.advise()
	if choice == null:
		return
	journal.assisted = true
	_marked = choice.move.cards.duplicate()
	if choice.move.card != null:
		_marked.append(choice.move.card)
	_redraw()
	# "It" is the move: a number for a count needs no reason.
	balloon.show_text("Table", "%s %s" % [DuelKit.advice_text(choice), choice.why], "", "", true)


#endregion

#region What the game stages use


## The line about what happened.
func _tell(text: String) -> void:
	_story.text = text


## The line about what the learner can do.
func _ask(text: String) -> void:
	_prompt.text = text


func _offer(key: StringName, text: String, enabled: bool = true) -> Button:
	var made: Button = ExampleStyle.button("%d   %s" % [_actions.size() + 1, text], 18)
	made.name = "Action%d" % (_actions.size() + 1)
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.disabled = not enabled
	var off: StyleBoxFlat = made.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	off.bg_color = Color(0.12, 0.16, 0.19, 0.6)
	off.border_color = Color(TableSkin.worn().panel_border, 0.3)
	made.add_theme_stylebox_override("disabled", off)
	made.add_theme_color_override("font_disabled_color", Color(TableSkin.worn().text_muted, 0.7))
	made.pressed.connect(press_action.bind(key))
	_action_box.add_child(made)
	_actions.append(made)
	_action_keys.append(key)
	return made


## Presses an action, as its button does.
func press_action(key: StringName) -> void:
	if not _acting or balloon.is_waiting() or is_paused():
		return
	if key == &"next" and hosted:
		continue_requested.emit()
		return
	if key == &"next":
		_acting = false
		_clear_actions()
		is_begun = false
		session.deal_next()
		return
	_on_action(key)


func action_button(key: StringName) -> Button:
	var index: int = _action_keys.find(key)
	return _actions[index] if index >= 0 else null


func _clear_actions() -> void:
	for made: Button in _actions:
		_action_box.remove_child(made)
		made.queue_free()
	_actions.clear()
	_action_keys.clear()


## Makes the learner's move, or says why it may not be made.
func _play(move: DuelMove) -> bool:
	var before: DuelView = session.view_for_stand_in()
	var answer: DuelCheck = session.offer(move)
	if not answer.allowed:
		_refuse(answer, move.card)
		return false
	var coach: DuelStrategy = DuelKit.strategy(setup.rules.game, Duel.Character.EMILY)
	journal.decision(before, move, coach.choose(before))
	is_begun = true
	_acting = false
	_chosen = null
	_marked = []
	_clear_actions()
	_ask("")
	return true


func _refuse(answer: DuelCheck, asked: PlayingCard = null) -> void:
	_tell(answer.text)
	sound.play(TableSound.REFUSE, -12.0)
	var shaken: Array[PlayingCard] = answer.cards.duplicate()
	if asked != null and not shaken.has(asked):
		shaken.append(asked)
	for card: PlayingCard in shaken:
		var made: DuelCard = field.card_node(card)
		if made != null and not reduced_motion:
			made.face.refusal = 0.4


## Adds something to do once the pause now running is over.
func _then(what: Callable, seconds: float) -> void:
	_steps.append(Step.new(what, seconds))


func _redraw(seconds: float = MOVE_SECONDS) -> void:
	if _view == null:
		return
	var spots: Array[DuelSpot] = _spots()
	for spot: DuelSpot in spots:
		if spot.card != null and _marked.has(spot.card):
			spot.lit = true
	var pace: float = 0.5 if fast else 1.0
	_deal_out(spots, pace)
	field.still = reduced_motion
	field.arrange(spots, seconds * pace)


## Every new card comes off the pack. A deal goes around: a card to the
## side that did not deal, a card to the dealer, and the table last.
func _deal_out(spots: Array[DuelSpot], pace: float) -> void:
	var pack: Vector2 = _pack_at()
	var turns: Array[int] = [0, 0]
	for spot: DuelSpot in spots:
		spot.from = pack
		spot.from_scale = _pack_scale()
		if not _dealing:
			continue
		var side: int = _side_of(spot)
		if side < 0:
			var dealt: int = _view.hand.size() + _view.other_count
			spot.delay = (dealt + turns[0] + turns[1]) * DEAL_STEP * pace * 0.5
			continue
		spot.delay = (turns[side] * 2 + (1 if side == _view.dealer else 0)) * DEAL_STEP * pace
		turns[side] += 1


## The hand a spot belongs to, or -1 for the middle of the table.
func _side_of(spot: DuelSpot) -> int:
	if String(spot.key).begins_with("other ") or _view.shown.has(spot.card):
		return Duel.Seat.OPPONENT
	return Duel.Seat.LEARNER if _view.hand.has(spot.card) else -1


## How long a deal takes to come round, before the last card has landed.
func _deal_seconds() -> float:
	return (_view.hand.size() + _view.other_count + 4) * DEAL_STEP


## Where new cards come from.
func _pack_at() -> Vector2:
	return PACK_AT[_view.dealer]


func _pack_scale() -> float:
	return OTHER_SCALE


## The pack as a small pile of backs beside whoever dealt.
func _pack_spots(cards_left: int) -> Array[DuelSpot]:
	var spots: Array[DuelSpot] = []
	for index: int in range(mini(3, cards_left)):
		var lies: DuelSpot = DuelSpot.back(
			"%s %d" % [PACK_KEY, index], _pack_at() + Vector2(-2.0, -2.0) * index, _pack_scale()
		)
		lies.note = "the pack"
		spots.append(lies)
	return spots


## The spots of the learner's hand, centered in its room.
func _hand_spots(cards: Array[PlayingCard], raised: Array[PlayingCard]) -> Array[DuelSpot]:
	var spots: Array[DuelSpot] = []
	var wide: float = HAND_RIGHT - HAND_LEFT - DuelCard.SIZE.x
	var step: float = minf(106.0, wide / maxf(1.0, cards.size() - 1.0))
	var left: float = HAND_LEFT + (wide - step * (cards.size() - 1)) * 0.5
	for index: int in range(cards.size()):
		var aside: float = step * (index - (cards.size() - 1) * 0.5)
		var spot: DuelSpot = DuelSpot.of(cards[index], Vector2(left + step * index, HAND_TOP))
		spot.turn = aside / HAND_ARC
		spot.at.y += aside * aside / (2.0 * HAND_ARC)
		spot.enabled = is_choosing()
		if raised.has(cards[index]):
			spot.at += Vector2(sin(spot.turn), -cos(spot.turn)) * RAISE
			spot.note = "chosen"
		spots.append(spot)
	return spots


## The other hand: a fan of backs, or faces at a face-up table.
func _other_spots() -> Array[DuelSpot]:
	var spots: Array[DuelSpot] = []
	for index: int in range(_view.other_count):
		var open: bool = index < _view.shown.size()
		var scaled: float = OPEN_SCALE if open else OTHER_SCALE
		var aside: float = index - (_view.other_count - 1) * 0.5
		aside *= OPEN_STEP if open else OTHER_STEP
		var at: Vector2 = OTHER_AT + Vector2(aside, 0.0) - DuelCard.SIZE * 0.5 * scaled
		if open:
			spots.append(DuelSpot.of(_view.shown[index], at, scaled))
			continue
		var held: DuelSpot = DuelSpot.back("other %d" % index, at, scaled)
		# Held toward the other side, so the fan opens away from the learner.
		held.turn = -aside / 420.0
		held.at.y -= aside * aside / 840.0
		spots.append(held)
	return spots


## "+4" and sparks at a side's plate.
func _score_fx(side: Duel.Seat, points: int) -> void:
	if points <= 0:
		return
	fx.count(plates[side].heart() + Vector2(130.0, 0.0), points)
	if points >= 8 and not reduced_motion:
		fx.burst(plates[side].heart())


#endregion

#region What tests and scripted runs read


func story_text() -> String:
	return _story.text


func prompt_text() -> String:
	return _prompt.text


func action_texts() -> Array[String]:
	var found: Array[String] = []
	for made: Button in _actions:
		found.append(made.text)
	return found


#endregion

#region Tools and keys


## The rules of this match, over the table.
func open_rules() -> void:
	covers.open_rules()


## Shows what the aids ask for now, in the middle of a turn too.
func _apply_aids() -> void:
	_refresh_tools()
	_refresh_side()
	_redraw()


## Opens or folds the buttons along the top where they are folded into one.
func _toggle_tools() -> void:
	_unfolded = not _unfolded
	_refresh_tools()


func cycle_talk() -> void:
	var levels: Array[Commentary.Level] = Commentary.levels()
	var index: int = levels.find(session.commentary)
	session.commentary = levels[(index + 1) % levels.size()]
	_refresh_tools()


func set_fast(value: bool) -> void:
	fast = value
	balloon.fast = value
	fx.fast = value
	_refresh_tools()


func set_muted(value: bool) -> void:
	muted = value
	sound.muted = value


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	balloon.reduced_motion = value
	bubble.reduced_motion = value
	fx.still = value
	if room != null:
		room.set_still(value)
	if value:
		for plate: DuelPlate in plates:
			plate.shine(0.0)
		field.land()
		fx.clear()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var handled: bool = true
	if key.keycode == KEY_ESCAPE:
		# Marked before the signal: it may free this table, and then the same
		# press would reach the screen behind it.
		get_viewport().set_input_as_handled()
		if covers.is_up():
			covers.close_page()
		else:
			covers.pause()
		return
	if key.keycode == KEY_M:
		set_muted(not muted)
		_refresh_tools()
	elif key.keycode == KEY_V:
		set_reduced_motion(not reduced_motion)
		_refresh_tools()
	elif covers.rules_screen != null and key.keycode in [KEY_H, KEY_N]:
		covers.close_page()
	elif is_paused():
		handled = false
	elif key.keycode == KEY_QUESTION or key.unicode == 63:
		_toggle_tools()
	else:
		handled = _on_table_key(key.keycode)
	if handled and is_inside_tree():
		get_viewport().set_input_as_handled()


func _hint() -> void:
	if not is_choosing() or is_paused() or not aids.shows(TableAids.ADVICE):
		return
	if journal.hint_level >= 2:
		advise()
		return
	var hints: Array[String] = [
		"Look for matching ranks and sums.",
		"Check whether one card can take more than one group. Consider what that leaves."
	]
	if _view is CribbageView:
		hints = [
			"Look for fifteens and pairs.",
			"Check consecutive ranks too. Runs can arrive out of order in the play."
		]
		if _view.phase == CribbageGame.LAY_AWAY:
			hints = [
				"Whose crib is it?",
				"Keep scoring combinations together. Connected discards help the dealer."
			]
	elif _view is GinView:
		hints = [
			"Which cards are still loose?",
			"Protect your melds. Compare deadwood with how many draws could complete a new meld."
		]
	journal.assisted = true
	var next: String = "G · More" if journal.hint_level == 0 else "G · Advice"
	balloon.show_text("Table", hints[journal.hint_level] + "   " + next, "", "", true)
	journal.hint_level += 1


func _on_table_key(keycode: Key) -> bool:
	match keycode:
		KEY_N:
			covers.open_rules(true)
		KEY_G:
			_hint()
		KEY_A:
			advise()
		KEY_R:
			covers.ask_deal_again()
		KEY_H:
			open_rules()
		KEY_O:
			covers.open_settings()
		KEY_C:
			cycle_talk()
		KEY_F:
			set_fast(not fast)
		KEY_HOME, KEY_END:
			var mine: Array[PlayingCard] = field.enabled_cards().filter(_view.hand.has)
			var end: PlayingCard = field.outermost(mine, keycode == KEY_HOME)
			if end == null:
				return false
			field.focus_card(end)
		_:
			var index: int = int(keycode) - int(KEY_1)
			if index < 0 or index >= _actions.size() or _actions[index].disabled:
				return false
			press_action(_action_keys[index])
	return true


func _refresh_tools() -> void:
	_tool_buttons[&"talk"].text = (
		"C  Commentary: %s" % PlaySettings.COMMENTARY_TEXTS[session.commentary].to_lower()
	)
	_switches.text = ExampleStyle.controls(muted, reduced_motion)
	var row: bool = aids.shows(TableAids.BUTTONS)
	for key: StringName in _tool_buttons:
		_tool_buttons[key].visible = row or _unfolded
	_tool_buttons[&"advice"].visible = (row or _unfolded) and aids.shows(TableAids.ADVICE)
	_tool_buttons[&"hint"].visible = _tool_buttons[&"advice"].visible
	_tool_buttons[&"menu"].visible = not row
	_tool_buttons[&"menu"].text = "?  Close" if _unfolded else "?  Menu"
	_switches.visible = row or _unfolded
	_tool_buttons[&"fast"].text = "F  Speed: %s" % ("fast" if fast else "normal")
	_title.text = ("%s against %s" % [Duel.GAME_NAMES[setup.rules.game], session.opponent_name()])


## Keeps keyboard focus somewhere useful: on the card or button it was on,
## else on the first card that can be chosen, else on the first button.
func focus_something() -> void:
	if not _acting or not is_inside_tree() or is_paused():
		return
	var owner_now: Control = get_viewport().gui_get_focus_owner()
	if owner_now != null and is_ancestor_of(owner_now) and owner_now.focus_mode != FOCUS_NONE:
		return
	var cards: Array[PlayingCard] = field.enabled_cards()
	var first: PlayingCard = field.outermost(cards.filter(_view.hand.has), true)
	if first != null:
		field.focus_card(first)
		return
	for made: Button in _actions:
		if not made.disabled:
			made.grab_focus()
			return


func _on_card_pressed(card: PlayingCard) -> void:
	if is_choosing() and not balloon.is_waiting() and not is_paused():
		_on_card(card)


func _on_line_read() -> void:
	balloon.clear()
	focus_something()


func _update_plates() -> void:
	for side: Duel.Seat in Duel.sides():
		if not _scores_wait:
			plates[side].set_score(_view.scores[side], 0.0 if reduced_motion else 0.6)
		plates[side].active = _view.to_act == side and not session.is_deal_over()
		plates[side].set_role(_role(side))
	var turn: int = _view.to_act if not session.is_deal_over() else -1
	room.watch(
		plates[Duel.Seat.LEARNER].heart() if turn == Duel.Seat.LEARNER else MIDDLE.get_center(),
		setup.name_of_opponent() if turn == Duel.Seat.OPPONENT else ""
	)


## What a plate says under the score.
func _role(side: Duel.Seat) -> String:
	return "dealer" if _view.dealer == side else ""


#endregion


func _build() -> void:
	room = TableRoom.new(Duel.GAME_KEYS[setup.rules.game])
	room.middle = Vector2(SITTER_AT.x, 566.0)
	room.reach = Vector2(860.0, 414.0)
	room.lamp = Vector2(SITTER_AT.x, 330.0)
	room.window_at = Rect2(262.0, 50.0, 104.0, 92.0)
	room.seat(setup.name_of_opponent(), SITTER_AT, 1.3)
	room.set_still(reduced_motion)
	add_child(room)
	_title = ExampleStyle.title("", 24)
	_title.position = Vector2(20.0, 8.0)
	add_child(_title)
	_build_tools()
	var other: DuelPlate = DuelPlate.new(setup.name_of_opponent())
	other.position = Vector2(20.0, PLATE_TOP)
	var learner: DuelPlate = DuelPlate.new("You")
	learner.position = Vector2(20.0, HAND_TOP + 22.0)
	plates = [learner, other]
	_build_table()
	add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.card_pressed.connect(_on_card_pressed)
	add_child(learner)
	add_child(other)
	_story = _band_label(20, 0.0)
	_story.name = "Story"
	_prompt = _band_label(17, 30.0)
	_prompt.name = "Prompt"
	_prompt.add_theme_color_override("font_color", TableSkin.worn().title)
	_action_box = VBoxContainer.new()
	_action_box.name = "Actions"
	_action_box.position = ACTIONS.position
	_action_box.custom_minimum_size = Vector2(ACTIONS.size.x, 0.0)
	_action_box.add_theme_constant_override("separation", 6)
	add_child(_action_box)
	for each: LessonBalloon in [bubble, balloon]:
		each.compact = true
		each.fast = fast
		each.reduced_motion = reduced_motion
		# Over a card in flight.
		each.z_index = 2
		add_child(each)
	bubble.name = "Bubble"
	bubble.place(BUBBLE)
	balloon.place(BAND)
	balloon.exempt.assign(_tools.get_children())
	balloon.advance_requested.connect(_on_line_read)
	fx.fast = fast
	add_child(fx)


func _band_label(font_size: int, top: float) -> Label:
	var made: Label = ExampleStyle.label("", font_size)
	made.position = BAND.position + Vector2(0.0, top)
	made.size = Vector2(BAND.size.x, 50.0)
	made.custom_minimum_size = Vector2(BAND.size.x, 0.0)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(made)
	return made


func _build_tools() -> void:
	_tools = HBoxContainer.new()
	_tools.name = "Tools"
	_tools.alignment = BoxContainer.ALIGNMENT_END
	_tools.add_theme_constant_override("separation", 5)
	_tools.position = Vector2(340.0, 10.0)
	_tools.custom_minimum_size = Vector2(920.0, 0.0)
	add_child(_tools)
	_add_tool(&"advice", "A  Advice", advise)
	_add_tool(&"hint", "G  Hint", _hint)
	_add_tool(&"notes", "N  Notes", covers.open_rules.bind(true))
	_add_tool(&"rules", "H  Rules", open_rules)
	_add_tool(&"settings", "O  Settings", covers.open_settings)
	_add_tool(&"talk", "", cycle_talk)
	_add_tool(&"fast", "", _toggle_fast)
	_add_tool(&"again", "R  Deal again", covers.ask_deal_again)
	_add_tool(&"pause", "Esc  Pause", covers.pause)
	_add_tool(&"menu", "?  Menu", _toggle_tools)
	_switches = ExampleStyle.label("", 15)
	_switches.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	_switches.position = Vector2(20.0, 688.0)
	_switches.size = Vector2(400.0, 22.0)
	add_child(_switches)


func _toggle_fast() -> void:
	set_fast(not fast)


func _add_tool(key: StringName, words: String, action: Callable) -> void:
	var made: Button = ExampleStyle.small_button(words)
	made.name = "Tool_%s" % key
	made.tooltip_text = TableTools.HELP[key]
	made.accessibility_description = TableTools.HELP[key]
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(action)
	_tools.add_child(made)
	_tool_buttons[key] = made


func tool_button(key: StringName) -> Button:
	return _tool_buttons[key]
