# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The play and the show, from arranged hands.


func _peg(laid: String) -> int:
	return CribbagePeg.of(DuelTestSupport.cards(laid)).points


func test_what_a_card_pegs() -> void:
	assert_int(_peg("7C 8D")).is_equal(2)
	assert_int(_peg("7C 7D")).is_equal(2)
	assert_int(_peg("7C 7D 7H")).is_equal(6)
	assert_int(_peg("3C 3D 3H 3S")).is_equal(12)
	# 4+5+6 is fifteen and a run of three.
	assert_int(_peg("4C 6D 5H")).is_equal(5)
	assert_int(_peg("2C 4D 3H 5S")).is_equal(4)
	# The last five make a run at once, though no shorter one came before.
	assert_int(_peg("5C 2D 7H 6S 4C 3D")).is_equal(6)
	# The last three run again after a run, until a card repeats.
	assert_int(_peg("5C 3D 4H 5S")).is_equal(3)
	assert_int(_peg("5C 3D 4H 5S 4D")).is_equal(0)
	# A repeated card breaks the run.
	assert_int(_peg("4C 5D 5H 6S")).is_equal(0)
	assert_int(_peg("KC QD AH TS")).is_equal(2)
	assert_int(_peg("KC QD")).is_equal(0)


func test_a_whole_deal_from_the_crib_to_the_count() -> void:
	var game: CribbageGame = DuelTestSupport.cribbage(
		"4C 5D 6H 6S KC KD", "7C 8D 9H TS 2C 2D", "JS", false
	)
	var away: DuelMove = DuelTestSupport.move(CribbageGame.LAY_AWAY, "", "2C 2D")
	game.commit(Duel.Seat.OPPONENT, away)
	assert_int(game.view(Duel.Seat.LEARNER).other_count).is_equal(4)
	var cut: Array[DuelEvent] = game.commit(
		Duel.Seat.LEARNER, DuelTestSupport.move(CribbageGame.LAY_AWAY, "", "KC KD")
	)
	# A jack turned up is two for the dealer.
	assert_array(DuelTestSupport.kinds(cut)).is_equal([&"laid_away", &"cut", &"heels"])
	assert_array(game.scores).is_equal([0, 2])
	assert_int(game.to_act()).is_equal(Duel.Seat.LEARNER)
	_play(game, Duel.Seat.LEARNER, "4C")
	_play(game, Duel.Seat.OPPONENT, "7C")
	_play(game, Duel.Seat.LEARNER, "5D")
	# 4, 7, 5, then 9: 25 and nothing.
	_play(game, Duel.Seat.OPPONENT, "9H")
	assert_array(game.scores).is_equal([0, 2])
	# 31 with the six.
	_play(game, Duel.Seat.LEARNER, "6H")
	assert_array(game.scores).is_equal([2, 2])
	assert_int(game.to_act()).is_equal(Duel.Seat.OPPONENT)
	_play(game, Duel.Seat.OPPONENT, "TS")
	_play(game, Duel.Seat.LEARNER, "6S")
	var last: Array[DuelEvent] = _play(game, Duel.Seat.OPPONENT, "8D")
	# The last card is one for the dealer, then the hands.
	assert_array(DuelTestSupport.kinds(last)).is_equal(
		[&"play", &"go", &"show", &"show", &"show", &"deal_over"]
	)
	# Learner: 4-5-6 twice (6), 6-6 (2), 4+5+6 twice (4), jack+5 (2) = 14.
	# Dealer 7-8-9-T-J: a run of five and 7+8 = 7. Crib K K 2 2 J: 4.
	assert_array([last[2].points, last[3].points, last[4].points]).is_equal([14, 7, 4])
	assert_array(game.scores).is_equal([16, 2 + 1 + 7 + 4])
	assert_str(DuelInvariants.cards_problem(game)).is_empty()


func _play(game: CribbageGame, side: Duel.Seat, card: String) -> Array[DuelEvent]:
	var move: DuelMove = DuelTestSupport.move(CribbageGame.PLAY, card)
	assert_bool(game.check(side, move).allowed).is_true()
	return game.commit(side, move)


func test_31_is_two_points_and_a_side_that_cannot_play_says_go_once() -> void:
	var game: CribbageGame = DuelTestSupport.cribbage(
		"TC JC AC 2C QC QH", "TD JD 9D KD 4H 5H", "8S", false
	)
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(CribbageGame.LAY_AWAY, "", "4H 5H"))
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(CribbageGame.LAY_AWAY, "", "QC QH"))
	_play(game, Duel.Seat.LEARNER, "TC")
	_play(game, Duel.Seat.OPPONENT, "9D")
	# 28 after nine more: only the ace and the two still fit.
	game._hands[0].erase(DuelTestSupport.card("JC"))
	game._count = 27
	game._turn = Duel.Seat.LEARNER
	var first: Array[DuelEvent] = _play(game, Duel.Seat.LEARNER, "AC")
	assert_array(DuelTestSupport.kinds(first)).is_equal([&"play", &"says_go"])
	assert_int(first[1].side).is_equal(Duel.Seat.OPPONENT)
	assert_int(game.to_act()).is_equal(Duel.Seat.LEARNER)
	var second: Array[DuelEvent] = _play(game, Duel.Seat.LEARNER, "2C")
	# 30, and the last card is one point. “Go” is not said again.
	assert_array(DuelTestSupport.kinds(second)).is_equal([&"play", &"go", &"new_count"])
	assert_int(game.scores[0]).is_equal(1)
	assert_int(game.to_act()).is_equal(Duel.Seat.OPPONENT)
	# The learner has no card left and says nothing more.
	var alone: Array[DuelEvent] = _play(game, Duel.Seat.OPPONENT, "TD")
	assert_array(DuelTestSupport.kinds(alone)).is_equal([&"play"])
	assert_int(game.to_act()).is_equal(Duel.Seat.OPPONENT)


