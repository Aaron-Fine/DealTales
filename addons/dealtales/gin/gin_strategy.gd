# SPDX-License-Identifier: MPL-2.0
class_name GinStrategy
extends DuelStrategy
## Three ways to play Gin Rummy.
##
## James lets the dearest loose card go and knocks as soon as he may.
## William keeps cards that have a partner. Emily counts the unseen cards
## that would still help her and watches what the other side picks up.

## How many of the cheapest discards Emily weighs.
const WEIGHED: int = 4
## From here on the deal may end before the next turn. It ends with two cards
## in the stock.
const LAST_TURNS: int = 4


func choose(view: DuelView) -> DuelChoice:
	var seen: GinView = view as GinView
	if seen.phase == GinGame.DISCARD:
		return _let_go(seen)
	return _draw(seen)


func _draw(seen: GinView) -> DuelChoice:
	var top: PlayingCard = seen.top()
	var refuse: StringName = GinGame.PASS if seen.phase == GinGame.UPCARD else GinGame.STOCK
	if seen.stock_only:
		return DuelChoice.of(
			DuelMove.of(GinGame.STOCK), &"forced", "Both sides passed the first card."
		)
	var meld: Array[PlayingCard] = gain_from(seen, top)
	var choice: DuelChoice
	if not meld.is_empty():
		choice = DuelChoice.of(
			DuelMove.of(GinGame.TAKE),
			&"take_meld",
			(
				"%s makes a meld: %s."
				% [DuelText.capital(HeartsRuleText.card_phrase(top)), DuelText.list(meld)]
			)
		)
		choice.cards = meld
		return choice
	var melds: bool = not GinHand.best(DuelGame.with_card(seen.hand, top)).meld_of(top).is_empty()
	choice = DuelChoice.of(
		DuelMove.of(refuse),
		&"leave_card",
		(
			(
				"%s would make a meld but leave the hand no cheaper."
				if melds
				else "%s completes no meld, and taking it would show what this hand is after."
			)
			% DuelText.capital(HeartsRuleText.card_phrase(top))
		)
	)
	choice.cards = [top]
	return choice


## The meld the card on the pile would complete, when taking it makes the
## hand cheaper. Else nothing.
static func gain_from(seen: GinView, top: PlayingCard) -> Array[PlayingCard]:
	var none: Array[PlayingCard] = []
	var with_top: GinHand = GinHand.best(DuelGame.with_card(seen.hand, top))
	var meld: Array[PlayingCard] = with_top.meld_of(top)
	if meld.is_empty():
		return none
	var now: int = GinHand.best(seen.hand).deadwood
	var dearest: int = 0
	for card: PlayingCard in with_top.loose:
		dearest = maxi(dearest, DuelGame.pips(card))
	return meld if with_top.deadwood - dearest < now or with_top.deadwood == 0 else none


func _let_go(seen: GinView) -> DuelChoice:
	var ranked: Array[GinDiscard] = GinDiscard.all_of(seen)
	var pick: GinDiscard = ranked[0]
	var why: String = ""
	var key: StringName = &"dearest_loose"
	match character:
		Duel.Character.JAMES:
			why = (
				"%s is in no meld and costs %d. The dearest loose card goes first."
				% [DuelText.capital(HeartsRuleText.card_phrase(pick.card)), pick.pips()]
			)
		Duel.Character.WILLIAM:
			pick = _with_fewest_partners(seen, ranked)
			key = &"no_partner"
			why = (
				"%s has %s here to grow a meld with, and it costs %d."
				% [
					DuelText.capital(HeartsRuleText.card_phrase(pick.card)),
					DuelText.count_of(pick.partners(seen.hand), "partner"),
					pick.pips()
				]
			)
		Duel.Character.EMILY:
			pick = _most_helped(seen, ranked)
			key = &"most_helped"
			why = (
				"Without %s, %s would still help this hand."
				% [
					HeartsRuleText.card_phrase(pick.card),
					DuelText.count_of(pick.helpers(seen).size(), "unseen card")
				]
			)
			if pick.danger(seen) == 0 and not seen.other_took.is_empty():
				why += " It fits nothing the other side has picked up."
	if pick.in_meld:
		key = &"spare_of_meld"
		why = "Every card is in a meld. This one can be spared."
	var knock: DuelMove = _knock_move(seen, pick, ranked)
	var choice: DuelChoice
	if knock != null:
		var left: int = GinDiscard.after(seen.hand, knock.card).deadwood
		choice = DuelChoice.of(
			knock,
			&"gin" if left == 0 else &"knock",
			(
				"Nothing is left loose. That is gin."
				if left == 0
				else (
					"The loose cards cost only %d. Knocking now gives the other side no more turns."
					% left
				)
			)
		)
		choice.notable = true
	else:
		choice = DuelChoice.of(DuelMove.of(GinGame.DISCARD, pick.card), key, why)
	choice.cards = [choice.move.card]
	return choice


## James knocks as soon as he may. William wants a cheap hand once the
## deal is old. Emily the same, and sooner against somebody who has
## picked up a good deal.
func _knock_move(seen: GinView, pick: GinDiscard, ranked: Array[GinDiscard]) -> DuelMove:
	var cheapest: GinDiscard = ranked[0]
	if cheapest.deadwood == 0:
		return DuelMove.of(GinGame.KNOCK, cheapest.card)
	var card: GinDiscard = pick if pick.deadwood <= seen.limit else cheapest
	if card.deadwood > seen.limit:
		return null
	if character != Duel.Character.JAMES:
		var turns: int = 31 - seen.stock_count
		var enough: int = 10 if turns < 14 else 6
		# With the stock down to its last cards nobody scores. Any knock that
		# may win is better than that.
		if seen.stock_count <= LAST_TURNS:
			enough = seen.limit
		elif character == Duel.Character.EMILY and seen.other_took.size() >= 2:
			enough -= 3
		card = cheapest
		if card.deadwood > enough:
			return null
	return DuelMove.of(GinGame.KNOCK, card.card)


static func _with_fewest_partners(seen: GinView, ranked: Array[GinDiscard]) -> GinDiscard:
	var pick: GinDiscard = ranked[0]
	var least: float = INF
	for each: GinDiscard in ranked:
		var cost: float = each.deadwood + 3.0 * each.partners(seen.hand)
		if cost < least:
			least = cost
			pick = each
	return pick


static func _most_helped(seen: GinView, ranked: Array[GinDiscard]) -> GinDiscard:
	var pick: GinDiscard = ranked[0]
	var most: float = -INF
	for each: GinDiscard in ranked.slice(0, WEIGHED):
		var value: float = each.helpers(seen).size() * 0.9 - each.deadwood - each.danger(seen) * 2.0
		if value > most:
			most = value
			pick = each
	return pick
