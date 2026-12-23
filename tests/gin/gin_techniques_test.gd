# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## What each Gin Rummy technique makes of a hand arranged for it.


## The learner to let a card go from eleven.
func _discarding(eleven: String, pile: String = "KD", stock: int = 30) -> GinView:
	var seen: GinView = GinView.new()
	seen.phase = GinGame.DISCARD
	seen.hand = DuelTestSupport.cards(eleven)
	seen.discards = DuelTestSupport.cards(pile)
	seen.stock_count = stock
	seen.other_count = 10
	return seen


func _of(here: GinOutlook, card: String, kind: StringName = GinGame.DISCARD) -> DuelMove:
	for move: DuelMove in here.moves:
		if move.kind == kind and move.card.id == StringName(card):
			return move
	fail("There is no such move.")
	return null


func test_melds_the_other_side_could_make_are_counted() -> void:
	var here: GinOutlook = GinOutlook.new(_discarding("2C 3C 4C 7H 7S 7D 9H KS QD TC AC", "KD KH"))
	# One king is left, and queen-jack of spades are both out: one run.
	assert_int(here.discard(_of(here, "KS")).uses_for_other(here.seen)).is_equal(1)
	# Three nines make three sets. The seven is held, so 8-9-10 and 9-10-J.
	assert_int(here.discard(_of(here, "9H")).uses_for_other(here.seen)).is_equal(5)
	# The two of clubs is held, so an ace has no run, and three other aces.
	assert_int(here.discard(_of(here, "AC")).uses_for_other(here.seen)).is_equal(3)


func test_dead_cards_matter_more_the_longer_a_deal_lasts() -> void:
	var idea: DuelTechnique = GinTechniques.DeadCards.new()
	var hand: String = "2C 3C 4C 7H 7S 7D 9H KS QD TC AC"
	var early: float = idea.matters(GinOutlook.new(_discarding(hand, "KD", 31)))
	var late: float = idea.matters(GinOutlook.new(_discarding(hand, "KD", 6)))
	assert_float(early).is_equal(0.0)
	assert_float(late).is_greater(0.8)


func test_a_dear_knock_is_refused_late_and_the_reason_says_so() -> void:
	# The melds leave 9 once the king is gone.
	var william: DuelStrategy = DuelKit.strategy(Duel.GameId.GIN, Duel.Character.WILLIAM)
	var hand: String = "2C 3C 4C 7H 7S 7D TS JS QS 9D KH"
	assert_str(String(william.choose(_discarding(hand, "KD", 28)).move.kind)).is_equal("knock")
	var later: DuelChoice = william.choose(_discarding(hand, "KD", 12))
	assert_str(String(later.move.kind)).is_equal("discard")
	assert_str(String(later.reason)).is_equal("wait")


func test_emily_knocks_with_less_against_somebody_who_took_cards() -> void:
	var emily: DuelStrategy = DuelKit.strategy(Duel.GameId.GIN, Duel.Character.EMILY)
	var seen: GinView = _discarding("2C 3C 4C 7H 7S 7D TS JS QS 9D KH")
	assert_str(String(emily.choose(seen).move.kind)).is_equal("knock")
	seen.other_took = DuelTestSupport.cards("5D 6D")
	assert_str(String(emily.choose(seen).move.kind)).is_equal("discard")
	# One good deal from losing the match, any end of the deal is welcome.
	seen.scores = [10, 90]
	assert_str(String(emily.choose(seen).move.kind)).is_equal("knock")


func test_the_quick_look_misses_no_card_that_helps() -> void:
	for start: int in range(12):
		var random: DealRandom = DealRandom.from_seed(start + 1)
		var deck: Array[PlayingCard] = random.shuffled_deck()
		var seen: GinView = _discarding(DuelTestSupport.ids(deck.slice(0, 11)), "")
		for each: GinDiscard in GinDiscard.all_of(seen).slice(0, 3):
			var rest: Array[PlayingCard] = seen.hand.duplicate()
			rest.erase(each.card)
			var slow: Array[PlayingCard] = []
			for card: PlayingCard in PlayingCard.deck():
				if seen.hand.has(card):
					continue
				var next: int = GinHand.best(DuelGame.with_card(rest, card)).deadwood
				if next < each.deadwood:
					slow.append(card)
			if each.deadwood > 0:
				assert_array(each.helpers(seen)).is_equal(slow)
