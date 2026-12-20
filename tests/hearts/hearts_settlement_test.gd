# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## R02 and R03 at the rules level, with no session and no ports.

var _rules: HeartsRules
var _state: HeartsState


func before_test() -> void:
	var report: SetupReport = HeartsSetup.validate(LessonTestSupport.load_fixture())
	_rules = HeartsRules.new(report.rules)
	_state = report.initial_state.duplicate_state()


func test_r02_five_of_clubs_lets_williams_jack_win() -> void:
	var result: TrickResult = _rules.settle_trick(
		LessonTestSupport.plays_from_william(["JC", "9C", "5C", "QS"])
	)
	assert_int(result.winner).is_equal(Hearts.Seat.WILLIAM)
	assert_str(String(result.winning_card.id)).is_equal("JC")
	assert_int(result.led_suit).is_equal(PlayingCard.Suit.CLUBS)
	assert_str(String(Hearts.rule_key(result.winner_rule))).is_equal("hearts.trick_winner")
	assert_int(result.winner_reason).is_equal(Hearts.RuleReason.HIGHEST_LED)


func test_r02_king_of_clubs_wins_for_the_learner() -> void:
	var result: TrickResult = _rules.settle_trick(
		LessonTestSupport.plays_from_william(["JC", "9C", "KC", "QS"])
	)
	assert_int(result.winner).is_equal(Hearts.Seat.LEARNER)
	assert_str(String(result.winning_card.id)).is_equal("KC")


func test_r02_ace_of_diamonds_cannot_beat_the_winning_club() -> void:
	var with_king: TrickResult = _rules.settle_trick(
		LessonTestSupport.plays_from_william(["JC", "9C", "KC", "AD"])
	)
	assert_int(with_king.winner).is_equal(Hearts.Seat.LEARNER)
	assert_str(String(with_king.winning_card.id)).is_equal("KC")
	assert_int(with_king.points).is_equal(0)
	assert_array(with_king.penalty_cards).is_empty()

	var with_five: TrickResult = _rules.settle_trick(
		LessonTestSupport.plays_from_william(["JC", "9C", "5C", "AD"])
	)
	assert_int(with_five.winner).is_equal(Hearts.Seat.WILLIAM)
	assert_str(String(with_five.winning_card.id)).is_equal("JC")
	assert_int(with_five.points).is_equal(0)


func test_r02_winner_does_not_depend_on_penalty_value() -> void:
	var report: SetupReport = HeartsSetup.validate(_fixture_with_queen_worth(0))
	var free_queen: HeartsRules = HeartsRules.new(report.rules)
	var result: TrickResult = free_queen.settle_trick(
		LessonTestSupport.plays_from_william(["JC", "9C", "KC", "QS"])
	)
	assert_int(result.winner).is_equal(Hearts.Seat.LEARNER)
	assert_str(String(result.winning_card.id)).is_equal("KC")
	assert_int(result.points).is_equal(0)


func test_r03_queen_of_spades_costs_thirteen() -> void:
	var result: TrickResult = _rules.settle_trick(
		LessonTestSupport.plays_from_william(["JC", "9C", "KC", "QS"])
	)
	assert_int(result.points).is_equal(13)
	assert_array(LessonTestSupport.ids(result.penalty_cards)).contains_exactly(["QS"])
	assert_array(result.penalty_values).contains_exactly([13])
	assert_bool(result.queen_of_spades_taken()).is_true()
	assert_str(String(Hearts.rule_key(result.penalty_rule))).is_equal("hearts.penalties")
	assert_int(result.penalty_reason).is_equal(Hearts.RuleReason.PENALTY_TOTAL)
	assert_str(HeartsRuleText.penalty_text(result)).is_equal("The queen of spades adds 13 points.")


func test_r03_two_of_hearts_discard_costs_one() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C", "KC"])
	var discard: RuleResult = _rules.commit_play(
		_state, Hearts.Seat.JAMES, LessonTestSupport.card("2H")
	)
	assert_bool(discard.allowed).is_true()
	var result: TrickResult = _rules.capture_trick(_state)
	assert_int(result.points).is_equal(1)
	assert_array(LessonTestSupport.ids(result.penalty_cards)).contains_exactly(["2H"])
	assert_bool(result.queen_of_spades_taken()).is_false()
	assert_int(_state.score(Hearts.Seat.LEARNER)).is_equal(1)
	assert_str(HeartsRuleText.penalty_text(result)).is_equal("The two of hearts adds 1 point.")


