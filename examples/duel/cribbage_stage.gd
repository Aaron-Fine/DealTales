# SPDX-License-Identifier: MPL-2.0
class_name CribbageStage
extends DuelStage
## The Cribbage table: the crib and the starter at the left, the cards of
## the play in the middle and the pegging board at the side. After the play
## every hand is laid out and counted one group of cards at a time.

const LAID_SCALE: float = 0.8
const LAID_LEFT: float = 262.0
const LAID_STEP: float = 74.0
const LAID_OTHER_TOP: float = 204.0
const LAID_LEARNER_TOP: float = 340.0
const CRIB_LEFT: float = 34.0
const STARTER_AT: Vector2 = Vector2(150.0, 272.0)
const SHOW_LEFT: float = 236.0
const SHOW_TOP: float = 262.0
const SHOW_STEP: float = 108.0

var board: CribBoard = CribBoard.new()
var badge: CountBadge = CountBadge.new()

## The two cards marked for the crib.
var _away: Array[PlayingCard] = []
## The hand laid out to be counted, or empty during the play.
var _laid_out: Array[PlayingCard] = []
var _is_crib: bool = false
var _said: int = 0
var _stepper: NumberStepper


func _build_table() -> void:
	board.position = SIDE.position
	board.size = SIDE.size
	board.target = setup.rules.value(CribbageGame.TARGET)
	add_child(board)
	badge.position = Vector2(872.0, 278.0)
	badge.hide()
	add_child(badge)


func _seen() -> CribbageView:
	return _view as CribbageView


func _closing(result: DuelResult) -> String:
	var lost: Duel.Seat = Duel.other(result.winner)
	return CribbageGame.skunk_text(result.scores[lost], setup.rules.value(CribbageGame.TARGET))


#region The cards


func _spots() -> Array[DuelSpot]:
	var seen: CribbageView = _seen()
	var spots: Array[DuelSpot] = _pack_spots(3)
	spots.append_array(_crib_spots(seen))
	if seen.starter != null:
		var at: Vector2 = STARTER_AT
		if not _laid_out.is_empty():
			at = Vector2(SHOW_LEFT + SHOW_STEP * 4.0 + 34.0, SHOW_TOP)
		var starter: DuelSpot = DuelSpot.of(seen.starter, at, _table_scale())
		starter.note = "the starter"
		spots.append(starter)
	if _laid_out.is_empty():
		spots.append_array(_laid_spots(seen))
	else:
		for index: int in range(_laid_out.size()):
			spots.append(
				DuelSpot.of(_laid_out[index], Vector2(SHOW_LEFT + SHOW_STEP * index, SHOW_TOP))
			)
	spots.append_array(_other_spots())
	var hand: Array[DuelSpot] = _hand_spots(seen.hand, _away)
	for spot: DuelSpot in hand:
		var fits: bool = seen.count + DuelGame.pips(spot.card) <= CribbagePeg.LIMIT
		spot.dimmed = is_choosing() and seen.phase == CribbageGame.PLAY and not fits
		spot.dimmed = spot.dimmed and aids.shows(TableAids.DIMMING)
		if _away.has(spot.card):
			spot.tag = "CRIB"
	spots.append_array(hand)
	return spots


func _table_scale() -> float:
	return LAID_SCALE if _laid_out.is_empty() else 1.0


## The crib lies on its owner's side of the table.
func _crib_spots(seen: CribbageView) -> Array[DuelSpot]:
	var spots: Array[DuelSpot] = []
	if _is_crib and not _laid_out.is_empty():
		return spots
	var top: float = 356.0 if seen.dealer == Duel.Seat.LEARNER else 224.0
	for index: int in range(seen.crib_count):
		var at: Vector2 = Vector2(CRIB_LEFT + 9.0 * index, top)
		spots.append(DuelSpot.back("crib %d" % index, at, OTHER_SCALE))
	return spots


