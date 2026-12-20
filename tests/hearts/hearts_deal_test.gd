# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## K01: the deck, the project's own random sequence and the seeded deal.


func test_random_sequence_is_the_documented_lehmer_generator() -> void:
	var random: DealRandom = DealRandom.from_seed(0)
	assert_int(random.state).is_equal(1)
	var drawn: Array[int] = []
	for _index: int in range(3):
		random.next_below(DealRandom.MODULUS)
		drawn.append(random.state)
	assert_array(drawn).contains_exactly([48271, 182605794, 1291394886])
	assert_int(DealRandom.from_seed(-1).state).is_equal(DealRandom.MODULUS - 1)
	assert_int(DealRandom.from_seed(DealRandom.MODULUS - 1).state).is_equal(1)


func test_random_state_resumes_the_same_sequence() -> void:
	var first: DealRandom = DealRandom.from_seed(2026)
	first.next_below(52)
	var resumed: DealRandom = DealRandom.from_state(first.state)
	for _index: int in range(20):
		assert_int(resumed.next_below(52)).is_equal(first.next_below(52))
	assert_object(DealRandom.from_state(0)).is_null()
	assert_object(DealRandom.from_state(DealRandom.MODULUS)).is_null()


func test_k01_deck_holds_52_distinct_cards_in_hand_order() -> void:
	var deck: Array[PlayingCard] = PlayingCard.deck()
	assert_int(deck.size()).is_equal(52)
	var seen: Dictionary[StringName, bool] = {}
	for card: PlayingCard in deck:
		seen[card.id] = true
	assert_int(seen.size()).is_equal(52)
	assert_str(String(deck[0].id)).is_equal("2C")
	assert_str(String(deck[51].id)).is_equal("AH")


func test_k01_same_seed_deals_the_same_hands() -> void:
	var state: int = DealRandom.from_seed(42).state
	var first: HeartsDeal = HeartsDeal.from_random(&"hearts.seed.42", 1, state)
	var second: HeartsDeal = HeartsDeal.from_random(&"hearts.seed.42", 1, state)
	assert_str(first.fingerprint()).is_equal(second.fingerprint())
	assert_str(String(first.deal_id)).is_equal("hearts.seed.42/hand1")
	assert_bool(first.is_seeded).is_true()
	assert_int(first.random_before).is_equal(state)
	assert_bool(DealRandom.is_state(first.random_after)).is_true()
	assert_int(first.random_after).is_not_equal(state)


func test_k01_different_seeds_deal_different_hands() -> void:
	var seen: Dictionary[String, bool] = {}
	for seed_value: int in range(50):
		var deal: HeartsDeal = HeartsDeal.from_random(
			&"t", 1, DealRandom.from_seed(seed_value).state
		)
		seen[HandTestSupport.ids(deal.hand(Hearts.Seat.WILLIAM))] = true
	assert_int(seen.size()).is_equal(50)


func test_k01_every_seat_gets_thirteen_of_52_distinct_cards_sorted() -> void:
	for seed_value: int in range(25):
		var deal: HeartsDeal = HeartsDeal.from_random(
			&"t", 1, DealRandom.from_seed(seed_value).state
		)
		assert_bool(deal.is_complete()).is_true()
		var seen: Dictionary[StringName, bool] = {}
		for seat: Hearts.Seat in Hearts.seats():
			var hand: Array[PlayingCard] = deal.hand(seat)
			assert_int(hand.size()).is_equal(13)
			var sorted: Array[PlayingCard] = hand.duplicate()
			sorted.sort_custom(PlayingCard.hand_order)
			assert_array(hand).is_equal(sorted)
			for card: PlayingCard in hand:
				seen[card.id] = true
		assert_int(seen.size()).is_equal(52)


func test_k01_next_deal_follows_from_the_recorded_state() -> void:
	var first: HeartsDeal = HeartsDeal.from_random(&"t", 1, DealRandom.from_seed(9).state)
	var second: HeartsDeal = HeartsDeal.from_random(&"t", 2, first.random_after)
	var again: HeartsDeal = HeartsDeal.from_random(&"t", 2, first.random_after)
	assert_str(second.fingerprint()).is_equal(again.fingerprint())
	assert_str(HandTestSupport.ids(second.hand(Hearts.Seat.WILLIAM))).is_not_equal(
		HandTestSupport.ids(first.hand(Hearts.Seat.WILLIAM))
	)
	assert_object(HeartsDeal.from_random(&"t", 1, 0)).is_null()


func test_written_deal_is_checked_for_completeness() -> void:
	assert_bool(HandTestSupport.moon_deal().is_complete()).is_true()
	assert_bool(HandTestSupport.hearts_without_queen_deal().is_complete()).is_true()
	assert_bool(HandTestSupport.moon_deal().is_seeded).is_false()
	var short: HeartsDeal = HandTestSupport.deal(["2C", "3C", "4C", "5C"])
	assert_bool(short.is_complete()).is_false()
	var hands: Array[String] = [
		"AC AD AS KS QS AH KH QH JH TH 9H 8H 7H",
		"2C 3C 4C 5C 6C 7C 8C 9C TC JC QC KC 2D",
		"4S 5S 6S 7S 8S 9S TS JS 2H 3H 4H 5H 6H",
		"3D 4D 5D 6D 7D 8D 9D TD JD QD KD 2S AC",
	]
	assert_bool(HandTestSupport.deal(hands).is_complete()).is_false()
	hands[3] = "3D 4D 5D 6D 7D 8D 9D TD JD QD KD 2S ZZ"
	assert_bool(HandTestSupport.deal(hands).is_complete()).is_false()
