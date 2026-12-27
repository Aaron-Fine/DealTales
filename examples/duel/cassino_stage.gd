# SPDX-License-Identifier: MPL-2.0
class_name CassinoStage
extends DuelStage
## The Cassino table: loose cards and builds in the middle and the score
## sheet at the side. The learner chooses a card of the hand, then the
## cards on the table it should take or join. The sum is worked out as the
## cards are chosen, and a choice that is not allowed says why.

const TABLE_LEFT: float = 34.0
const TABLE_TOP: float = 204.0
const TABLE_SCALE: float = 0.88
const TABLE_STEP: float = 92.0
## How far the name of a build hangs below it, clear of a chosen card's frame.
const MARK_DROP: float = 9.0
const TABLE_ROW: float = 126.0
const TABLE_RIGHT: float = 950.0
const BUILD_STEP: float = 24.0

var sheet: CassinoSheet

var _picked: Array[PlayingCard] = []
var _picked_builds: Array[int] = []
## The learner's legal moves this turn, asked once.
var _moves: Array[DuelMove] = []
## A card on its way from a hand to what it takes.
var _reaching: PlayingCard
var _reaching_to: Array[PlayingCard] = []
var _before: CassinoView
## The table as last shown, to draw a capture from.
var _last_table: CassinoView
var _build_marks: MeldMarks = MeldMarks.new()


func _build_table() -> void:
	sheet = CassinoSheet.new(setup.name_of_opponent())
	sheet.position = SIDE.position
	sheet.size = SIDE.size
	add_child(sheet)
	_build_marks.name = "BuildMarks"
	add_child(_build_marks)


func _seen() -> CassinoView:
	return _view as CassinoView


#region The cards


func _spots() -> Array[DuelSpot]:
	var seen: CassinoView = _before if _before != null else _seen()
	var spots: Array[DuelSpot] = _pack_spots(_seen().stock_count)
	spots.append_array(_table_spots(seen))
	if _reaching != null:
		var beside: Vector2 = Vector2(TABLE_LEFT, TABLE_TOP)
		for spot: DuelSpot in spots:
			if _reaching_to.has(spot.card):
				beside = spot.at + Vector2(20.0, 26.0)
				spot.lit = true
		var played: DuelSpot = DuelSpot.of(_reaching, beside, TABLE_SCALE)
		played.lit = true
		spots.append(played)
	var others: Array[DuelSpot] = _other_spots()
	spots.append_array(others)
	var raised: Array[PlayingCard] = []
	if _chosen != null:
		raised.append(_chosen)
	spots.append_array(_hand_spots(_seen().hand, raised))
	return spots


func _table_spots(seen: CassinoView) -> Array[DuelSpot]:
	var spots: Array[DuelSpot] = []
	_build_marks.clear()
	var at: Vector2 = Vector2(TABLE_LEFT, TABLE_TOP)
	var wide: float = DuelCard.SIZE.x * TABLE_SCALE
	# Rows are centered once their widths are known.
	var row_starts: Array[int] = [0]
	var units: int = seen.loose.size() + seen.builds.size()
	var step: float = TABLE_STEP if units <= 16 else TABLE_STEP * 0.72
	for build: CassinoBuild in seen.builds:
		var cards: Array[PlayingCard] = build.cards()
		var width: float = wide + BUILD_STEP * (cards.size() - 1)
		if at.x + width > TABLE_RIGHT:
			at = Vector2(TABLE_LEFT, at.y + TABLE_ROW + 12.0)
			row_starts.append(spots.size())
		var picked: bool = _picked_builds.has(build.number)
		for index: int in range(cards.size()):
			var spot: DuelSpot = DuelSpot.of(
				cards[index], at + Vector2(BUILD_STEP * index, 0.0), TABLE_SCALE
			)
			spot.enabled = is_choosing() and _chosen != null
			spot.lit = picked
			spot.note = "in a build of %d" % build.value
			spot.dimmed = _dims() and not _fits_build(build.number)
			spots.append(spot)
		var whose: String = (
			"yours" if build.owner == Duel.Seat.LEARNER else ("%s’s" % session.opponent_name())
		)
		_build_marks.add(
			at.x,
			at.x + width,
			at.y + DuelCard.SIZE.y * TABLE_SCALE + MARK_DROP,
			"%d, %s" % [build.value, whose],
			true
		)
		at.x += width + 18.0
	for card: PlayingCard in seen.loose:
		if at.x + wide > TABLE_RIGHT:
			at = Vector2(TABLE_LEFT, at.y + TABLE_ROW + 12.0)
			row_starts.append(spots.size())
		var spot: DuelSpot = DuelSpot.of(card, at, TABLE_SCALE)
		spot.enabled = is_choosing() and _chosen != null
		spot.lit = _picked.has(card)
		spot.dimmed = _dims() and not _fits_card(card)
		spot.note = "on the table"
		spots.append(spot)
		at.x += step
	_center_rows(spots, row_starts)
	return spots


