# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Verification row 3 and the groundwork for T02: changing only cards the
## acting seat cannot see leaves its observation, its decision and its
## reason exactly as they were.
##
## Covered here: the pass, the opening lead, and mid-hand positions built
## with an open trick. A whole played history cannot be held fixed while
## the hidden cards change, because the other seats would play differently.

const SEEDS: int = 60


## The same deal with every card the seat does not hold dealt again among
## the other three seats.
func _reshuffled_for(deal: HeartsDeal, seat: Hearts.Seat, shuffle_seed: int) -> HeartsDeal:
	var random: DealRandom = DealRandom.from_seed(shuffle_seed)
	var unseen: Array[PlayingCard] = []
	for card: PlayingCard in random.shuffled_deck():
		if not deal.hand(seat).has(card):
			unseen.append(card)
	var hands: Array[PackedStringArray] = []
	for other: Hearts.Seat in Hearts.seats():
		var cards: Array[PlayingCard] = deal.hand(other) if other == seat else unseen.slice(0, 13)
		if other != seat:
			unseen = unseen.slice(13)
		hands.append(HandTestSupport.ids(cards).split(" "))
	return HeartsDeal.from_ids(deal.deal_id, deal.hand_number, hands)


func test_pass_choice_ignores_every_card_the_seat_cannot_see() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var changed: int = 0
	for seed_value: int in range(SEEDS):
		var deal: HeartsDeal = HeartsDeal.from_random(
			&"t", 1, DealRandom.from_seed(seed_value).state
		)
		for seat: Hearts.Seat in Hearts.seats():
			var other: HeartsDeal = _reshuffled_for(deal, seat, seed_value + 1000)
			assert_bool(other.is_complete()).is_true()
			if other.fingerprint() != deal.fingerprint():
				changed += 1
			var seen: SeatObservation = HeartsRound.from_deal(rules, deal).observation(seat)
			var seen_other: SeatObservation = HeartsRound.from_deal(rules, other).observation(seat)
			assert_str(seen_other.fingerprint()).is_equal(seen.fingerprint())
			var first: PassDecision = PassStrategy.choose(seen, 3)
			var second: PassDecision = PassStrategy.choose(seen_other, 3)
			assert_array(second.cards).is_equal(first.cards)
			assert_int(second.reason).is_equal(first.reason)
	assert_int(changed).is_equal(SEEDS * 4)


func test_opening_lead_ignores_every_card_the_leader_cannot_see() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var strategy: HeartsStrategy = HeartsStrategy.for_full_hand()
	for seed_value: int in range(SEEDS):
		var deal: HeartsDeal = HeartsDeal.from_random(
			&"t", 4, DealRandom.from_seed(seed_value).state
		)
		var hand_round: HeartsRound = HeartsRound.from_deal(rules, deal)
		var leader: Hearts.Seat = hand_round.turn
		var other_round: HeartsRound = HeartsRound.from_deal(
			rules, _reshuffled_for(deal, leader, seed_value + 5)
		)
		assert_int(other_round.turn).is_equal(leader)
		var first: PlayDecision = strategy.choose(hand_round.observation(leader))
		var second: PlayDecision = strategy.choose(other_round.observation(leader))
		assert_object(second.card).is_same(first.card)
		assert_int(second.reason).is_equal(first.reason)
		assert_array(second.supporting_cards).is_equal(first.supporting_cards)


