# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Captures, builds and the score, from arranged tables.


func _check(game: CassinoGame, move: DuelMove) -> String:
	var answer: DuelCheck = game.check(Duel.Seat.LEARNER, move)
	return "yes" if answer.allowed else String(answer.reason)


## The plan's fixture. An eight takes the eight, 3+5 and leaves the two,
## or any part of that.
func test_an_eight_takes_an_eight_and_a_three_with_a_five() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("8H", "KC", "8S 3H 5D 2C")
	var takes: Array[String] = []
	for move: DuelMove in game.legal_moves():
		if move.kind == CassinoGame.TAKE:
			takes.append(DuelTestSupport.ids(DuelGame.by_rank(move.cards)))
	assert_array(takes).contains_exactly_in_any_order(["8S", "3H 5D", "3H 5D 8S"])
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(CassinoGame.TAKE, "8H", "8S 3H 5D"))
	assert_int(game._taken[0].size()).is_equal(4)
	assert_str(DuelTestSupport.ids(game._loose)).is_equal("2C")


func test_a_refused_take_says_what_the_cards_add_up_to() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("8H 4C", "KC", "8S 3H 5D 2C")
	var move: DuelMove = DuelTestSupport.move(CassinoGame.TAKE, "8H", "5D 2C")
	assert_str(_check(game, move)).is_equal("wrong_sum")
	assert_str(game.check(Duel.Seat.LEARNER, move).text).contains("add up to 7, not 8")


func test_a_picture_takes_one_of_its_rank_unless_the_rule_says_all() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("QH 5C", "KC", "QS QD 2C")
	var both: DuelMove = DuelTestSupport.move(CassinoGame.TAKE, "QH", "QS QD")
	assert_str(_check(game, both)).is_equal("picture_one")
	game.rules.choose(CassinoGame.PICTURES, 1)
	assert_str(_check(game, both)).is_equal("yes")
	assert_str(_check(game, DuelTestSupport.move(CassinoGame.TAKE, "QH", "2C"))).is_equal(
		"picture_matches"
	)


func _build(card: String, on: String, value: int, raised: Array[int] = []) -> DuelMove:
	var move: DuelMove = DuelTestSupport.move(CassinoGame.BUILD, card, on)
	move.amount = value
	move.builds = raised
	return move


func test_a_build_needs_the_card_that_takes_it() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("3H 8C 4D", "KC 5S", "5D 2C")
	assert_str(_check(game, _build("3H", "5D", 8))).is_equal("yes")
	assert_str(_check(game, _build("4D", "5D", 9))).is_equal("no_card_for_build")
	game.commit(Duel.Seat.LEARNER, _build("3H", "5D", 8))
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(CassinoGame.TRAIL, "KC"))
	# The owner may not leave a card, nor spend the eight on something else.
	assert_str(_check(game, DuelTestSupport.move(CassinoGame.TRAIL, "4D"))).is_equal("owns_build")
	var take: DuelMove = DuelTestSupport.move(CassinoGame.TAKE, "8C")
	take.builds = [1]
	assert_str(_check(game, take)).is_equal("yes")


func test_the_other_side_may_raise_a_single_build_and_not_a_multiple() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("3H 8C", "AS 9D 2S", "5D 6C")
	game.commit(Duel.Seat.LEARNER, _build("3H", "5D", 8))
	var raise: DuelMove = _build("AS", "", 9, [1])
	assert_bool(game.check(Duel.Seat.OPPONENT, raise).allowed).is_true()
	game.commit(Duel.Seat.OPPONENT, raise)
	var build: CassinoBuild = (game.view(Duel.Seat.LEARNER) as CassinoView).builds[0]
	assert_int(build.value).is_equal(9)
	assert_int(build.owner).is_equal(Duel.Seat.OPPONENT)
	assert_int(build.cards().size()).is_equal(3)
	var again: CassinoGame = DuelTestSupport.cassino("3H 8C", "AS 9D", "5D 6C 2C")
	again.commit(Duel.Seat.LEARNER, _build("3H", "5D 6C 2C", 8))
	assert_str(String(again.check(Duel.Seat.OPPONENT, _build("AS", "", 9, [1])).reason)).is_equal(
		"build_fixed"
	)