## Moves each row to the middle of the table, brackets and all.
func _center_rows(spots: Array[DuelSpot], row_starts: Array[int]) -> void:
	var lift: float = 62.0 if row_starts.size() == 1 else 0.0
	for row: int in range(row_starts.size()):
		var end: int = row_starts[row + 1] if row + 1 < row_starts.size() else spots.size()
		if end <= row_starts[row]:
			continue
		var top: float = spots[row_starts[row]].at.y
		var right: float = spots[end - 1].at.x + DuelCard.SIZE.x * TABLE_SCALE
		var shift: Vector2 = Vector2((TABLE_RIGHT - right) * 0.5, lift)
		for index: int in range(row_starts[row], end):
			spots[index].at += shift
		_build_marks.shift_row(top + DuelCard.SIZE.y * TABLE_SCALE + 1.0, shift)


## Whether cards that fit nothing are grayed now.
func _dims() -> bool:
	return _chosen != null and aids.shows(TableAids.DIMMING)


## Whether some legal move with the chosen card touches this one.
func _fits_card(card: PlayingCard) -> bool:
	for move: DuelMove in _moves:
		if move.card == _chosen and move.cards.has(card):
			return true
	return false


func _fits_build(number: int) -> bool:
	for move: DuelMove in _moves:
		if move.card == _chosen and move.builds.has(number):
			return true
	return false


#endregion

#region What happens


func _show(event: DuelEvent) -> float:
	var pause: float = 0.9
	_forget_choice()
	match event.kind:
		&"deal":
			sound.play(TableSound.FAN)
			_redraw(0.4)
			_keep_table()
			pause = 0.7 + _deal_seconds()
		&"take":
			return _reach(event)
		&"sweep":
			_score_fx(event.side, 1)
			if not reduced_motion:
				fx.burst(MIDDLE.get_center())
			sound.play(TableSound.QUEEN)
			pause = 1.1
		&"tally":
			var tally: CassinoTally = event as CassinoTally
			_redraw()
			for side: Duel.Seat in Duel.sides():
				_score_fx(side, tally.totals[side])
			pause = 1.4
		&"match_over":
			_redraw()
		_:
			sound.play(TableSound.PLACE if event.kind != &"new_cards" else TableSound.FAN)
			if event.kind == &"last_cards":
				field.target = plates[event.side].heart()
			_redraw()
			_keep_table()
			if event.kind == &"new_cards":
				pause = 0.7 + _deal_seconds()
	return pause


## A capture in two steps: the card goes to what it takes, then all of it
## goes to the side that took it.
func _reach(event: DuelEvent) -> float:
	# The played card is the last one named.
	_reaching = event.cards[-1]
	_reaching_to = event.cards.slice(0, -1)
	_before = _last_table
	sound.play(TableSound.PLACE)
	_redraw()
	_scores_wait = true
	_then(_carry_off.bind(event.side), 0.45)
	return 0.95


