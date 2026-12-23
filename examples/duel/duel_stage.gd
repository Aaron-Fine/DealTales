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

## The learner wants to leave the table.
signal exit_requested
## The match is over and counted. Sent once.
signal match_finished(result: DuelResult)
## A deal is about to start: a good moment for a host to store the match.
signal deal_started

const HAND_TOP: float = 556.0
const HAND_LEFT: float = 236.0
const HAND_RIGHT: float = 962.0
const OTHER_TOP: float = 56.0
const OTHER_SCALE: float = 0.66
const RAISE: float = 20.0
const MIDDLE: Rect2 = Rect2(20.0, 166.0, 942.0, 276.0)
const SIDE: Rect2 = Rect2(982.0, 166.0, 278.0, 376.0)
const BAND: Rect2 = Rect2(20.0, 452.0, 942.0, 90.0)
const BUBBLE: Rect2 = Rect2(668.0, 62.0, 592.0, 58.0)
const ACTIONS: Rect2 = Rect2(982.0, 552.0, 278.0, 150.0)
const MOVE_SECONDS: float = 0.34

## Set these before the stage enters the tree.
var setup: DuelSetup
var muted: bool = false
var reduced_motion: bool = false
var fast: bool = false

var session: DuelSession
var field: DuelField = DuelField.new()
var fx: TableFx = TableFx.new()
var sound: TableSound = TableSound.new()
var balloon: LessonBalloon = LessonBalloon.new()
var bubble: LessonBalloon = LessonBalloon.new()
var plates: Array[DuelPlate] = []
## The rules page while it is open.
var rules_screen: RulesScreen
var result_panel: DuelResultPanel

## The view on screen.
var _view: DuelView
var _chosen: PlayingCard
var _acting: bool = false
var _hold: float = 0.0
var _steps: Array[Step] = []
var _marked: Array[PlayingCard] = []
var _reported: bool = false
## True while a count is still being gone through: the new score is not
## shown before the end of it.
var _scores_wait: bool = false
var _title: Label
var _tools: HBoxContainer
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


## Starts the match of [member setup], or starts it over.
func start() -> void:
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
	# A line that waits covers the band, and nothing shows through it.
	_story.visible = not balloon.is_waiting()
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
	return rules_screen != null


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
		field.clear()
		deal_started.emit()
	_tell(event.text)
	_hold = _show(event)
	_update_plates()
	_refresh_side()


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
	_focus_something()


func _offer_next_deal() -> void:
	_ask("")
	_offer(&"next", "Next deal")


func _finish() -> void:
	_redraw()
	var result: DuelResult = session.result()
	if not _reported:
		_reported = true
		match_finished.emit(result)
	result_panel = DuelResultPanel.new()
	result_panel.result = result
	result_panel.again_pressed.connect(play_again)
	result_panel.leave_pressed.connect(exit_requested.emit)
	add_child(result_panel)
	if result.learner_won():
		fx.moon(plates[Duel.Seat.LEARNER].heart())
	sound.play(TableSound.FAN)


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
	if result_panel != null:
		remove_child(result_panel)
		result_panel.queue_free()
		result_panel = null
	_steps.clear()
	_scores_wait = false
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
	var words: String = await _words.resolve(line.key, line.speaker, setup.seed_value)
	if ticket == _talk_ticket and is_inside_tree():
		_say(line.speaker, words)


## What Emily would do here, with her reason, once.
func advise() -> void:
	if not is_choosing() or is_paused():
		return
	var choice: DuelChoice = session.advise()
	if choice == null:
		return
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
	off.border_color = Color(ExampleStyle.PANEL_BORDER, 0.3)
	made.add_theme_stylebox_override("disabled", off)
	made.add_theme_color_override("font_disabled_color", Color(ExampleStyle.TEXT_MUTED, 0.7))
	made.pressed.connect(press_action.bind(key))
	_action_box.add_child(made)
	_actions.append(made)
	_action_keys.append(key)
	return made


## Presses an action, as its button does.
func press_action(key: StringName) -> void:
	if not _acting or balloon.is_waiting() or is_paused():
		return
	if key == &"next":
		_acting = false
		_clear_actions()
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
	var answer: DuelCheck = session.offer(move)
	if not answer.allowed:
		_refuse(answer, move.card)
		return false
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
	field.still = reduced_motion
	field.arrange(spots, seconds * (0.5 if fast else 1.0))


## The spots of the learner's hand, centered in its room.
func _hand_spots(cards: Array[PlayingCard], raised: Array[PlayingCard]) -> Array[DuelSpot]:
	var spots: Array[DuelSpot] = []
	var room: float = HAND_RIGHT - HAND_LEFT - DuelCard.SIZE.x
	var step: float = minf(106.0, room / maxf(1.0, cards.size() - 1.0))
	var left: float = HAND_LEFT + (room - step * (cards.size() - 1)) * 0.5
	for index: int in range(cards.size()):
		var spot: DuelSpot = DuelSpot.of(cards[index], Vector2(left + step * index, HAND_TOP))
		spot.enabled = is_choosing()
		spot.fanned = step < 90.0 and index < cards.size() - 1
		if raised.has(cards[index]):
			spot.at.y -= RAISE
			spot.note = "chosen"
		spots.append(spot)
	return spots