func _laid_spots(seen: CribbageView) -> Array[DuelSpot]:
	var spots: Array[DuelSpot] = []
	for index: int in range(seen.laid.size()):
		var laid: CribbageView.Laid = seen.laid[index]
		var top: float = LAID_LEARNER_TOP if laid.side == Duel.Seat.LEARNER else LAID_OTHER_TOP
		# Two rows close together, so the order of the cards reads across.
		top = lerpf(top, (LAID_LEARNER_TOP + LAID_OTHER_TOP) * 0.5, 0.35)
		var spot: DuelSpot = DuelSpot.of(
			laid.card, Vector2(LAID_LEFT + LAID_STEP * index, top), LAID_SCALE
		)
		spot.dimmed = index < seen.count_from
		spots.append(spot)
	return spots


#endregion

#region What happens


func _show(event: DuelEvent) -> float:
	var pause: float = 0.9
	match event.kind:
		&"deal":
			_away = []
			_laid_out = []
			sound.play(TableSound.FAN)
			_redraw(0.4)
			pause = 0.7 + _deal_seconds()
		&"laid_away":
			_away = []
			sound.play(TableSound.SLIDE)
			_redraw()
		&"cut", &"heels":
			sound.play(TableSound.PLACE)
			_redraw()
			pause = 1.0
		&"play", &"peg":
			sound.play(TableSound.PLACE)
			if event.points > 0:
				_marked = event.cards.duplicate()
			_redraw()
			pause = 1.5 if event.points > 0 else 1.0
		&"go", &"new_count":
			_redraw()
		&"ask_count":
			_lay_out(event.cards, (event.view as CribbageView).crib_count > 0 and _asks_crib())
			_said = 0
			pause = 0.4
		&"show":
			return _count_out(event as CribbageShow)
	if event.points > 0:
		_score_fx(event.side, event.points)
	_show_count()
	return pause


func _asks_crib() -> bool:
	return not _seen().crib.is_empty()


## The count, and what the badge says when there is none to show.
func _show_count() -> void:
	var seen: CribbageView = _seen()
	if seen.phase == CribbageGame.PLAY:
		badge.show_number(seen.count, "of 31", CribbagePeg.LIMIT)
	elif _laid_out.is_empty():
		badge.hide()


func _lay_out(cards: Array[PlayingCard], is_crib: bool) -> void:
	_laid_out = cards.duplicate()
	_is_crib = is_crib
	badge.hide()
	_redraw(0.4)


## Goes through a hand as it is counted aloud: each group rises in turn
## and the total grows with it.
func _count_out(shown: CribbageShow) -> float:
	_scores_wait = true
	_lay_out(shown.cards, shown.is_crib)
	var whose: String = (
		"Your" if shown.side == Duel.Seat.LEARNER else "%s’s" % session.opponent_name()
	)
	_tell("%s %s, with the starter." % [whose, "crib" if shown.is_crib else "hand"])
	badge.show_number(0, "points")
	var total: int = 0
	for item: CribbageCount.Item in shown.count.items:
		total += item.points
		_then(_count_item.bind(item, total), 1.0)
	_then(_count_done.bind(shown), 0.5)
	return 0.9


func _count_item(item: CribbageCount.Item, total: int) -> void:
	_marked = item.cards.duplicate()
	badge.show_number(total, "points")
	_tell("%s." % CribbageCount.line_of(item))
	sound.play(TableSound.TICK, -16.0, minf(1.8, 1.0 + total * 0.05))
	_redraw(0.15)


func _count_done(shown: CribbageShow) -> void:
	_marked = []
	_redraw(0.15)
	_scores_wait = false
	_update_plates()
	_refresh_side()
	_score_fx(shown.side, shown.points)
	var words: String = shown.text
	if shown.claimed == shown.points:
		words = "%d, as you said. %s" % [shown.points, words]
	elif shown.claimed >= 0:
		words = "You said %d. It is worth %d. %s" % [shown.claimed, shown.points, words]
	_tell(words)
	if session.commentary == Commentary.Level.OFF:
		_hold = 1.6
		return
	balloon.show_text("Table", words, "", "", true)


