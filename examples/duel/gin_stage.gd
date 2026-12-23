# SPDX-License-Identifier: MPL-2.0
class_name GinStage
extends DuelStage
## The Gin Rummy table: the stock and the pile in the middle, the learner's
## hand sorted into melds and deadwood, and at the side what is known of
## every card. A deal ends with both hands laid down meld by meld.

const STOCK_AT: Vector2 = Vector2(250.0, 238.0)
const PILE_LEFT: float = 420.0
const PILE_TOP: float = 238.0
const PILE_STEP: float = 30.0
const PILE_SHOWN: int = 9
const GAP: float = 20.0
const LAID_SCALE: float = 0.72
const LAID_LEFT: float = 150.0
const LAID_STEP: float = 60.0
const LAID_TOPS: Array[float] = [338.0, 208.0]
const STOCK_KEY: StringName = &"stock"

var map: CardMap = CardMap.new()
var marks: MeldMarks = MeldMarks.new()

var _ending: GinEnding
var _deadwood: Label
var _deadwood_note: Label
var _took: Label
var _stock_label: Label
var _laid_names: Array[Label] = []


func _build_table() -> void:
	var panel: Panel = Panel.new()
	panel.name = "Sheet"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = SIDE.position
	panel.size = SIDE.size
	panel.add_theme_stylebox_override("panel", ExampleStyle.panel_box(1))
	add_child(panel)
	panel.add_child(_at(ExampleStyle.label("Your deadwood", 17, true), Vector2(16.0, 12.0)))
	_deadwood = _at(ExampleStyle.label("", 46, true), Vector2(16.0, 32.0)) as Label
	panel.add_child(_deadwood)
	_deadwood_note = _at(ExampleStyle.label("", 15), Vector2(100.0, 46.0)) as Label
	_deadwood_note.size = Vector2(164.0, 44.0)
	_deadwood_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_deadwood_note.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	panel.add_child(_deadwood_note)
	panel.add_child(_at(ExampleStyle.label("Where the cards are", 17, true), Vector2(16.0, 104.0)))
	map.position = Vector2(12.0, 132.0)
	panel.add_child(map)
	var legend: Label = ExampleStyle.label(
		"Gold: yours. Boxed: on the pile. Struck out: gone. Underlined: your opponent has it.", 13
	)
	legend.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend.position = Vector2(16.0, 234.0)
	legend.size = Vector2(248.0, 40.0)
	panel.add_child(legend)
	_took = ExampleStyle.label("", 15)
	_took.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_took.position = Vector2(16.0, 292.0)
	_took.size = Vector2(248.0, 70.0)
	panel.add_child(_took)
	_stock_label = ExampleStyle.label("", 15)
	_stock_label.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	_stock_label.position = STOCK_AT + Vector2(-20.0, DuelCard.SIZE.y + 6.0)
	_stock_label.size = Vector2(DuelCard.SIZE.x + 40.0, 20.0)
	_stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_stock_label)
	for side: Duel.Seat in Duel.sides():
		var who: Label = ExampleStyle.label("", 17, true)
		who.position = Vector2(24.0, LAID_TOPS[side] + 6.0)
		who.size = Vector2(120.0, 80.0)
		add_child(who)
		_laid_names.append(who)
	marks.name = "Marks"
	add_child(marks)
	field.back_pressed.connect(_on_back_pressed)


static func _at(control: Control, where: Vector2) -> Control:
	control.position = where
	return control


func _seen() -> GinView:
	return _view as GinView


#region The cards


func _spots() -> Array[DuelSpot]:
	var seen: GinView = _seen()
	marks.clear()
	if _ending != null:
		return _laid_down()
	var spots: Array[DuelSpot] = []
	var drawing: bool = is_choosing() and seen.phase == GinGame.DRAW
	for index: int in range(mini(3, seen.stock_count)):
		var at: Vector2 = STOCK_AT + Vector2(-3.0, -3.0) * index
		var stock: DuelSpot = DuelSpot.back("%s %d" % [STOCK_KEY, index], at)
		stock.enabled = drawing and index == mini(3, seen.stock_count) - 1
		stock.note = "the stock"
		spots.append(stock)
	var from: int = maxi(0, seen.discards.size() - PILE_SHOWN)
	for index: int in range(from, seen.discards.size()):
		var at: Vector2 = Vector2(PILE_LEFT + PILE_STEP * (index - from), PILE_TOP)
		var gone: DuelSpot = DuelSpot.of(seen.discards[index], at)
		var is_top: bool = index == seen.discards.size() - 1
		gone.dimmed = not is_top
		gone.note = "on the pile"
		if is_top and is_choosing():
			gone.enabled = (seen.phase == GinGame.UPCARD or (drawing and not seen.stock_only))
		spots.append(gone)
	spots.append_array(_other_spots())
	spots.append_array(_melded_hand(seen))
	return spots


