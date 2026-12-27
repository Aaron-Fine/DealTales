# SPDX-License-Identifier: MPL-2.0
class_name CribbageJudge
extends DuelJudge
## Judges what the learner lays away, by the exact mean of the hand kept
## over the 46 unseen starters, and points left in the play.

## A keep this far ahead of the middle one of the fifteen was a real find.
const FIND: float = 3.0
## A keep this far behind the best is worth a remark.
const GAP: float = 1.0


func judge(view: DuelView, move: DuelMove) -> DuelVerdict:
	var seen: CribbageView = view as CribbageView
	if move.kind == CribbageGame.LAY_AWAY:
		return _judge_keep(seen, move)
	if move.kind == CribbageGame.PLAY:
		return _judge_play(seen, move)
	return DuelVerdict.none()


func _judge_keep(seen: CribbageView, move: DuelMove) -> DuelVerdict:
	var mine: bool = seen.dealer == seen.side
	var keeps: Array[CribbageKeep] = CribbageKeep.all_of(seen.hand, mine)
	var chosen: CribbageKeep
	for keep: CribbageKeep in keeps:
		if keep.away.has(move.cards[0]) and keep.away.has(move.cards[1]):
			chosen = keep
	var best: CribbageKeep = keeps[0]
	var most: float = 0.0
	for keep: CribbageKeep in keeps:
		most = maxf(most, keep.hand_mean)
	if is_equal_approx(chosen.worth, best.worth) and is_equal_approx(chosen.hand_mean, most):
		if chosen.worth - keeps[7].worth >= FIND:
			return (
				DuelVerdict
				. of(
					DuelVerdict.Kind.PRAISE,
					&"best_keep",
					(
						"%s averages %s with the starter. None of the fifteen ways to keep four does better."
						% [DuelText.ranks(chosen.kept), DuelText.average(chosen.hand_mean)]
					),
					chosen.kept
				)
			)
		return DuelVerdict.none()
	# Said only when both the exact mean and the crib estimate agree.
	if best.hand_mean - chosen.hand_mean >= GAP and best.worth - chosen.worth >= GAP:
		return DuelVerdict.of(
			DuelVerdict.Kind.REMARK,
			&"better_keep",
			(
				"%s was the better four: %s on average with the starter, against %s for yours."
				% [
					DuelText.capital(DuelText.ranks(best.kept)),
					DuelText.average(best.hand_mean),
					DuelText.average(chosen.hand_mean)
				]
			),
			chosen.kept
		)
	return DuelVerdict.none()


func _judge_play(seen: CribbageView, move: DuelMove) -> DuelVerdict:
	var open: Array[PlayingCard] = seen.open_cards()
	var best: CribbagePeg = CribbagePeg.of(DuelGame.with_card(open, move.card))
	var chosen: int = best.points
	var better: PlayingCard
	for card: PlayingCard in seen.hand:
		if seen.count + DuelGame.pips(card) > CribbagePeg.LIMIT:
			continue
		var peg: CribbagePeg = CribbagePeg.of(DuelGame.with_card(open, card))
		if peg.points > best.points:
			best = peg
			better = card
	if better == null or best.points - chosen < 2:
		return DuelVerdict.none()
	var words: String = (
		"%s would have made %s."
		% [DuelText.capital(HeartsRuleText.card_phrase(better)), best.text()]
	)
	if (
		not open.is_empty()
		and open.back().rank == better.rank
		and seen.other_count > 0
		and seen.count + 2 * DuelGame.pips(better) <= CribbagePeg.LIMIT
	):
		words += " Another card of that rank could score even more in reply."
	return DuelVerdict.of(DuelVerdict.Kind.REMARK, &"missed_peg", words)
