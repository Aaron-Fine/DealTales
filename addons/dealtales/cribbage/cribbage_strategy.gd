# SPDX-License-Identifier: MPL-2.0
class_name CribbageStrategy
extends DuelStrategy
## Three ways to play Cribbage.
##
## James keeps what counts the most as it lies and takes points in the
## play when he sees them. William weighs every starter that may be turned
## and never leads a five. Emily adds the crib to that, for herself or
## against her, and weighs what each card lets the other side score.


func choose(view: DuelView) -> DuelChoice:
	var seen: CribbageView = view as CribbageView
	match seen.phase:
		CribbageGame.LAY_AWAY:
			return _lay_away(seen)
		CribbageGame.PLAY:
			return _play(seen)
	var move: DuelMove = DuelMove.of(CribbageGame.COUNT)
	var is_crib: bool = not seen.crib.is_empty()
	var cards: Array[PlayingCard] = seen.crib if is_crib else seen.laid_by(seen.side)
	var count: CribbageCount = CribbageCount.of(cards, seen.starter, is_crib)
	move.amount = count.total
	return DuelChoice.of(move, &"count", count.spoken())


func _lay_away(seen: CribbageView) -> DuelChoice:
	var mine: bool = seen.dealer == seen.side
	var keep: CribbageKeep
	var choice: DuelChoice
	if character == Duel.Character.JAMES:
		keep = _keep_as_it_lies(seen.hand)
		choice = DuelChoice.of(
			_away_move(keep),
			&"keep_points",
			(
				"Keeping %s holds %s before the starter is even turned."
				% [
					DuelText.ranks(keep.kept),
					DuelText.points(CribbageCount.points_of(keep.kept, null, false))
				]
			)
		)
	elif character == Duel.Character.WILLIAM:
		keep = CribbageKeep.all_of(seen.hand, mine, false)[0]
		choice = DuelChoice.of(
			_away_move(keep),
			&"keep_mean",
			(
				"Over the 46 starters that may come, %s averages %s. No other four does better."
				% [DuelText.ranks(keep.kept), DuelText.average(keep.hand_mean)]
			)
		)
	else:
		keep = CribbageKeep.all_of(seen.hand, mine)[0]
		choice = DuelChoice.of(
			_away_move(keep),
			&"keep_and_crib",
			(
				"%s averages %s over the 46 starters. %s-%s in %s crib is worth about %s %s."
				% [
					DuelText.ranks(keep.kept),
					DuelText.average(keep.hand_mean),
					DuelText.rank_label(keep.away[0]),
					DuelText.rank_label(keep.away[1]),
					"the dealer’s own" if mine else "the other side’s",
					DuelText.average(keep.crib_mean),
					"more" if mine else "to them"
				]
			)
		)
	choice.cards = keep.kept
	choice.notable = true
	return choice


static func _away_move(keep: CribbageKeep) -> DuelMove:
	return DuelMove.of(CribbageGame.LAY_AWAY, null, keep.away)


static func _keep_as_it_lies(six: Array[PlayingCard]) -> CribbageKeep:
	var best: CribbageKeep
	var best_points: int = -1
	for first: int in range(six.size()):
		for second: int in range(first + 1, six.size()):
			var keep: CribbageKeep = CribbageKeep.new()
			keep.away = [six[first], six[second]]
			for card: PlayingCard in six:
				if not keep.away.has(card):
					keep.kept.append(card)
			var points: int = CribbageCount.points_of(keep.kept, null, false)
			if points > best_points:
				best = keep
				best_points = points
	return best