func _pack_at() -> Vector2:
	return STOCK_AT


func _pack_scale() -> float:
	return 1.0


## The hand in the order of its melds, with brackets under them.
func _melded_hand(seen: GinView) -> Array[DuelSpot]:
	var best: GinHand = GinHand.best(seen.hand)
	var groups: Array[Array] = best.melds.duplicate()
	if not best.loose.is_empty():
		groups.append(DuelGame.by_rank(best.loose))
	var raised: Array[PlayingCard] = []
	if _chosen != null:
		raised.append(_chosen)
	var gaps: float = GAP * maxf(0.0, groups.size() - 1.0)
	var wide: float = HAND_RIGHT - HAND_LEFT - DuelCard.SIZE.x - gaps
	var step: float = minf(72.0, wide / maxf(1.0, seen.hand.size() - 1.0))
	var x: float = HAND_LEFT + (wide - step * (seen.hand.size() - 1)) * 0.5
	var spots: Array[DuelSpot] = []
	for index: int in range(groups.size()):
		var left: float = x
		for each: PlayingCard in groups[index]:
			var spot: DuelSpot = DuelSpot.of(each, Vector2(x, HAND_TOP))
			spot.enabled = is_choosing() and seen.phase == GinGame.DISCARD
			if raised.has(each):
				spot.at.y -= RAISE
				spot.note = "chosen"
			if each == seen.just_taken:
				spot.tag = "NEW"
			spots.append(spot)
			x += step
		x += GAP
		var is_meld: bool = index < best.melds.size()
		var last: bool = index == groups.size() - 1
		var right: float = x - GAP - (step if last else 0.0) + (DuelCard.SIZE.x if last else -4.0)
		var words: String = "deadwood %d" % best.deadwood
		if is_meld:
			words = "run" if GinHand.is_run(groups[index]) else "set"
		marks.add(left, right, HAND_TOP + DuelCard.SIZE.y + 2.0, words, is_meld)
	return spots


## Both hands at the end of a deal: melds, then what was left over.
func _laid_down() -> Array[DuelSpot]:
	var spots: Array[DuelSpot] = []
	for side: Duel.Seat in Duel.sides():
		var top: float = LAID_TOPS[side]
		var x: float = LAID_LEFT
		var groups: Array[Array] = _ending.melds_of(side).duplicate()
		var loose: Array[PlayingCard] = _ending.loose_of(side)
		if not loose.is_empty():
			groups.append(DuelGame.by_rank(loose))
		for index: int in range(groups.size()):
			var is_meld: bool = index < groups.size() - (0 if loose.is_empty() else 1)
			var left: float = x
			for each: PlayingCard in groups[index]:
				var spot: DuelSpot = DuelSpot.of(each, Vector2(x, top), LAID_SCALE)
				spot.dimmed = not is_meld
				if _ending.laid_off.has(each):
					spot.lit = true
				spots.append(spot)
				x += LAID_STEP
			var words: String = (
				"deadwood" if not is_meld else ("run" if GinHand.is_run(groups[index]) else "set")
			)
			var right: float = x - LAID_STEP + DuelCard.SIZE.x * LAID_SCALE
			marks.add(left, right, top + DuelCard.SIZE.y * LAID_SCALE + 3.0, words, is_meld)
			x = right + 16.0
	return spots


#endregion

#region What happens


func _show(event: DuelEvent) -> float:
	var pause: float = 0.75
	match event.kind:
		&"deal":
			_ending = null
			sound.play(TableSound.FAN)
			_redraw(0.4)
			pause = 0.7 + _deal_seconds()
		&"take", &"stock":
			sound.play(TableSound.SLIDE)
			_redraw()
		&"discard":
			sound.play(TableSound.PLACE)
			_redraw()
		&"knock", &"gin":
			sound.play(TableSound.QUEEN)
			_redraw()
			# The score stands still until both hands lie open.
			_scores_wait = true
			pause = 1.2
		&"ending":
			_ending = event as GinEnding
			_scores_wait = false
			_redraw(0.55)
			_score_fx(event.side, event.points)
			pause = 2.4
	return pause


