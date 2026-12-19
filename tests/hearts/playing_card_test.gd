# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite


func test_deck_has_fifty_two_distinct_ids() -> void:
	var seen: Array[StringName] = []
	for suit: PlayingCard.Suit in PlayingCard.all_suits():
		for rank_value: int in range(PlayingCard.Rank.TWO, PlayingCard.Rank.ACE + 1):
			var card: PlayingCard = PlayingCard.of(suit, rank_value as PlayingCard.Rank)
			assert_bool(seen.has(card.id)).is_false()
			seen.append(card.id)
	assert_int(seen.size()).is_equal(52)


func test_same_card_is_the_same_object() -> void:
	var jack: PlayingCard = PlayingCard.of(PlayingCard.Suit.CLUBS, PlayingCard.Rank.JACK)
	assert_object(PlayingCard.from_id(&"JC")).is_same(jack)
	assert_str(String(jack.id)).is_equal("JC")
	assert_int(jack.suit).is_equal(PlayingCard.Suit.CLUBS)
	assert_int(jack.rank).is_equal(PlayingCard.Rank.JACK)


func test_unknown_id_gives_null() -> void:
	assert_object(PlayingCard.from_id(&"1C")).is_null()
	assert_object(PlayingCard.from_id(&"")).is_null()
	assert_object(PlayingCard.from_id(&"queen of spades")).is_null()


func test_penalty_cards_are_hearts_and_the_queen_of_spades() -> void:
	assert_bool(LessonTestSupport.card("QS").is_penalty_card()).is_true()
	assert_bool(LessonTestSupport.card("2H").is_penalty_card()).is_true()
	assert_bool(LessonTestSupport.card("KS").is_penalty_card()).is_false()
	assert_bool(LessonTestSupport.card("QC").is_penalty_card()).is_false()


func test_readable_names() -> void:
	assert_str(HeartsRuleText.card_name(LessonTestSupport.card("4S"))).is_equal("Four of spades")
	assert_str(HeartsRuleText.card_name(LessonTestSupport.card("TD"))).is_equal("Ten of diamonds")
	assert_str(HeartsRuleText.card_phrase(LessonTestSupport.card("QS"))).is_equal(
		"the queen of spades"
	)
	assert_str(HeartsRuleText.card_label(LessonTestSupport.card("TD"))).is_equal("10♦")
	assert_str(HeartsRuleText.card_label(LessonTestSupport.card("JC"))).is_equal("J♣")