func _refresh_side() -> void:
	if not _scores_wait:
		board.show_scores(_view.scores, 0.0 if reduced_motion else 0.7)


func _role(side: Duel.Seat) -> String:
	if _view.dealer != side:
		return ""
	return "your crib" if side == Duel.Seat.LEARNER else "%s’s crib" % session.opponent_name()


#endregion

#region The learner's turn


func _begin_turn() -> void:
	match _view.phase:
		CribbageGame.LAY_AWAY:
			_offer_away()
		CribbageGame.PLAY:
			_ask("Play a card. The count is %d." % _seen().count)
		CribbageGame.SHOW:
			_offer_count()


func _apply_aids() -> void:
	super()
	if is_choosing() and _view.phase == CribbageGame.LAY_AWAY:
		_preview_away()


func _preview_away() -> void:
	var yours: bool = _view.dealer == Duel.Seat.LEARNER
	var whose: String = "your own crib" if yours else "%s’s crib" % session.opponent_name()
	if _away.size() == 2 and aids.shows(TableAids.ADVICE):
		var keep: CribbageKeep = CribbageKeep.estimate(_view.hand, _away, yours)
		_ask(
			(
				"Hand average %.1f   ·   %s estimated %.1f   ·   Net %.1f"
				% [keep.hand_mean, DuelText.capital(whose), keep.crib_mean, keep.worth]
			)
		)
	else:
		_ask("Choose two cards to lay away to %s." % whose)


func _offer_away() -> void:
	_preview_away()
	_clear_actions()
	_offer(&"away", "Lay away" if _away.size() == 2 else "Lay two cards away", _away.size() == 2)


func _on_card(card: PlayingCard) -> void:
	if _view.phase == CribbageGame.PLAY:
		_play(DuelMove.of(CribbageGame.PLAY, card))
		return
	if _view.phase != CribbageGame.LAY_AWAY:
		return
	if _away.has(card):
		_away.erase(card)
	else:
		if _away.size() == 2:
			_away.pop_front()
		_away.append(card)
	sound.click()
	_offer_away()
	_redraw(0.12)


func _on_action(key: StringName) -> void:
	if key == &"away":
		_play(DuelMove.of(CribbageGame.LAY_AWAY, null, _away))
	elif key == &"say":
		var move: DuelMove = DuelMove.of(CribbageGame.COUNT)
		move.amount = _said
		_play(move)


#endregion

#region Counting first


func _offer_count() -> void:
	_ask("Left and Right change the number.")
	_stepper = NumberStepper.new()
	_stepper.stepped.connect(say_more)
	_action_box.add_child(_stepper)
	_offer(&"say", "Say 0")


## Changes the number the learner is about to say.
func say_more(amount: int) -> void:
	if action_button(&"say") == null:
		return
	_said = clampi(_said + amount, 0, CribbageGame.MOST)
	_stepper.number = _said
	action_button(&"say").text = "1   Say %d" % _said
	sound.click()


func _clear_actions() -> void:
	super._clear_actions()
	if _stepper != null:
		_action_box.remove_child(_stepper)
		_stepper.queue_free()
		_stepper = null


func _on_table_key(keycode: Key) -> bool:
	if action_button(&"say") != null:
		if keycode == KEY_LEFT or keycode == KEY_DOWN or keycode == KEY_MINUS:
			say_more(-1)
			return true
		if keycode == KEY_RIGHT or keycode == KEY_UP or keycode == KEY_PLUS or keycode == KEY_EQUAL:
			say_more(1)
			return true
	return super._on_table_key(keycode)


func _reset() -> void:
	_away = []
	_laid_out = []
	badge.hide()
	super._reset()

#endregion
