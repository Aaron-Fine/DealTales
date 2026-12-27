# SPDX-License-Identifier: MPL-2.0
class_name CassinoJudge
extends DuelJudge
## Judges what the learner takes: cards the same card could have taken as
## well, a scoring card left lying, or two captures seen in one card.


func judge(view: DuelView, move: DuelMove) -> DuelVerdict:
	var seen: CassinoView = view as CassinoView
	if move.kind == CassinoGame.BUILD:
		return DuelVerdict.none()
	var got: Array[PlayingCard] = []
	if move.kind == CassinoGame.TAKE:
		got = CassinoWorth.taken_by(seen, move).slice(1)
	var best: Array[PlayingCard] = _best(seen, move.card)
	if best.size() > got.size():
		return _more(move.card, got, best)
	var points: int = CassinoWorth.points_in(got)
	if move.kind == CassinoGame.TAKE:
		points += CassinoWorth.points(move.card)
	for card: PlayingCard in seen.hand:
		var other: Array[PlayingCard] = _best(seen, card)
		var total: int = CassinoWorth.points_in(other) + CassinoWorth.points(card)
		if not other.is_empty() and total > points:
			return DuelVerdict.of(
				DuelVerdict.Kind.REMARK,
				&"left_points",
				(
					"%s could have taken %s, worth %s."
					% [
						DuelText.capital(HeartsRuleText.card_phrase(card)),
						DuelText.list(other),
						DuelText.points(total)
					]
				)
			)
	if move.kind == CassinoGame.TAKE and CassinoSums.has_number(move.card):
		var groups: Array[Array] = CassinoSums.split(move.cards, DuelGame.order(move.card))
		if groups.size() + move.builds.size() >= 2 and move.cards.size() >= 3:
			return DuelVerdict.of(
				DuelVerdict.Kind.PRAISE,
				&"joined_groups",
				(
					"%s captures with one card: every group on the table that makes %d."
					% [
						DuelText.capital(DuelText.number(groups.size() + move.builds.size())),
						DuelGame.order(move.card)
					]
				)
			)
	return DuelVerdict.none()


## The same card could have taken more.
static func _more(
	card: PlayingCard, got: Array[PlayingCard], best: Array[PlayingCard]
) -> DuelVerdict:
	if got.is_empty():
		return DuelVerdict.of(
			DuelVerdict.Kind.REMARK,
			&"could_take",
			(
				"%s could have taken %s."
				% [DuelText.capital(HeartsRuleText.card_phrase(card)), DuelText.list(best)]
			)
		)
	# "Too" is true only when nothing taken would have been given up.
	var adds: bool = got.all(func(each: PlayingCard) -> bool: return best.has(each))
	if not adds:
		return DuelVerdict.of(
			DuelVerdict.Kind.REMARK,
			&"could_take_instead",
			"The same card could have taken more: %s." % DuelText.list(best)
		)
	return DuelVerdict.of(
		DuelVerdict.Kind.REMARK,
		&"could_take_more",
		(
			"The same card could have taken %s too."
			% DuelText.list(best.filter(func(each: PlayingCard) -> bool: return not got.has(each)))
		)
	)


static func _best(seen: CassinoView, card: PlayingCard) -> Array[PlayingCard]:
	return CassinoWorth.best_take(seen.loose, seen.builds, card, seen.takes_all_pictures)
