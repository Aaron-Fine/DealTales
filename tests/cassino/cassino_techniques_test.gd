# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## What each Cassino technique makes of a table arranged for it.


func _outlook(game: CassinoGame) -> CassinoOutlook:
	return CassinoOutlook.new(game.view(Duel.Seat.LEARNER) as CassinoView)


## The value of the first move of this kind with this card.
func _value(idea: DuelTechnique, here: CassinoOutlook, kind: StringName, card: String) -> float:
	for move: DuelMove in here.moves:
		if move.kind == kind and move.card.id == StringName(card):
			return idea.value(here, move) * idea.matters(here)
	fail("There is no such move.")
	return 0.0


func test_a_twin_in_the_hand_makes_a_card_worth_leaving() -> void:
	var here: CassinoOutlook = _outlook(DuelTestSupport.cassino("8C 8D KH 3S", "AC", "QH JD"))
	var idea: DuelTechnique = CassinoTechniques.LeaveATwin.new()
	assert_float(_value(idea, here, CassinoGame.TRAIL, "8C")).is_greater(0.0)
	assert_float(_value(idea, here, CassinoGame.TRAIL, "3S")).is_equal(0.0)


func test_a_table_one_card_clears_is_not_left() -> void:
	var here: CassinoOutlook = _outlook(DuelTestSupport.cassino("4C KH", "AC", "3H"))
	var idea: DuelTechnique = CassinoTechniques.NoSweep.new()
	# Four and three make seven. A king has no number and spoils the sweep.
	assert_float(_value(idea, here, CassinoGame.TRAIL, "4C")).is_less(0.0)
	assert_float(_value(idea, here, CassinoGame.TRAIL, "KH")).is_equal(0.0)


func test_cards_stop_counting_once_most_cards_is_settled() -> void:
	var idea: DuelTechnique = CassinoTechniques.CountThePiles.new()
	var game: CassinoGame = DuelTestSupport.cassino("9C KH", "AC", "9H")
	assert_float(_value(idea, _outlook(game), CassinoGame.TAKE, "9C")).is_equal_approx(0.0, 0.001)
	game._taken[0] = game._deck.slice(0, 27)
	game._deck = game._deck.slice(27)
	assert_float(_value(idea, _outlook(game), CassinoGame.TAKE, "9C")).is_less(0.0)


## The deck is out. The learner holds a king and a five, the other side a
## king and a three, and a king and the big Cassino lie there. Taking the
## king now lets the other side take nothing and last, so the learner's
## capture also wins the ten of diamonds.
func test_the_last_cards_are_counted_down() -> void:
	var game: CassinoGame = DuelTestSupport.cassino("KC 5H", "QS 3D", "KD TD")
	game._taken = [[], game._deck]
	game._deck = []
	game._last_taker = Duel.Seat.OPPONENT
	var here: CassinoOutlook = _outlook(game)
	assert_int(here.ending().size()).is_equal(here.moves.size())
	var emily: DuelStrategy = DuelKit.strategy(Duel.GameId.CASSINO, Duel.Character.EMILY)
	assert_str(String(emily.choose(here.seen).move.card.id)).is_equal("KC")
	var idea: DuelTechnique = CassinoTechniques.CountDown.new()
	var gap: float = (
		_value(idea, here, CassinoGame.TAKE, "KC") - _value(idea, here, CassinoGame.TRAIL, "KC")
	)
	# Two points for big Cassino, and two fewer for the side that had it.
	assert_float(gap).is_equal(4.0 * CassinoTechniques.CountDown.SURE)


func test_nothing_is_counted_down_while_cards_are_hidden_in_the_deck() -> void:
	var here: CassinoOutlook = _outlook(DuelTestSupport.cassino("KC", "QS", "KD TD"))
	assert_int(here.ending().size()).is_equal(0)
