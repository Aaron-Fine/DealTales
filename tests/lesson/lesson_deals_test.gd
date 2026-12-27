# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Every trick dealt for the first lesson teaches following suit and has a
## choice that matters. Checked over many seeds by playing them out.

const SEEDS: int = 80


func test_the_learner_must_follow_and_the_choice_decides_who_pays() -> void:
	for seed_value: int in range(1, SEEDS + 1):
		var fixture: HeartsFixture = LessonDeals.of_seed(seed_value)
		var report: SetupReport = HeartsSetup.validate(fixture)
		assert_bool(report.is_ok()).is_true()
		var rules: HeartsRules = HeartsRules.new(report.rules)
		var state: HeartsState = _at_the_learner(rules, report)
		var trick: Array[TrickPlay] = state.trick()
		assert_int(trick.size()).is_greater(0)
		var led: PlayingCard.Suit = trick[0].card.suit
		var legal: Array[PlayingCard] = rules.legal_cards(state, Hearts.Seat.LEARNER)
		assert_int(legal.size()).override_failure_message("seed %d" % seed_value).is_between(2, 3)
		var paid: Array[bool] = []
		for card: PlayingCard in legal:
			assert_int(card.suit).is_equal(led)
			var tried: HeartsState = state.duplicate_state()
			rules.commit_play(tried, Hearts.Seat.LEARNER, card)
			while not tried.is_trick_complete():
				_play(rules, tried)
			var settled: TrickResult = rules.capture_trick(tried)
			var costs: bool = settled.points > 0
			paid.append(costs and Hearts.is_learner(settled.winner))
		(
			assert_bool(paid.has(true) and paid.has(false))
			. override_failure_message("seed %d gives no choice that matters" % seed_value)
			. is_true()
		)


func test_a_seed_repeats_its_trick_and_other_seeds_deal_others() -> void:
	var seen: Dictionary[String, bool] = {}
	var leaders: Dictionary[int, bool] = {}
	for seed_value: int in range(1, SEEDS + 1):
		var once: HeartsFixture = LessonDeals.of_seed(seed_value)
		assert_array(once.hands).is_equal(LessonDeals.of_seed(seed_value).hands)
		seen[str(once.hands)] = true
		leaders[once.leader] = true
		assert_str(String(once.fixture_id)).is_equal("hearts.trick")
	assert_int(seen.size()).is_equal(SEEDS)
	assert_int(leaders.size()).is_equal(3)


func test_the_queen_is_in_most_tricks_but_not_in_all() -> void:
	var with_queen: int = 0
	for seed_value: int in range(1, SEEDS + 1):
		if LessonDeals.teaches(LessonDeals.of_seed(seed_value), true):
			with_queen += 1
	assert_int(with_queen).is_between(40, SEEDS - 5)


func test_the_arranged_trick_would_pass_and_a_trick_without_a_choice_does_not() -> void:
	assert_bool(LessonDeals.teaches(LessonTestSupport.load_fixture(), true)).is_true()
	var forced: HeartsFixture = LessonTestSupport.copy_fixture()
	forced.hands[Hearts.Seat.LEARNER] = PackedStringArray(["KC", "2S", "4S", "8H"])
	assert_bool(LessonDeals.teaches(forced)).is_false()


func _at_the_learner(rules: HeartsRules, report: SetupReport) -> HeartsState:
	var state: HeartsState = report.initial_state.duplicate_state()
	while not Hearts.is_learner(state.turn):
		_play(rules, state)
	return state


func _play(rules: HeartsRules, state: HeartsState) -> void:
	var seen: SeatObservation = SeatObservation.from_state(state, state.turn, rules)
	rules.commit_play(state, state.turn, HeartsStrategy.for_lesson().choose(seen).card)
