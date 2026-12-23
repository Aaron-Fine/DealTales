# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Melds, deadwood, knocks and lay-offs, from arranged hands.

## Three melds and a loose ace: 3-4-5, 9-9-9, J-Q-K.
const LAID: String = "3C 4C 5C 9D 9H 9S JH QH KH AS"
const JUNK: String = "2D 4D 6D 8C TC QC AC 6S 8S TS"


func _best(hand: String) -> GinHand:
	return GinHand.best(DuelTestSupport.cards(hand))


## The plan's fixture. The six of hearts belongs to the run or to the
## sixes, and only one of the two readings is the cheaper.
func test_a_card_two_melds_want_goes_where_it_saves_most() -> void:
	var best: GinHand = _best("4H 5H 6H 6C 6D")
	assert_array(DuelTestSupport.group_ids(best.melds)).is_equal(["6C 6D 6H"])
	assert_int(best.deadwood).is_equal(9)


func test_a_longer_run_gives_a_card_to_a_set() -> void:
	var best: GinHand = _best("4H 5H 6H 7H 7C 7D")
	assert_array(DuelTestSupport.group_ids(best.melds)).is_equal(["4H 5H 6H", "7C 7D 7H"])
	assert_int(best.deadwood).is_equal(0)


func test_an_ace_is_low_in_a_run() -> void:
	assert_int(_best("AC 2C 3C").deadwood).is_equal(0)
	assert_int(_best("QC KC AC").deadwood).is_equal(21)


## Every way of melding, tried here without the solver's shortcuts.
func test_the_solver_finds_the_least_deadwood_there_is() -> void:
	var random: DealRandom = DealRandom.from_seed(77)
	for _index: int in range(150):
		# Few ranks, so that melds overlap.
		var pool: Array[PlayingCard] = []
		for card: PlayingCard in random.shuffled_deck():
			if DuelGame.order(card) <= 6:
				pool.append(card)
		var hand: Array[PlayingCard] = pool.slice(0, 10)
		var least: int = _least(hand)
		if GinHand.best(hand).deadwood != least:
			fail("%s should cost %d" % [DuelTestSupport.ids(hand), least])
			return


func _least(cards: Array[PlayingCard]) -> int:
	var masks: PackedInt32Array = PackedInt32Array()
	for mask: int in range(1, 1 << cards.size()):
		if _is_meld(cards, mask):
			masks.append(mask)
	var whole: int = 0
	for card: PlayingCard in cards:
		whole += DuelGame.pips(card)
	return whole - _most_saved(cards, masks, 0, 0)


func _most_saved(cards: Array[PlayingCard], masks: PackedInt32Array, start: int, used: int) -> int:
	var most: int = 0
	for index: int in range(start, masks.size()):
		if masks[index] & used == 0:
			var here: int = 0
			for each: int in range(cards.size()):
				if masks[index] & (1 << each):
					here += DuelGame.pips(cards[each])
			most = maxi(most, here + _most_saved(cards, masks, index + 1, used | masks[index]))
	return most


func _is_meld(cards: Array[PlayingCard], mask: int) -> bool:
	var ranks: Array[int] = []
	var suits: Array[int] = []
	var size: int = 0
	for index: int in range(cards.size()):
		if mask & (1 << index):
			size += 1
			var order: int = DuelGame.order(cards[index])
			if not ranks.has(order):
				ranks.append(order)
			if not suits.has(int(cards[index].suit)):
				suits.append(int(cards[index].suit))
	if size < 3:
		return false
	if ranks.size() == 1:
		return true
	return suits.size() == 1 and ranks.max() - ranks.min() == size - 1


func test_a_knock_scores_the_difference_after_the_lay_offs() -> void:
	# The other hand lays the six and seven of clubs off on 3-4-5.
	var game: GinGame = DuelTestSupport.gin(LAID, "6C 7C 2D 2H 2S QC QD QS KD 4D", "TC", "8D")
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.PASS))
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(GinGame.PASS))
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.STOCK))
	var events: Array[DuelEvent] = game.commit(
		Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.KNOCK, "8D")
	)
	assert_array(DuelTestSupport.kinds(events)).is_equal([&"knock", &"ending"])
	var end: GinEnding = events[1] as GinEnding
	assert_str(DuelTestSupport.ids(DuelGame.by_rank(end.laid_off))).is_equal("6C 7C")
	# A king and a four are left: 14 against 1.
	assert_int(end.deadwood_of(Duel.Seat.OPPONENT)).is_equal(14)
	assert_array(game.scores).is_equal([13, 0])
	# The winner of a deal deals the next.
	game.deal_next()
	assert_int(game.dealer).is_equal(Duel.Seat.LEARNER)


func test_the_other_side_level_or_lower_is_an_undercut() -> void:
	var game: GinGame = DuelTestSupport.gin(LAID, "2D 2H 2S QC QD QS 7D 7S 7C AH", "TC", "8D")
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.PASS))
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(GinGame.PASS))
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.STOCK))
	var events: Array[DuelEvent] = game.commit(
		Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.KNOCK, "8D")
	)
	assert_bool((events[1] as GinEnding).is_undercut).is_true()
	assert_array(game.scores).is_equal([0, 10])
	game.deal_next()
	assert_int(game.dealer).is_equal(Duel.Seat.OPPONENT)


func test_nothing_is_laid_off_against_gin() -> void:
	var game: GinGame = DuelTestSupport.gin(LAID, "6C 7C 2D 2H 2S QC QD QS KD 4D", "TC", "9C")
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.PASS))
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(GinGame.PASS))
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.STOCK))
	var events: Array[DuelEvent] = game.commit(
		Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.KNOCK, "AS")
	)
	assert_array(DuelTestSupport.kinds(events)).is_equal([&"gin", &"ending"])
	assert_array((events[1] as GinEnding).laid_off).is_empty()
	# 6, 7, king and four are 27, and 20 for gin.
	assert_array(game.scores).is_equal([47, 0])


