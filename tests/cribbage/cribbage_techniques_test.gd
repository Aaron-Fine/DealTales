# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## What each Cribbage technique makes of a position arranged for it.


func _keeping(hand: String, learner_deals: bool, learner: int = 0, other: int = 0) -> CribbageView:
	var game: CribbageGame = DuelTestSupport.cribbage(
		hand, "2C 3C 9C 9D QD KD", "8S", learner_deals
	)
	game._turn = Duel.Seat.LEARNER
	game.scores = [learner, other]
	return game.view(Duel.Seat.LEARNER) as CribbageView


## The learner to lead in the play, holding these four.
func _leading(four: String, learner: int = 0, other: int = 0) -> CribbageView:
	var seen: CribbageView = _keeping("2C 3C 9C 9D QD KD", false, learner, other)
	seen.phase = CribbageGame.PLAY
	seen.hand = DuelTestSupport.cards(four)
	seen.starter = DuelTestSupport.card("7D")
	seen.other_count = 4
	return seen


func _with_only(technique: DuelTechnique) -> DuelPlanner:
	return DuelPlanner.new(DuelProfile.new(Duel.GameId.CRIBBAGE).with_technique(technique))


func test_william_leads_a_small_card_and_says_why() -> void:
	var william: DuelStrategy = DuelKit.strategy(Duel.GameId.CRIBBAGE, Duel.Character.WILLIAM)
	var choice: DuelChoice = william.choose(_leading("4H 5S TC KH"))
	assert_str(String(choice.move.card.id)).is_equal("4H")
	assert_str(String(choice.reason)).is_equal("safe_lead")


func test_a_pair_is_led_from() -> void:
	var choice: DuelChoice = _with_only(CribbageTechniques.PairTrap.new()).choose(
		_leading("2H 6S 6D KH")
	)
	assert_str(String(choice.move.card.id)).is_equal("6S")


## Three kings would pass 31, so there is no trap to set after one of them.
func test_no_trap_is_set_that_cannot_close() -> void:
	var seen: CribbageView = _leading("2H KS KD")
	seen.laid = [CribbageView.Laid.new(Duel.Seat.OPPONENT, DuelTestSupport.card("8H"))]
	seen.count = 8
	var here: CribbageOutlook = CribbageOutlook.new(seen)
	for move: DuelMove in here.moves:
		assert_float(CribbageTechniques.PairTrap.new().value(here, move)).is_equal(0.0)


func test_the_board_turns_caution_into_chances() -> void:
	var idea: DuelTechnique = CribbageTechniques.BoardPosition.new()
	assert_float(idea.matters(CribbageOutlook.new(_leading("4H 5S TC KH", 90, 40)))).is_greater(0.0)
	assert_float(idea.matters(CribbageOutlook.new(_leading("4H 5S TC KH", 40, 90)))).is_less(0.0)


## Four to go. 5-5-J-Q is worth the most on average, but only the points
## still needed matter, so any keep that is sure of them does as well.
func test_near_the_end_a_sure_hand_beats_a_higher_average() -> void:
	var far: CribbageOutlook = CribbageOutlook.new(_keeping("4H 5H 6S 6D JC KS", false, 20))
	var near: CribbageOutlook = CribbageOutlook.new(_keeping("4H 5H 6S 6D JC KS", false, 113))
	var idea: DuelTechnique = CribbageTechniques.EnoughToWin.new()
	assert_float(idea.matters(far)).is_equal(0.0)
	assert_float(idea.matters(near)).is_equal(1.0)
	var best: DuelMove = near.moves[0]
	assert_float(near.keep(best).chance_of(8)).is_equal(1.0)
	assert_float(idea.value(near, best)).is_equal(CribbageTechniques.EnoughToWin.WIN)


func test_between_equal_keeps_the_small_cards_stay() -> void:
	var here: CribbageOutlook = CribbageOutlook.new(_keeping("AH 3S 7D 9C JH KD", false))
	var idea: DuelTechnique = CribbageTechniques.CardsForThePlay.new()
	for move: DuelMove in here.moves:
		var small: int = 0
		for id: String in ["AH", "3S"]:
			small += 1 if here.keep(move).kept.has(DuelTestSupport.card(id)) else 0
		assert_float(idea.value(here, move)).is_equal_approx(small * 0.2, 0.0001)