func test_a_raise_may_take_in_groups_of_the_new_number_and_no_other_card() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("4D 3S", "2S 9C TC", "2D 9H AC")
	game._hands[0].append(DuelTestSupport.card("7S"))
	game.commit(Duel.Seat.LEARNER, _build("4D", "2D AC", 7))
	# The two makes nine of the seven, and the nine on the table joins it.
	var joined: DuelMove = _build("2S", "9H", 9, [1])
	assert_bool(game.check(Duel.Seat.OPPONENT, joined).allowed).is_true()
	# Ten would need a card of the table to raise the build.
	game._loose.append(DuelTestSupport.card("AD"))
	var borrowed: DuelMove = _build("2S", "AD", 10, [1])
	assert_bool(game.check(Duel.Seat.OPPONENT, borrowed).allowed).is_false()
	game.commit(Duel.Seat.OPPONENT, joined)
	assert_int(game._builds.size()).is_equal(1)
	assert_bool(game._builds[0].is_multiple()).is_true()
	assert_int(game._builds[0].cards().size()).is_equal(5)


func test_either_side_may_add_to_a_build_of_the_same_number() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("4D 9S 2C", "6D 9D 9C", "5H 3C")
	game.commit(Duel.Seat.LEARNER, _build("4D", "5H", 9))
	game.commit(Duel.Seat.OPPONENT, _build("6D", "3C", 9))
	assert_int(game._builds.size()).is_equal(1)
	assert_int(game._builds[0].owner).is_equal(Duel.Seat.OPPONENT)
	assert_int(game._builds[0].groups.size()).is_equal(2)
	# It is the other side's now, so the learner may leave a card.
	assert_str(_check(game, DuelTestSupport.move(CassinoGame.TRAIL, "2C"))).is_equal("yes")
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(CassinoGame.TRAIL, "2C"))
	# A nine alone may join it while another nine is kept.
	game.commit(Duel.Seat.OPPONENT, _build("9D", "", 9))
	assert_int(game._builds[0].cards().size()).is_equal(5)


func test_a_card_may_be_left_though_it_could_take() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("8H 2C", "KC", "8S")
	assert_str(_check(game, DuelTestSupport.move(CassinoGame.TRAIL, "8H"))).is_equal("yes")


func test_clearing_the_table_is_a_sweep_and_the_last_taker_gets_the_rest() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("8H", "KC", "3H 5D")
	game._deck = []
	var events: Array[DuelEvent] = game.commit(
		Duel.Seat.LEARNER, DuelTestSupport.move(CassinoGame.TAKE, "8H", "3H 5D")
	)
	assert_array(DuelTestSupport.kinds(events)).is_equal([&"take", &"sweep"])
	var last: Array[DuelEvent] = game.commit(
		Duel.Seat.OPPONENT, DuelTestSupport.move(CassinoGame.TRAIL, "KC")
	)
	assert_array(DuelTestSupport.kinds(last)).is_equal([&"trail", &"last_cards", &"tally"])
	assert_int(last[1].side).is_equal(Duel.Seat.LEARNER)
	# Cards 3 and a sweep 1. No spade was taken by either side.
	assert_array(game.scores).is_equal([4, 0])


func test_the_owner_takes_a_build_with_everything_else_that_matches() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("3H 8C", "KC QC", "5D 6C 2C")
	game.commit(Duel.Seat.LEARNER, _build("3H", "5D", 8))
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(CassinoGame.TRAIL, "KC"))
	var take: DuelMove = DuelTestSupport.move(CassinoGame.TAKE, "8C", "6C 2C")
	take.builds = [1]
	assert_str(_check(game, take)).is_equal("yes")
	game.commit(Duel.Seat.LEARNER, take)
	(
		assert_str(DuelTestSupport.ids(DuelGame.by_rank(DuelTestSupport.as_cards(game._taken[0]))))
		. is_equal("2C 3H 5D 6C 8C")
	)
	assert_str(DuelTestSupport.ids(game._loose)).is_equal("KC")


