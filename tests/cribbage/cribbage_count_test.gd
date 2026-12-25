# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Hands counted on paper, one combination at a time.


func _count(hand: String, starter: String, is_crib: bool = false) -> CribbageCount:
	return CribbageCount.of(DuelTestSupport.cards(hand), DuelTestSupport.card(starter), is_crib)


func _tally(count: CribbageCount) -> Dictionary[StringName, int]:
	var found: Dictionary[StringName, int] = {}
	for item: CribbageCount.Item in count.items:
		found[item.key] = found.get(item.key, 0) + item.points
	return found


## Four fifteens from the jack, four from three fives, six pairs, nobs.
func test_the_best_hand_there_is_counts_29() -> void:
	var count: CribbageCount = _count("5C 5D 5H JS", "5S")
	assert_int(count.total).is_equal(29)
	assert_dict(_tally(count)).is_equal({&"fifteen": 16, &"pair": 12, &"nobs": 1})


func test_a_double_run_counts_each_run_and_the_pair() -> void:
	# 7+8 twice, 7-8-9 twice, 8-8.
	var count: CribbageCount = _count("7C 8D 8H 9S", "KD")
	assert_dict(_tally(count)).is_equal({&"fifteen": 4, &"run": 6, &"pair": 2})
	assert_int(count.total).is_equal(12)


func test_a_double_double_run_counts_four_runs() -> void:
	# 4-5-6 four times is 12, two pairs 4, and 4+5+6 four times is 8.
	var count: CribbageCount = _count("4C 4D 5H 6S", "6D")
	assert_dict(_tally(count)).is_equal({&"fifteen": 4 * 1 + 4, &"run": 12, &"pair": 4})


func test_a_run_of_five_is_not_also_counted_as_shorter_runs() -> void:
	# 2-3-4-5-6: fifteens 4+5+6 and 2+3+4+6.
	var count: CribbageCount = _count("2C 3D 4H 5S", "6D")
	assert_dict(_tally(count)).is_equal({&"fifteen": 4, &"run": 5})


func test_a_flush_of_four_counts_in_a_hand_and_not_in_a_crib() -> void:
	assert_int(_count("2C 4C 6C 8C", "KD").total).is_equal(4)
	assert_int(_count("2C 4C 6C 8C", "KD", true).total).is_equal(0)
	assert_int(_count("2C 4C 6C 8C", "KC").total).is_equal(5)
	assert_int(_count("2C 4C 6C 8C", "KC", true).total).is_equal(5)


func test_a_flush_never_borrows_the_starter_for_a_missing_card() -> void:
	assert_int(_count("2C 4C 6C 8D", "KC").total).is_equal(0)


func test_an_ace_is_low_and_joins_no_king() -> void:
	assert_int(_count("QC KD AH 2S", "7D").total).is_equal(0)
	# A run of three, ace+2+3+9 and 2+3+king.
	assert_int(_count("AC 2D 3H 9S", "KD").total).is_equal(3 + 4)


func test_a_jack_as_starter_is_not_his_nobs() -> void:
	assert_int(_count("2C 4D 6H 8S", "JD").total).is_equal(0)


## The quick count a strategy uses has to agree with the one shown.
func test_both_counts_agree_on_every_sampled_hand() -> void:
	var random: DealRandom = DealRandom.from_seed(20261)
	for _index: int in range(4000):
		var deck: Array[PlayingCard] = random.shuffled_deck()
		var hand: Array[PlayingCard] = deck.slice(0, 4)
		var is_crib: bool = random.next_below(2) == 1
		var shown: CribbageCount = CribbageCount.of(hand, deck[4], is_crib)
		var sum: int = 0
		for item: CribbageCount.Item in shown.items:
			sum += item.points
		if (
			shown.total != sum
			or CribbageCount.points_of(hand, deck[4], is_crib) != sum
			or sum == 19
			or sum > 29
		):
			fail("%s with %s" % [DuelTestSupport.ids(hand), deck[4].id])
			return


func test_the_count_is_spoken_with_its_total() -> void:
	assert_str(_count("2C 4D 6H 8S", "KD").spoken()).contains("othing")
	assert_str(_count("7C 8D 8H 9S", "KD").spoken()).contains("12")
