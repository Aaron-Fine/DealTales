# SPDX-License-Identifier: MPL-2.0
class_name GinJudge
extends DuelJudge
## Judges what the learner lets go: a meld broken by mistake, a meld left
## lying on the pile, or a discard that kept clearly more ways to improve
## than any other card of the same cost.

const CLEARLY_MORE: int = 3
const DEAR: int = 5


func judge(view: DuelView, move: DuelMove) -> DuelVerdict:
	var seen: GinView = view as GinView
	if move.kind == GinGame.PASS or move.kind == GinGame.STOCK:
		return _judge_draw(seen)
	if move.kind == GinGame.DISCARD:
		return _judge_discard(seen, move.card)
	return DuelVerdict.none()


func _judge_draw(seen: GinView) -> DuelVerdict:
	if seen.stock_only:
		return DuelVerdict.none()
	var meld: Array[PlayingCard] = GinStrategy.gain_from(seen, seen.top())
	if meld.is_empty():
		return DuelVerdict.none()
	return DuelVerdict.of(
		DuelVerdict.Kind.REMARK,
		&"left_meld",
		(
			"%s would have made a meld with your hand: %s."
			% [DuelText.capital(HeartsRuleText.card_phrase(seen.top())), DuelText.list(meld)]
		)
	)


func _judge_discard(seen: GinView, card: PlayingCard) -> DuelVerdict:
	var options: Array[GinDiscard] = GinDiscard.all_of(seen)
	var chosen: GinDiscard
	var equals: Array[GinDiscard] = []
	for each: GinDiscard in options:
		if each.card == card:
			chosen = each
	if chosen.in_meld and chosen.deadwood - options[0].deadwood >= DEAR:
		return (
			DuelVerdict
			. of(
				DuelVerdict.Kind.REMARK,
				&"broke_meld",
				(
					"%s was part of a meld. Your loose cards now cost %d. Letting %s go would have left %d."
					% [
						DuelText.capital(HeartsRuleText.card_phrase(card)),
						chosen.deadwood,
						HeartsRuleText.card_phrase(options[0].card),
						options[0].deadwood
					]
				)
			)
		)
	if chosen.deadwood != options[0].deadwood:
		return DuelVerdict.none()
	for each: GinDiscard in options:
		if each != chosen and each.deadwood == chosen.deadwood and not each.in_meld:
			equals.append(each)
	if equals.is_empty() or chosen.in_meld:
		return DuelVerdict.none()
	var mine: int = chosen.helpers(seen).size()
	var next: int = 0
	for each: GinDiscard in equals:
		next = maxi(next, each.helpers(seen).size())
	if mine - next < CLEARLY_MORE:
		return DuelVerdict.none()
	return (
		DuelVerdict
		. of(
			DuelVerdict.Kind.PRAISE,
			&"kept_chances",
			(
				"%s unseen cards still help your hand. Any other discard as cheap would have kept %s at most."
				% [DuelText.capital(DuelText.number(mine)), str(next)]
			)
		)
	)
