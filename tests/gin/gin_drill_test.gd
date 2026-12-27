# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The discards dealt out for practice, and what is said about each card.


func _emily() -> DuelProfile:
	return GinTechniques.profile(Duel.Character.EMILY)


func _discarding(eleven: String) -> GinView:
	var seen: GinView = GinView.new()
	seen.phase = GinGame.DISCARD
	seen.hand = DuelTestSupport.cards(eleven)
	seen.discards = DuelTestSupport.cards("KD")
	seen.stock_count = 28
	seen.other_count = 10
	return seen


func test_every_drill_is_a_fair_question_about_a_real_turn() -> void:
	var source: GinDrillSource = GinDrillSource.new(11)
	var about: Dictionary[StringName, bool] = {}
	for _index: int in range(8):
		var drill: GinDrill = source.next()
		about[drill.idea.key] = true
		assert_int(drill.seen.hand.size()).is_equal(11)
		assert_array(drill.seen.shown).is_empty()
		assert_bool(drill.right_cards().has(drill.best_card())).is_true()
		assert_int(drill.right_cards().size()).is_less_equal(GinDrill.MOST_RIGHT)
		assert_bool(drill.seen.hand.has(drill.best_card())).is_true()
		for card: PlayingCard in drill.seen.hand:
			if drill.discard(card) == null:
				assert_bool(card == drill.seen.just_taken).is_true()
				continue
			var why: String = drill.reason_against(card)
			assert_str(why).is_not_empty()
			assert_str(why).not_contains("%")
	assert_int(about.size()).is_greater_equal(4)


func test_a_seed_repeats_its_drills_and_another_seed_does_not() -> void:
	var seen_by: Array[String] = []
	for seed_value: int in [4, 4, 5]:
		var source: GinDrillSource = GinDrillSource.new(seed_value)
		var hands: Array[String] = []
		for _index: int in range(2):
			hands.append(source.next().seen.fingerprint())
		seen_by.append("\n".join(hands))
	assert_str(seen_by[0]).is_equal(seen_by[1])
	assert_str(seen_by[0]).is_not_equal(seen_by[2])


func test_a_missed_idea_comes_back_after_one_other() -> void:
	var source: GinDrillSource = GinDrillSource.new(6)
	var first: GinDrill = source.next()
	source.bring_back(first.idea.key)
	source.next()
	assert_str(String(source.next().idea.key)).is_equal(String(first.idea.key))


func test_a_hand_that_may_knock_or_a_turn_to_draw_is_no_drill() -> void:
	# Three melds and two low cards.
	var knocking: GinView = _discarding("2C 3C 4C 7H 7S 7D TS JS QS 2D 3H")
	assert_object(GinDrill.from_view(knocking, _emily())).is_null()
	var drawing: GinView = _discarding("2C 3C 4C 7H 7S 7D 9H KS QD TC")
	drawing.phase = GinGame.DRAW
	assert_object(GinDrill.from_view(drawing, _emily())).is_null()


func test_the_reason_against_a_card_is_true_of_that_card() -> void:
	var drill: GinDrill = GinDrill.from_view(
		_discarding("AS 2C 5D 5S 5H 6H 7S 7H 8S 9S QH"), _emily()
	)
	assert_str(String(drill.best_card().id)).is_equal("QH")
	assert_int(drill.answer(drill.best_card())).is_equal(GinDrill.Answer.BEST)
	var said: Dictionary[String, String] = {
		"AS": "The queen of hearts costs 10 if it stays loose, and the ace of spades only 1.",
		"8S": "The eight of spades is part of a meld",
	}
	for id: String in said:
		var card: PlayingCard = PlayingCard.from_id(StringName(id))
		assert_int(drill.answer(card)).is_equal(GinDrill.Answer.WORSE)
		assert_str(drill.reason_against(card)).contains(said[id])


func test_it_costs_the_most_is_only_asked_where_that_tells_the_cards_apart() -> void:
	# Queen and king of hearts cost as much as the jack and go together.
	var drill: GinDrill = GinDrill.from_view(
		_discarding("AS 3S 4D 4H 5D 5H 8C TC JD QH KH"), _emily(), &"dearest_loose"
	)
	assert_object(drill).is_null()


func test_the_planner_says_what_every_move_is_worth() -> void:
	var seen: GinView = _discarding("AS 2C 5D 5S 5H 6H 7S 7H 8S 9S QH")
	var planner: DuelPlanner = DuelPlanner.new(_emily())
	var chosen: DuelMove = planner.choose(seen).move
	var worth: Dictionary[DuelMove, float] = planner.worth(seen)
	assert_int(worth.size()).is_equal(11)
	for move: DuelMove in worth:
		if move.card == chosen.card:
			assert_float(worth[move]).is_equal(worth.values().max())