func _carry_off(side: Duel.Seat) -> void:
	_reaching = null
	_reaching_to = []
	_before = null
	_scores_wait = false
	field.target = plates[side].heart() - DuelCard.SIZE * 0.2
	sound.play(TableSound.SLIDE)
	_redraw()
	_keep_table()
	_refresh_side()


func _keep_table() -> void:
	_last_table = _seen()


func _refresh_side() -> void:
	# The points at the end of a deal are no aid and always shown.
	sheet.show_parts(
		aids.shows(TableAids.TALLY) or _seen().tally != null, aids.shows(TableAids.CARD_MAP)
	)
	if not _scores_wait:
		sheet.show_view(_seen())


#endregion

#region The learner's turn


func _begin_turn() -> void:
	_forget_choice()
	_moves = CassinoMoves.of(_seen())
	_offer_moves()


func _forget_choice() -> void:
	_chosen = null
	_picked = []
	_picked_builds = []


func _on_card(card: PlayingCard) -> void:
	if _view.hand.has(card):
		_chosen = null if _chosen == card else card
		_picked = []
		_picked_builds = []
	else:
		_pick(card)
	sound.click()
	_offer_moves()
	_redraw(0.12)


func _pick(card: PlayingCard) -> void:
	for build: CassinoBuild in _seen().builds:
		if build.cards().has(card):
			if _picked_builds.has(build.number):
				_picked_builds.erase(build.number)
			else:
				_picked_builds.append(build.number)
			return
	if _picked.has(card):
		_picked.erase(card)
	else:
		_picked.append(card)


## The key of the button for a build of one number.
static func _build_key(amount: int) -> StringName:
	return StringName("build_%d" % amount)


## Every legal move that uses just what is chosen, one of a kind each.
func _matching(kind: StringName) -> Array[DuelMove]:
	var wanted: DuelMove = _move_of(kind)
	var found: Array[DuelMove] = []
	for move: DuelMove in _moves:
		if move.kind != kind or move.card != _chosen:
			continue
		wanted.amount = move.amount
		if kind == CassinoGame.BUILD:
			wanted.builds = _builds_raised(move.amount)
		if wanted.fingerprint() == move.fingerprint():
			found.append(move)
	return found


## The chosen builds less those that already are of this number: cards built
## to the number of a build join it without being told to.
func _builds_raised(amount: int) -> Array[int]:
	var raised: Array[int] = []
	for number: int in _picked_builds:
		if _seen().build(number).value != amount:
			raised.append(number)
	return raised


func _move_of(kind: StringName) -> DuelMove:
	var move: DuelMove = DuelMove.of(kind, _chosen, _picked)
	move.builds = _picked_builds.duplicate()
	return move


func _apply_aids() -> void:
	super()
	if is_choosing() and _chosen != null:
		_ask(_sum_text(_picked.is_empty() and _picked_builds.is_empty()))


func _offer_moves() -> void:
	_clear_actions()
	if _chosen == null:
		_ask("Choose a card from your hand.")
		return
	var nothing_picked: bool = _picked.is_empty() and _picked_builds.is_empty()
	_ask(_sum_text(nothing_picked))
	_offer(&"take", "Take", not nothing_picked)
	# The same cards can make more than one number: with a 2, a 3 and a 5
	# there is a build of 5 twice over and a build of 10.
	for move: DuelMove in _matching(CassinoGame.BUILD):
		_offer(_build_key(move.amount), "Build %d" % move.amount)
	if _matching(CassinoGame.BUILD).is_empty():
		_offer(CassinoGame.BUILD, "Build", not nothing_picked)
	_offer(&"trail", "Leave it on the table", nothing_picked)