func test_r03_queen_worth_seven_scores_and_reads_seven() -> void:
	var report: SetupReport = HeartsSetup.validate(_fixture_with_queen_worth(7))
	var seven: HeartsRules = HeartsRules.new(report.rules)
	var plays: Array[TrickPlay] = LessonTestSupport.plays_from_william(["JC", "9C", "KC", "QS"])
	var changed: TrickResult = seven.settle_trick(plays)
	var original: TrickResult = _rules.settle_trick(plays)
	assert_int(changed.points).is_equal(7)
	assert_str(HeartsRuleText.penalty_text(changed)).is_equal("The queen of spades adds 7 points.")
	assert_int(original.points).is_equal(13)
	assert_str(HeartsRuleText.penalty_text(original)).is_equal(
		"The queen of spades adds 13 points."
	)


func test_capture_moves_four_cards_and_leaves_twelve() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C", "5C", "QS"])
	assert_object(_rules.settle_trick(_state.trick().slice(0, 3))).is_null()
	var result: TrickResult = _rules.capture_trick(_state)
	assert_int(result.winner).is_equal(Hearts.Seat.WILLIAM)
	assert_array(LessonTestSupport.ids(_state.captured(Hearts.Seat.WILLIAM))).contains_exactly(
		["JC", "9C", "5C", "QS"]
	)
	assert_int(_state.cards_captured()).is_equal(4)
	assert_int(_state.cards_in_hands()).is_equal(12)
	assert_array(_state.scores()).contains_exactly([13, 0, 0, 0])
	assert_array(_state.trick()).is_empty()
	assert_int(_state.turn).is_equal(Hearts.Seat.WILLIAM)
	assert_int(_state.tricks_settled).is_equal(1)


func test_capture_waits_for_four_plays() -> void:
	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C", "5C"])
	var snapshot: String = _state.fingerprint()
	assert_object(_rules.capture_trick(_state)).is_null()
	assert_str(_state.fingerprint()).is_equal(snapshot)


func test_trick_summary_explains_winner_and_penalty() -> void:
	var result: TrickResult = _rules.settle_trick(
		LessonTestSupport.plays_from_william(["JC", "9C", "KC", "QS"])
	)
	assert_str(HeartsRuleText.winner_text(result)).is_equal(
		"The king of clubs was the highest club."
	)
	assert_str(HeartsRuleText.trick_summary(result)).is_equal(
		(
			"The king of clubs was the highest club. The queen of spades adds 13 points."
			+ " Points count against whoever takes them."
		)
	)
	var clean: TrickResult = _rules.settle_trick(
		LessonTestSupport.plays_from_william(["JC", "9C", "KC", "AD"])
	)
	assert_str(HeartsRuleText.penalty_text(clean)).is_equal("No penalty cards were played.")


func test_r03_heart_worth_three_scores_and_reads_three() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.ruleset.heart_points = 3
	var report: SetupReport = HeartsSetup.validate(fixture)
	var three: HeartsRules = HeartsRules.new(report.rules)
	var state: HeartsState = report.initial_state.duplicate_state()
	LessonTestSupport.commit_all(three, state, ["JC", "9C", "KC", "2H"])
	var changed: TrickResult = three.capture_trick(state)
	assert_int(changed.points).is_equal(3)
	assert_array(changed.penalty_values).contains_exactly([3])
	assert_int(state.score(Hearts.Seat.LEARNER)).is_equal(3)
	assert_str(HeartsRuleText.penalty_text(changed)).is_equal("The two of hearts adds 3 points.")

	LessonTestSupport.commit_all(_rules, _state, ["JC", "9C", "KC", "2H"])
	var original: TrickResult = _rules.capture_trick(_state)
	assert_int(original.points).is_equal(1)
	assert_array(original.penalty_values).contains_exactly([1])
	assert_str(HeartsRuleText.penalty_text(original)).is_equal("The two of hearts adds 1 point.")
	assert_int(LessonTestSupport.load_fixture().ruleset.heart_points).is_equal(1)


func _fixture_with_queen_worth(points: int) -> HeartsFixture:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.ruleset.queen_of_spades_points = points
	return fixture