## A position after some tricks: [param size] cards a seat, hearts broken
## or not, and the seats before the last one have played to the trick.
func _position(seed_value: int, size: int, played: int, swap: bool) -> HeartsState:
	var random: DealRandom = DealRandom.from_seed(seed_value)
	var deck: Array[PlayingCard] = random.shuffled_deck()
	var hands: Array[Array] = [[], [], [], []]
	for index: int in range(size * 4):
		hands[index % 4].append(deck[index])
	var actor: int = played
	# The cards the seats before the actor play are public. Keep them.
	var open: Array[PlayingCard] = []
	for seat: int in range(played):
		open.append(hands[seat].pop_front())
	if swap:
		var pool: Array[PlayingCard] = []
		for seat: int in range(4):
			if seat != actor:
				pool.append_array(hands[seat])
		pool.reverse()
		for seat: int in range(4):
			if seat != actor:
				var count: int = hands[seat].size()
				hands[seat] = pool.slice(0, count)
				pool = pool.slice(count)
	var piles: Array[CardList] = []
	for seat: int in range(4):
		var cards: Array[PlayingCard] = []
		if seat < played:
			cards.append(open[seat])
		cards.assign(cards + hands[seat])
		piles.append(CardList.new(cards))
	var state: HeartsState = HeartsState.new(
		&"t", piles, Hearts.Seat.WILLIAM, seed_value % 2 == 0, false
	)
	for seat: int in range(played):
		state.place(seat as Hearts.Seat, open[seat])
	return state


func test_mid_hand_decision_ignores_the_other_seats_hidden_cards() -> void:
	var rules: HeartsRules = HandTestSupport.rules()
	var strategy: HeartsStrategy = HeartsStrategy.for_full_hand()
	var differing: int = 0
	var reasons: Dictionary[int, bool] = {}
	for seed_value: int in range(SEEDS * 4):
		var size: int = 2 + seed_value % 11
		var played: int = seed_value % 4
		var actor: Hearts.Seat = played as Hearts.Seat
		var state: HeartsState = _position(seed_value, size, played, false)
		var swapped: HeartsState = _position(seed_value, size, played, true)
		assert_int(state.turn).is_equal(actor)
		assert_array(swapped.hand(actor)).is_equal(state.hand(actor))
		assert_int(swapped.cards_in_hands()).is_equal(state.cards_in_hands())
		if swapped.fingerprint() != state.fingerprint():
			differing += 1
		var seen: SeatObservation = HeartsRound.from_position(rules, state, 2).observation(actor)
		var seen_swapped: SeatObservation = (
			HeartsRound.from_position(rules, swapped, 2).observation(actor)
		)
		assert_str(seen_swapped.fingerprint()).is_equal(seen.fingerprint())
		var first: PlayDecision = strategy.choose(seen)
		var second: PlayDecision = strategy.choose(seen_swapped)
		assert_object(second.card).is_same(first.card)
		assert_int(second.reason).is_equal(first.reason)
		assert_array(second.supporting_cards).is_equal(first.supporting_cards)
		reasons[first.reason] = true
	assert_int(differing).is_greater(SEEDS * 3)
	assert_int(reasons.size()).is_greater_equal(7)


func test_observation_carries_no_card_of_another_hand() -> void:
	for seed_value: int in range(10):
		var game: HeartsGame = HandTestSupport.begun_game(HandTestSupport.seeded(seed_value))
		var hand: HeartsRound = game.current_round
		var picker: Callable = func(seat: Hearts.Seat, legal: Array[PlayingCard]) -> PlayingCard:
			var seen: SeatObservation = hand.observation(seat)
			var known: Array[PlayingCard] = seen.hand
			known.append_array(seen.knowledge.played_cards())
			known.append_array(seen.knowledge.passed)
			for play: TrickPlay in seen.trick:
				known.append(play.card)
			var text: String = seen.fingerprint()
			for other: Hearts.Seat in Hearts.seats():
				if other == seat:
					continue
				for card: PlayingCard in hand.hand(other):
					if not known.has(card):
						assert_bool(text.contains(String(card.id))).is_false()
			for option: RuleResult in seen.options:
				assert_bool(seen.hand.has(option.card)).is_true()
				for evidence: PlayingCard in option.relevant_cards:
					assert_bool(seen.hand.has(evidence)).is_true()
			return HandTestSupport.lowest(legal)
		HandTestSupport.play_hand(game, picker)