func test_a_sweep_can_be_worth_nothing() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("8H 2C", "KC QC", "3H 5D")
	game.rules.choose(CassinoGame.SWEEPS, 0)
	var events: Array[DuelEvent] = game.commit(
		Duel.Seat.LEARNER, DuelTestSupport.move(CassinoGame.TAKE, "8H", "3H 5D")
	)
	assert_array(DuelTestSupport.kinds(events)).is_equal([&"take"])


func test_the_eleven_points_of_a_deal() -> void:
	var mine: Array[PlayingCard] = DuelTestSupport.cards("TD 2S AS AC AD")
	var theirs: Array[PlayingCard] = DuelTestSupport.rest_of_deck(mine)
	var tally: CassinoTally = CassinoTally.of([mine, theirs], [2, 0], true)
	# Big 2, little 1, three aces 3, two sweeps 2, against cards 3,
	# spades 1 and an ace 1.
	assert_array(tally.totals).is_equal([8, 5])
	assert_int(CassinoTally.of([mine, theirs], [2, 0], false).totals[0]).is_equal(6)


func test_level_piles_earn_nothing_for_most_cards() -> void:
	var deck: Array[PlayingCard] = PlayingCard.deck()
	var tally: CassinoTally = CassinoTally.of([deck.slice(0, 26), deck.slice(26)], [0, 0], true)
	assert_array(tally.lines[0].points).is_equal([0, 0])


func test_level_scores_past_the_target_play_on() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("8H", "KC", "3H 5D")
	game._deck = []
	game.scores = [18, 22]
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(CassinoGame.TAKE, "8H", "3H 5D"))
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(CassinoGame.TRAIL, "KC"))
	assert_array(game.scores).is_equal([22, 22])
	assert_bool(game.is_match_over()).is_false()
	assert_bool(game.is_deal_over()).is_true()


func test_a_strategy_takes_big_cassino_when_it_can() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("TC 3H 4S KS", "5C 6C 7D 8D", "TD 9H 2C QH")
	for character: Duel.Character in [Duel.Character.WILLIAM, Duel.Character.EMILY]:
		var strategy: DuelStrategy = DuelKit.strategy(Duel.GameId.CASSINO, character)
		var move: DuelMove = strategy.choose(game.view(Duel.Seat.LEARNER)).move
		assert_str(String(move.card.id)).is_equal("TC")
		assert_bool(move.cards.has(DuelTestSupport.card("TD"))).is_true()


## Nineteen small cards allow tens of thousands of captures. The players
## still answer, and the largest capture is among those they look at.
func test_a_crowded_table_is_answered_without_trying_everything() -> void:
	var game: CassinoGame = DuelTestSupport.cassino(
		"TS 9S 8S 7S", "KC", "AC AD AH 2C 2D 2H 3C 3D 3H 4C 4D 4H 5C 5D 6C 6D 7C 8C 9C"
	)
	var groups: Array[Array] = CassinoSums.groups_of(game._loose, 10)
	var unions: Array[Array] = CassinoSums.unions(groups)
	assert_int(unions.size()).is_between(100, CassinoSums.MOST_UNIONS + 1)
	var most: int = 0
	for union: Array in unions:
		most = maxi(most, union.size())
	assert_int(most).is_greater(10)
	for who: Duel.Character in Duel.characters():
		var player: DuelStrategy = DuelKit.strategy(Duel.GameId.CASSINO, who)
		var choice: DuelChoice = player.choose(game.view(Duel.Seat.LEARNER))
		assert_str(_check(game, choice.move)).is_equal("yes")
