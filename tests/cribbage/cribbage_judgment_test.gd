# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## What the characters lay away and play, and what the judge says of it.


func _view(hand: String, learner_deals: bool) -> CribbageView:
	var game: CribbageGame = DuelTestSupport.cribbage(
		hand, "2C 3C 9C 9D QD KD", "8S", learner_deals
	)
	game._turn = Duel.Seat.LEARNER
	return game.view(Duel.Seat.LEARNER) as CribbageView


## The plan's fixture: all 15 keeps against all 46 cuts. Checked against a
## count written out again here from the slow counter.
func test_every_keep_is_weighed_against_every_cut() -> void:
	var seen: CribbageView = _view("4H 5H 6S 6D JC KS", true)
	var keeps: Array[CribbageKeep] = CribbageKeep.all_of(seen.hand, true)
	assert_int(keeps.size()).is_equal(15)
	var cuts: Array[PlayingCard] = DuelTestSupport.rest_of_deck(seen.hand)
	assert_int(cuts.size()).is_equal(46)
	for keep: CribbageKeep in keeps:
		var sum: int = 0
		for cut: PlayingCard in cuts:
			sum += CribbageCount.of(keep.kept, cut, false).total
		assert_float(keep.hand_mean).is_equal_approx(sum / 46.0, 0.0001)
	assert_str(DuelTestSupport.ids(keeps[0].kept)).is_equal("4H 5H 6S 6D")


func test_emily_gives_no_five_to_the_other_crib() -> void:
	var emily: DuelStrategy = DuelKit.strategy(Duel.GameId.CRIBBAGE, Duel.Character.EMILY)
	var choice: DuelChoice = emily.choose(_view("5H 5S 2D 7C 9H KD", false))
	assert_bool(choice.move.cards.has(DuelTestSupport.card("5H"))).is_false()
	assert_bool(choice.move.cards.has(DuelTestSupport.card("5S"))).is_false()
	assert_str(choice.why).is_not_empty()


func test_a_choice_follows_from_the_view_alone() -> void:
	for character: Duel.Character in Duel.characters():
		var strategy: DuelStrategy = DuelKit.strategy(Duel.GameId.CRIBBAGE, character)
		var seen: CribbageView = _view("AH 4S 6D 7C TH KD", false)
		assert_str(strategy.choose(seen).move.fingerprint()).is_equal(
			strategy.choose(seen).move.fingerprint()
		)


func test_the_best_keep_is_praised_only_when_it_was_a_find() -> void:
	var judge: DuelJudge = DuelKit.judge(Duel.GameId.CRIBBAGE)
	var seen: CribbageView = _view("4H 5H 6S 6D JC KS", true)
	var keeps: Array[CribbageKeep] = CribbageKeep.all_of(seen.hand, true)
	var worst: DuelMove = DuelMove.of(CribbageGame.LAY_AWAY, null, keeps[-1].away)
	var verdict: DuelVerdict = judge.judge(seen, worst)
	assert_int(verdict.kind).is_not_equal(DuelVerdict.Kind.PRAISE)
