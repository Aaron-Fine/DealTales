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


func test_emily_waits_for_gin_when_enough_cards_would_finish_the_hand() -> void:
	var emily: DuelStrategy = DuelKit.strategy(Duel.GameId.GIN, Duel.Character.EMILY)
	var seen: GinView = _discarding("2C 3C 4C 7H 7S 7D TS JS QS 9D KH")
	var here: GinOutlook = GinOutlook.new(seen)
	var finishers: Array[PlayingCard] = here.discards[0].finishers(seen)
	assert_array(Array(DuelTestSupport.ids(finishers).split(" "))).contains_exactly_in_any_order(
		["AC", "5C", "7C", "9S", "KS"]
	)
	var choice: DuelChoice = emily.choose(seen)
	assert_str(String(choice.move.kind)).is_equal("discard")
	assert_str(String(choice.reason)).is_equal("wait")
	assert_str(choice.why).starts_with("Five unseen cards would finish this hand.")
	# One good deal from losing the match, any end of the deal is welcome.
	seen.scores = [10, 90]
	assert_str(String(emily.choose(seen).move.kind)).is_equal("knock")


func test_emily_knocks_early_with_no_card_to_finish_the_hand_and_not_late() -> void:
	var emily: DuelStrategy = DuelKit.strategy(Duel.GameId.GIN, Duel.Character.EMILY)
	# Two melds and four small cards that go nowhere at once.
	var hand: String = "2C 3C 4C 7H 7S 7D AH 2D 3S 3H KH"
	var early: GinView = _discarding(hand)
	assert_array(GinOutlook.new(early).discards[0].finishers(early)).is_empty()
	assert_str(String(emily.choose(early).move.kind)).is_equal("knock")
	assert_str(String(emily.choose(_discarding(hand, "KD", 12)).move.kind)).is_equal("discard")


func test_helpful_cards_count_less_and_loose_cards_more_as_turns_go_by() -> void:
	var hand: String = "2C 3C 4C 7H 7S 7D 9H KS QD TC AC"
	var early: GinOutlook = GinOutlook.new(_discarding(hand, "KD", 31))
	var late: GinOutlook = GinOutlook.new(_discarding(hand, "KD", 11))
	var hope: DuelTechnique = GinTechniques.LiveCards.new()
	assert_float(hope.matters(early)).is_equal(1.0)
	assert_float(hope.matters(late)).is_equal(0.0)
	var weight: DuelTechnique = GinTechniques.LighterHand.new()
	assert_float(weight.matters(early)).is_equal(0.0)
	assert_float(weight.matters(late)).is_greater(2.0)


func test_a_rank_they_let_go_is_an_echo_until_they_collect_near_it() -> void:
	var seen: GinView = _discarding("2C 3C 4C 7H 7S 7D 9H KS QD TC AC")
	seen.other_let_go = DuelTestSupport.cards("9D")
	var here: GinOutlook = GinOutlook.new(seen)
	assert_bool(here.discard(_of(here, "9H")).is_echo(seen)).is_true()
	assert_bool(here.discard(_of(here, "KS")).is_echo(seen)).is_false()
	seen.other_took = DuelTestSupport.cards("8H")
	assert_bool(here.discard(_of(here, "9H")).is_echo(seen)).is_false()


func test_the_quick_cost_is_that_of_the_best_arrangement() -> void:
	for start: int in range(150):
		var deck: Array[PlayingCard] = DealRandom.from_seed(start + 1).shuffled_deck()
		# Few ranks make many melds that compete for the same cards.
		if start % 2 == 0:
			deck = deck.filter(
				func(card: PlayingCard) -> bool: return DuelGame.order(card) in [3, 4, 5, 6]
			)
		var hand: Array[PlayingCard] = deck.slice(0, 11)
		assert_int(GinHand.cost_of(hand)).is_equal(GinHand.best(hand).deadwood)
		var can_finish: bool = false
		for discard: PlayingCard in hand:
			if GinDiscard.after(hand, discard).deadwood == 0:
				can_finish = true
				break
		assert_bool(GinHand.can_discard_for_gin(hand)).is_equal(can_finish)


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
				# It joins a meld when fewer pips stay loose than it brings along.
				var next: int = GinHand.best(DuelGame.with_card(rest, card)).deadwood
				if next < each.deadwood + DuelGame.pips(card):
					slow.append(card)
			assert_array(each.helpers(seen)).is_equal(slow)


func test_gin_finisher_can_require_a_costlier_single_discard_than_two_loose_aces() -> void:
	var seen: GinView = _discarding("AC AD AH 2C 2D 2H 2S 3C KS KH 8D", "9D")
	var here: GinOutlook = GinOutlook.new(seen)
	var option: GinDiscard = here.discard(_of(here, "8D"))
	# With KD the cheapest arrangement leaves AD and AH. Discarding 3C
	# instead keeps three aces, four twos and three kings for gin.
	var drawn: Array[PlayingCard] = DuelTestSupport.cards("AC AD AH 2C 2D 2H 2S 3C KS KH KD")
	assert_int(GinHand.best(drawn).loose.size()).is_equal(2)
	assert_int(GinDiscard.after(drawn, DuelTestSupport.card("3C")).deadwood).is_equal(0)
	assert_bool(option.finishers(seen).has(DuelTestSupport.card("KD"))).is_true()
	seen.other_took = DuelTestSupport.cards("KD")
	assert_bool(option.finishers(seen).has(DuelTestSupport.card("KD"))).is_false()