func _play(seen: CribbageView) -> DuelChoice:
	var open: Array[PlayingCard] = seen.open_cards()
	var options: Array[PlayingCard] = []
	for card: PlayingCard in seen.hand:
		if seen.count + DuelGame.pips(card) <= CribbagePeg.LIMIT:
			options.append(card)
	var best: PlayingCard
	var best_value: float = -INF
	var best_risk: float = 0.0
	for card: PlayingCard in options:
		var laid: Array[PlayingCard] = DuelGame.with_card(open, card)
		var value: float = CribbagePeg.of(laid).points
		var risk: float = 0.0
		if character == Duel.Character.EMILY:
			risk = risk_after(seen, card)
		elif character == Duel.Character.WILLIAM:
			var sum: int = CribbagePeg.total(laid)
			if sum == 5 or sum == 21:
				risk = 0.8
		value -= risk
		# Between equals, lay the higher card and keep the small ones, which
		# still fit when the count is high.
		value += DuelGame.pips(card) * 0.01
		if value > best_value:
			best = card
			best_value = value
			best_risk = risk
	var move: DuelMove = DuelMove.of(CribbageGame.PLAY, best)
	if options.size() == 1:
		return DuelChoice.of(move, &"forced", "No other card fits under 31.")
	var peg: CribbagePeg = CribbagePeg.of(DuelGame.with_card(open, best))
	var choice: DuelChoice
	var refused: String = _refused_points(open, options, peg.points)
	if peg.points > 0:
		choice = DuelChoice.of(move, &"take_points", "%s." % DuelText.capital(peg.text()))
		choice.cards = peg.cards
	elif character == Duel.Character.EMILY:
		choice = DuelChoice.of(
			move,
			&"least_risk",
			(
				"%s At %d %s leaves %s."
				% [
					refused,
					CribbagePeg.total(DuelGame.with_card(open, best)),
					HeartsRuleText.card_phrase(best),
					_reply_words(best_risk)
				]
			)
		)
	elif open.is_empty() and character == Duel.Character.WILLIAM:
		choice = DuelChoice.of(
			move,
			&"safe_lead",
			"A lead of anything but a five gives nobody a quick fifteen with a ten card."
		)
		if DuelGame.pips(best) == 5:
			choice.why = "There is nothing but fives to lead."
	else:
		choice = DuelChoice.of(
			move,
			&"keep_small",
			"No points to take. The big card goes first and the small ones stay."
		)
	return choice


## "No points to take.", or which card would have scored and was not laid.
static func _refused_points(
	open: Array[PlayingCard], options: Array[PlayingCard], taken: int
) -> String:
	for card: PlayingCard in options:
		var points: int = CribbagePeg.of(DuelGame.with_card(open, card)).points
		if points > taken:
			return (
				"%s would score %s now but invites more in return."
				% [DuelText.capital(HeartsRuleText.card_phrase(card)), DuelText.points(points)]
			)
	return "No points to take."


static func _reply_words(risk: float) -> String:
	if risk < 0.35:
		return "little for a reply"
	return "a reply worth about %s on average" % DuelText.points(roundi(risk + 0.15))


## What the other side scores with its next card on average, if it lays the
## best of what it may hold. An estimate: every unseen card is taken to be
## equally likely in that hand. Only one card is laid, so the best reply is
## counted first and a lesser one only when that one is not held.
static func risk_after(seen: CribbageView, card: PlayingCard) -> float:
	var laid: Array[PlayingCard] = DuelGame.with_card(seen.open_cards(), card)
	var known: Array[PlayingCard] = seen.hand + seen.away
	if seen.starter != null:
		known.append(seen.starter)
	for each: CribbageView.Laid in seen.laid:
		known.append(each.card)
	var unseen: int = 0
	var left: Dictionary[int, int] = {}
	var sample: Dictionary[int, PlayingCard] = {}
	for each: PlayingCard in PlayingCard.deck():
		if not known.has(each):
			unseen += 1
			left[DuelGame.order(each)] = left.get(DuelGame.order(each), 0) + 1
			sample[DuelGame.order(each)] = each
	var total: int = CribbagePeg.total(laid)
	var gains: Dictionary[int, int] = {}
	for order: int in left:
		var reply: PlayingCard = sample[order]
		if total + DuelGame.pips(reply) > CribbagePeg.LIMIT:
			continue
		var gain: int = CribbagePeg.of(DuelGame.with_card(laid, reply)).points
		if gain > 0:
			gains[order] = gain
	var by_gain: Array[int] = gains.keys()
	by_gain.sort_custom(func(a: int, b: int) -> bool: return gains[a] > gains[b])
	var risk: float = 0.0
	var not_yet: float = 1.0
	for order: int in by_gain:
		var held: float = 1.0 - pow(1.0 - float(left[order]) / unseen, seen.other_count)
		risk += gains[order] * held * not_yet
		not_yet *= 1.0 - held
	return risk