func test_a_card_past_31_is_refused_with_the_number() -> void:
	var game: CribbageGame = DuelTestSupport.cribbage(
		"TC JC QC KC 2S 3S", "TD JD QD 9D 4H 5H", "8S", false
	)
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(CribbageGame.LAY_AWAY, "", "4H 5H"))
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(CribbageGame.LAY_AWAY, "", "JC QC"))
	_play(game, Duel.Seat.LEARNER, "TC")
	_play(game, Duel.Seat.OPPONENT, "JD")
	_play(game, Duel.Seat.LEARNER, "2S")
	# 22 on the table and 9 fits; put 23 there instead to refuse it.
	game._count = 23
	var refused: DuelCheck = game.check(
		Duel.Seat.OPPONENT, DuelTestSupport.move(CribbageGame.PLAY, "9D")
	)
	assert_bool(refused.allowed).is_false()
	assert_str(String(refused.reason)).is_equal("over_31")
	assert_str(refused.text).contains("32")


func test_the_race_ends_the_moment_a_peg_reaches_the_target() -> void:
	var game: CribbageGame = DuelTestSupport.cribbage(
		"4C 5D 6H 6S KC KD", "7C 8D 9H TS 2C 2D", "JS", false, 31
	)
	game.scores = [30, 29]
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(CribbageGame.LAY_AWAY, "", "2C 2D"))
	var cut: Array[DuelEvent] = game.commit(
		Duel.Seat.LEARNER, DuelTestSupport.move(CribbageGame.LAY_AWAY, "", "KC KD")
	)
	assert_bool(game.is_match_over()).is_true()
	assert_array(game.scores).is_equal([30, 31])
	assert_str(String(cut[-1].kind)).is_equal("match_over")
	assert_int(game.winner()).is_equal(Duel.Seat.OPPONENT)


func test_a_loser_far_behind_is_skunked_by_name_only() -> void:
	for behind: int in [91, 90, 61, 60]:
		var game: CribbageGame = DuelTestSupport.cribbage(
			"4C 5D 6H 6S KC KD", "7C 8D 9H TS 2C 2D", "JS", false, 121
		)
		game.scores = [behind, 119]
		game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(CribbageGame.LAY_AWAY, "", "2C 2D"))
		var last: Array[DuelEvent] = game.commit(
			Duel.Seat.LEARNER, DuelTestSupport.move(CribbageGame.LAY_AWAY, "", "KC KD")
		)
		var said: String = last[-1].text
		assert_array(game.scores).is_equal([behind, 121])
		assert_bool(said.contains("skunk")).is_equal(behind <= 90)
		assert_bool(said.contains("double skunk")).is_equal(behind <= 60)


func test_a_learner_who_counts_first_scores_what_the_hand_is_worth() -> void:
	var game: CribbageGame = DuelTestSupport.cribbage(
		"4C 5D 6H 6S KC KD", "7C 8D 9H TS 2C 2D", "JS", false
	)
	game.rules.choose(CribbageGame.COUNTING, CribbageGame.YOU_COUNT)
	game.commit(Duel.Seat.OPPONENT, DuelTestSupport.move(CribbageGame.LAY_AWAY, "", "2C 2D"))
	game.commit(Duel.Seat.LEARNER, DuelTestSupport.move(CribbageGame.LAY_AWAY, "", "KC KD"))
	for card: String in ["4C", "7C", "5D", "9H", "6H", "TS", "6S", "8D"]:
		_play(game, game.to_act(), card)
	assert_str(String(game.phase)).is_equal(String(CribbageGame.SHOW))
	var earlier: int = game.scores[0]
	var said: DuelMove = DuelMove.of(CribbageGame.COUNT)
	said.amount = 9
	var events: Array[DuelEvent] = game.commit(Duel.Seat.LEARNER, said)
	var show: CribbageShow = events[0] as CribbageShow
	assert_int(show.claimed).is_equal(9)
	assert_int(show.points).is_equal(14)
	assert_int(game.scores[0]).is_equal(earlier + 14)
	assert_bool(game.is_deal_over()).is_true()


func test_a_view_holds_no_hidden_card() -> void:
	var game: CribbageGame = CribbageGame.new(CribbageGame.default_rules(), 9)
	game.deal_next()
	var seen: CribbageView = game.view(Duel.Seat.LEARNER) as CribbageView
	var earlier: String = seen.fingerprint()
	# Any other cards in the other hand and the stock look the same.
	var hidden: Array[PlayingCard] = []
	hidden.append_array(game._hands[1])
	hidden.append_array(game._deck)
	hidden.reverse()
	game._hands[1] = hidden.slice(0, 6)
	game._deck = hidden.slice(6)
	assert_str(game.view(Duel.Seat.LEARNER).fingerprint()).is_equal(earlier)
	assert_array(seen.crib).is_empty()