## The other hand: backs, or faces at a face-up table.
func _other_spots(step: float = 40.0) -> Array[DuelSpot]:
	var spots: Array[DuelSpot] = []
	for index: int in range(_view.other_count):
		var at: Vector2 = Vector2(HAND_LEFT + step * index, OTHER_TOP)
		if index < _view.shown.size():
			var open: DuelSpot = DuelSpot.of(_view.shown[index], at, OTHER_SCALE)
			open.fanned = true
			spots.append(open)
		else:
			spots.append(DuelSpot.back("other %d" % index, at, OTHER_SCALE))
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
	if rules_screen != null:
		return
	rules_screen = RulesScreen.new()
	rules_screen.name = "Rules"
	rules_screen.entries = DuelRulesReference.entries(session.rules())
	rules_screen.subtitle = "%s as it is played here." % Duel.GAME_NAMES[setup.rules.game]
	rules_screen.back_requested.connect(close_rules)
	balloon.paused = true
	add_child(rules_screen)


func close_rules() -> void:
	if rules_screen == null:
		return
	remove_child(rules_screen)
	rules_screen.queue_free()
	rules_screen = null
	balloon.paused = false
	_focus_something()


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
	if value:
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
		if rules_screen != null:
			close_rules()
		else:
			exit_requested.emit()
		return
	if key.keycode == KEY_M:
		set_muted(not muted)
	elif key.keycode == KEY_V:
		set_reduced_motion(not reduced_motion)
	elif is_paused():
		handled = false
	else:
		handled = _on_table_key(key.keycode)
	if handled and is_inside_tree():
		get_viewport().set_input_as_handled()


func _on_table_key(keycode: Key) -> bool:
	match keycode:
		KEY_A:
			advise()
		KEY_R:
			deal_again()
		KEY_H:
			open_rules()
		KEY_C:
			cycle_talk()
		KEY_F:
			set_fast(not fast)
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
	_tool_buttons[&"fast"].text = "F  Speed: %s" % ("fast" if fast else "normal")
	_title.text = ("%s against %s" % [Duel.GAME_NAMES[setup.rules.game], session.opponent_name()])


## Keeps keyboard focus somewhere useful: on the card or button it was on,
## else on the first card that can be chosen, else on the first button.
func _focus_something() -> void:
	if not _acting or not is_inside_tree() or is_paused():
		return
	var owner_now: Control = get_viewport().gui_get_focus_owner()
	if owner_now != null and is_ancestor_of(owner_now) and owner_now.focus_mode != FOCUS_NONE:
		return
	var cards: Array[PlayingCard] = field.enabled_cards()
	for card: PlayingCard in _view.hand:
		if cards.has(card):
			field.focus_card(card)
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
	_focus_something()


func _update_plates() -> void:
	for side: Duel.Seat in Duel.sides():
		if not _scores_wait:
			plates[side].set_score(_view.scores[side], 0.0 if reduced_motion else 0.6)
		plates[side].active = _view.to_act == side and not session.is_deal_over()
		plates[side].set_role(_role(side))


## What a plate says under the score.
func _role(side: Duel.Seat) -> String:
	return "dealt this hand" if _view.dealer == side else ""


#endregion


func _build() -> void:
	var felt: ColorRect = ColorRect.new()
	felt.color = ExampleStyle.FELT
	felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ExampleStyle.dress(felt)
	add_child(felt)
	_title = ExampleStyle.label("", 22, true)
	_title.position = Vector2(20.0, 10.0)
	add_child(_title)
	_build_tools()
	var other: DuelPlate = DuelPlate.new(Duel.character_name(setup.opponent))
	other.position = Vector2(20.0, OTHER_TOP)
	var learner: DuelPlate = DuelPlate.new("You")
	learner.position = Vector2(20.0, HAND_TOP + 24.0)
	plates = [learner, other]
	_build_table()
	add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.card_pressed.connect(_on_card_pressed)
	add_child(learner)
	add_child(other)
	_story = _band_label(20, 0.0)
	_story.name = "Story"
	_prompt = _band_label(17, 38.0)
	_prompt.name = "Prompt"
	_prompt.add_theme_color_override("font_color", ExampleStyle.ACCENT)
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
	_tools.add_theme_constant_override("separation", 8)
	_tools.position = Vector2(480.0, 10.0)
	_tools.custom_minimum_size = Vector2(780.0, 0.0)
	add_child(_tools)
	_add_tool(&"advice", "A  What would Emily do?", advise)
	_add_tool(&"rules", "H  Rules", open_rules)
	_add_tool(&"talk", "", cycle_talk)
	_add_tool(&"fast", "", _toggle_fast)
	_add_tool(&"again", "R  Deal again", deal_again)
	_add_tool(&"leave", "Esc  Leave", exit_requested.emit)


func _toggle_fast() -> void:
	set_fast(not fast)


func _add_tool(key: StringName, words: String, action: Callable) -> void:
	var made: Button = ExampleStyle.small_button(words)
	made.name = "Tool_%s" % key
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(action)
	_tools.add_child(made)
	_tool_buttons[key] = made


func tool_button(key: StringName) -> Button:
	return _tool_buttons[key]