func _refresh_side() -> void:
	var seen: GinView = _seen()
	var best: GinHand = GinHand.best(seen.hand)
	_deadwood.text = str(best.deadwood) if not seen.hand.is_empty() else ""
	_deadwood_note.text = _knock_note(seen, best)
	map.clear()
	map.put(seen.discards, CardMap.Place.GONE)
	if seen.top() != null:
		map.put([seen.top()], CardMap.Place.OPEN)
	map.put(seen.other_took, CardMap.Place.THEIRS)
	map.put(seen.shown, CardMap.Place.THEIRS)
	map.put(seen.hand, CardMap.Place.MINE)
	var who: String = session.opponent_name()
	if seen.other_took.is_empty():
		_took.text = "%s has taken nothing from the pile." % who
	else:
		_took.text = "%s took %s." % [who, DuelText.list(seen.other_took)]
	_stock_label.text = "%d in the stock" % seen.stock_count if _ending == null else ""
	for side: Duel.Seat in Duel.sides():
		var name_of: String = "You" if side == Duel.Seat.LEARNER else who
		_laid_names[side].text = (
			"%s\ndeadwood %d" % [name_of, _ending.deadwood_of(side)] if _ending != null else ""
		)


func _knock_note(seen: GinView, best: GinHand) -> String:
	if seen.limit == 0:
		return "Only gin ends a deal in this match."
	# With eleven cards one still goes, so the hand is judged without it.
	if seen.hand.size() > GinGame.HAND:
		var left: Array[GinDiscard] = GinDiscard.all_of(seen)
		if not left.is_empty() and left[0].deadwood <= seen.limit:
			return "You may knock with %d." % left[0].deadwood
	return (
		"Low enough to knock on your turn."
		if best.deadwood <= seen.limit
		else "Knock at %d or less." % seen.limit
	)


#endregion

#region The learner's turn


func _begin_turn() -> void:
	_clear_actions()
	var seen: GinView = _seen()
	match seen.phase:
		GinGame.UPCARD:
			_ask("Take %s, or pass?" % HeartsRuleText.card_phrase(seen.top()))
			_offer(&"take", "Take it")
			_offer(&"pass", "Pass")
		GinGame.DRAW:
			if seen.stock_only:
				_ask("Both passed, so draw from the stock.")
			else:
				_ask("Draw: the pile or the stock.")
			_offer(&"stock", "Draw from the stock")
			if not seen.stock_only:
				_offer(
					&"take", "Take the %s" % HeartsRuleText.rank_name(seen.top().rank).to_lower()
				)
		GinGame.DISCARD:
			_offer_discard(seen)


func _offer_discard(seen: GinView) -> void:
	_clear_actions()
	if _chosen == null:
		_ask("Choose a card to discard.")
		_offer(&"discard", "Discard", false)
		return
	var after: GinHand = GinDiscard.after(seen.hand, _chosen)
	_ask("Without %s your deadwood is %d." % [HeartsRuleText.card_phrase(_chosen), after.deadwood])
	_offer(&"discard", "Discard")
	if session.check(DuelMove.of(GinGame.KNOCK, _chosen)).allowed:
		_offer(&"knock", "Go gin!" if after.deadwood == 0 else "Knock with %d" % after.deadwood)


func _on_card(card: PlayingCard) -> void:
	if _view.phase != GinGame.DISCARD:
		_play(DuelMove.of(GinGame.TAKE))
		return
	_chosen = null if _chosen == card else card
	sound.click()
	_offer_discard(_seen())
	_redraw(0.12)


func _on_back_pressed(_key: StringName) -> void:
	if is_choosing() and not balloon.is_waiting() and not is_paused():
		_play(DuelMove.of(GinGame.STOCK))


func _on_action(key: StringName) -> void:
	var card: PlayingCard = _chosen if key == &"discard" or key == &"knock" else null
	_play(DuelMove.of(key, card))


func _reset() -> void:
	_ending = null
	super._reset()

#endregion