func test_a_dear_hand_may_not_knock_and_is_told_the_cost() -> void:
	var game: GinGame = DuelTestSupport.gin(JUNK, LAID, "TD", "8D")
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.TAKE))
	var knock: DuelCheck = game.check(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.KNOCK, "QC"))
	assert_str(String(knock.reason)).is_equal("too_much_deadwood")
	assert_str(knock.text).contains("at most 10")
	var back: DuelCheck = game.check(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.DISCARD, "TD"))
	assert_str(String(back.reason)).is_equal("just_taken")


func test_the_options_change_what_a_knock_needs_and_what_gin_is_worth() -> void:
	for limit: int in [10, 5, 0]:
		# Loose: the seven of hearts, once the eight is let go.
		var game: GinGame = DuelTestSupport.gin(
			"3C 4C 5C 9D 9H 9S JH QH KH 7H", JUNK.replace("QC", "2H"), "TD", "8H"
		)
		game.rules.choose(GinGame.LIMIT, limit)
		game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.PASS))
		game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(GinGame.PASS))
		game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.STOCK))
		var knock: DuelMove = DuelTestSupport.move(GinGame.KNOCK, "8H")
		assert_bool(game.check(Duel.Seat.LEARNER, knock).allowed).is_equal(limit == 10)
	var rules: DuelRules = GinGame.default_rules()
	assert_array([GinGame.gin_bonus(rules), GinGame.undercut_bonus(rules)]).is_equal([20, 10])
	rules.choose(GinGame.BONUSES, GinGame.MODERN)
	assert_array([GinGame.gin_bonus(rules), GinGame.undercut_bonus(rules)]).is_equal([25, 25])


func test_the_match_ends_on_the_deal_that_reaches_the_target() -> void:
	var game: GinGame = DuelTestSupport.gin(LAID, "6C 7C 2D 2H 2S QC QD QS KD 4D", "TC", "9C")
	game.scores = [53, 99]
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.PASS))
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(GinGame.PASS))
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.STOCK))
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.KNOCK, "AS"))
	assert_array(game.scores).is_equal([100, 99])
	assert_bool(game.is_match_over()).is_true()
	assert_int(game.winner()).is_equal(Duel.Seat.LEARNER)


func test_both_passing_leaves_only_the_stock() -> void:
	var game: GinGame = DuelTestSupport.gin(JUNK, LAID, "TD")
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.PASS))
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(GinGame.PASS))
	var take: DuelCheck = game.check(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.TAKE))
	assert_str(String(take.reason)).is_equal("stock_only")


func test_two_cards_in_the_stock_end_the_deal_for_nothing() -> void:
	var game: GinGame = DuelTestSupport.gin(JUNK, LAID, "TD")
	game._stock = game._stock.slice(0, 3)
	game.phase = GinGame.DRAW
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.STOCK))
	var events: Array[DuelEvent] = game.commit(
		Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.DISCARD, "QC")
	)
	assert_array(DuelTestSupport.kinds(events)).is_equal([&"discard", &"void"])
	assert_array(game.scores).is_equal([0, 0])
	var dealt: Duel.Seat = game.dealer
	game.deal_next()
	assert_int(game.dealer).is_equal(dealt)


func test_a_stock_card_is_told_without_its_name() -> void:
	var game: GinGame = DuelTestSupport.gin(JUNK, LAID, "TD", "8D")
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.PASS))
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(GinGame.TAKE))
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(GinGame.DISCARD, "AS"))
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.STOCK))
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(GinGame.DISCARD, "QC"))
	var events: Array[DuelEvent] = game.commit(
		Duel.Seat.OPPONENT, DuelTestSupport.move(GinGame.STOCK)
	)
	assert_array(events[0].cards).is_empty()
	assert_str(events[0].text).is_equal("%opponent% draws from the stock.")
	# The learner remembers what was taken from the pile, and no more.
	var seen: GinView = game.view(Duel.Seat.LEARNER) as GinView
	assert_str(DuelTestSupport.ids(seen.other_took)).is_equal("TD")


func test_a_seen_card_is_not_let_go_to_a_hand_that_wants_it() -> void:
	# The other side took two nines, so the last nine would complete them.
	var game: GinGame = DuelTestSupport.gin(
		"2C 3C 4C 7H 7S 7D 9H KS QD TC", "9C 9D 2H 5D 6D 8H JC JD KD AC", "TD", "TH"
	)
	game.phase = GinGame.DISCARD
	game._hands[0].append(DuelTestSupport.card("TH"))
	game._stock.pop_back()
	game._took[1] = DuelTestSupport.cards("9C 9D")
	var seen: GinView = game.view(Duel.Seat.LEARNER) as GinView
	var emily: DuelStrategy = DuelKit.strategy(Duel.GameId.GIN, Duel.Character.EMILY)
	assert_str(String(emily.choose(seen).move.card.id)).is_not_equal("9H")


## The five of clubs fits the fives and the run. Only on the run does it let
## the four follow.
func test_a_card_two_melds_want_is_laid_off_where_another_can_follow() -> void:
	var melds: Array[Array] = [DuelTestSupport.cards("5D 5S 5H"), DuelTestSupport.cards("6C 7C 8C")]
	var way: GinLayOff = GinLayOff.best(DuelTestSupport.cards("5C 4C KD"), melds)
	assert_str(DuelTestSupport.ids(DuelGame.by_rank(way.laid_off))).is_equal("4C 5C")
	assert_int(way.hand.deadwood).is_equal(10)