## The arithmetic of what is chosen, in words.
func _sum_text(nothing_picked: bool) -> String:
	var name_of: String = HeartsRuleText.card_phrase(_chosen)
	if nothing_picked:
		return "%s: choose what it takes or joins, or leave it." % DuelText.capital(name_of)
	var takes: Array[DuelMove] = _matching(CassinoGame.TAKE)
	if not takes.is_empty():
		if not aids.shows(TableAids.TALLY):
			return (
				"Your %s takes %s." % [_own_name(), _taken_text()]
				if CassinoSums.has_number(_chosen)
				else "A picture card takes its own rank."
			)
		var pile: Array[PlayingCard] = CassinoWorth.taken_by(_seen(), takes[0])
		var points: int = CassinoWorth.points_in(pile)
		var sweep: bool = (
			_seen().counts_sweeps
			and _picked.size() == _seen().loose.size()
			and _picked_builds.size() == _seen().builds.size()
		)
		var groups: String = (
			_taken_text() if CassinoSums.has_number(_chosen) else "matching pictures"
		)
		return (
			"%s takes %s.   %d cards with yours   ·   %s from cards%s"
			% [
				DuelText.capital(name_of),
				groups,
				pile.size(),
				DuelText.points(points),
				" + 1 sweep" if sweep else ""
			]
		)
	if not CassinoSums.has_number(_chosen):
		return "A picture card takes its own rank."
	return _build_text()


func _build_text() -> String:
	var parts: Array[String] = []
	var sum: int = 0
	for card: PlayingCard in _picked:
		if not CassinoSums.has_number(card):
			return "%s has no number." % DuelText.capital(HeartsRuleText.card_phrase(card))
		parts.append(str(DuelGame.order(card)))
		sum += DuelGame.order(card)
	for number: int in _picked_builds:
		var build: CassinoBuild = _seen().build(number)
		parts.append(str(build.value))
		sum += build.value
	var words: String = " + ".join(parts)
	if parts.size() > 1:
		words += " = %d" % sum
	var own: int = DuelGame.order(_chosen)
	var yours: String = _own_name()
	if parts.size() == 1:
		return "The %s and your %s make %d." % ["ace" if sum == 1 else words, yours, sum + own]
	return "%s, and your %s makes %d." % [words, yours, sum + own]


## The chosen card's number in a sentence.
func _own_name() -> String:
	var own: int = DuelGame.order(_chosen)
	return "ace" if own == 1 else str(own)


## What the chosen card takes, group by group: “the build of 8, 8 and 3 + 5”.
func _taken_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for number: int in _picked_builds:
		parts.append("the build of %d" % _seen().build(number).value)
	if not _picked.is_empty():
		for group: Array in CassinoSums.split(_picked, DuelGame.order(_chosen)):
			var numbers: PackedStringArray = PackedStringArray()
			for card: PlayingCard in group:
				numbers.append(str(DuelGame.order(card)))
			parts.append(" + ".join(numbers))
	if parts.size() < 2:
		return "".join(parts)
	return "%s and %s" % [", ".join(parts.slice(0, -1)), parts[-1]]


func _on_action(key: StringName) -> void:
	if _chosen == null:
		return
	for legal: DuelMove in _matching(CassinoGame.BUILD):
		if key == _build_key(legal.amount):
			_play(legal)
			return
	if key != CassinoGame.BUILD and not _matching(key).is_empty():
		_play(_matching(key)[0])
		return
	# Not allowed: ask the rules about it all the same, for their reason.
	var move: DuelMove = _move_of(key)
	if key == &"build":
		move.amount = DuelGame.order(_chosen)
		for card: PlayingCard in _picked:
			move.amount += DuelGame.order(card)
		move.builds = _builds_raised(move.amount)
		for number: int in move.builds:
			move.amount += _seen().build(number).value
	_play(move)


func _reset() -> void:
	_forget_choice()
	_reaching = null
	_reaching_to = []
	_before = null
	_last_table = null
	super._reset()

#endregion
