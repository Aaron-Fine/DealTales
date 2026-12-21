# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The reference says only what is true of the rules in play. M6, M7 and
## M11, L1 and L2 of the headless review.


func _entries(ruleset: HeartsRuleset) -> Dictionary[String, RuleReferenceEntry]:
	var found: Dictionary[String, RuleReferenceEntry] = {}
	for entry: RuleReferenceEntry in HeartsRulesReference.entries(HeartsSetup.snapshot_of(ruleset)):
		found[String(entry.key)] = entry
	return found


func _with(setting: StringName, value: int) -> Dictionary[String, RuleReferenceEntry]:
	return _entries(HandTestSupport.ruleset_with(setting, value))


func test_m6_a_void_seat_may_not_play_any_card_while_the_first_trick_bars_some() -> void:
	var barred: RuleReferenceEntry = _entries(HandTestSupport.standard_ruleset())["void_discard"]
	assert_str(barred.text).is_equal(
		(
			"A seat with no card of the suit led may play a card of any other suit."
			+ " The first trick limits this, as described below."
			+ " A card of another suit never wins the trick."
		)
	)
	var any_card: Dictionary[String, RuleReferenceEntry] = _with(
		&"first_trick", HeartsPolicies.FirstTrick.ANY_CARD
	)
	var open: RuleReferenceEntry = any_card["void_discard"]
	assert_str(open.text).is_equal(
		(
			"A seat with no card of the suit led may play any card."
			+ " A card of another suit never wins the trick."
		)
	)
	# The statement holds for the rules themselves: on a barred first trick
	# a void seat with a plain card may not discard a heart.
	var rules: HeartsRules = HeartsRules.new(
		HeartsSetup.snapshot_of(HandTestSupport.standard_ruleset())
	)
	var state: HeartsState = HandTestSupport.state(
		["2C", "5D QS 8H", "3C", "4C"], Hearts.Seat.WILLIAM, false, true
	)
	rules.commit_play(state, Hearts.Seat.WILLIAM, PlayingCard.from_id(&"2C"))
	var legal: Array[String] = []
	for option: RuleResult in rules.evaluate(state, Hearts.Seat.EMILY):
		if option.allowed:
			legal.append(String(option.card.id))
	assert_array(legal).is_equal(["5D"])


func test_m7_a_scenario_with_unset_policies_lists_only_the_rules_it_has() -> void:
	var fixture: HeartsFixture = load(HeartsFixture.LAST_CLUB_PATH)
	var harness: HandHarness = HandHarness.started(
		HandSetup.from_fixture(fixture, Hearts.Visibility.OPEN)
	)
	assert_bool(harness.setup.is_ok()).is_true()
	var policies: HeartsPolicies = harness.setup.rules.policies
	var keys: Array[String] = []
	for entry: RuleReferenceEntry in harness.session.rules_reference():
		keys.append(String(entry.key))
		assert_str(entry.text).is_not_empty()
		assert_str(entry.title).is_not_empty()
	var unset: Dictionary[String, bool] = {
		"passing": policies.pass_cycle == HeartsPolicies.PassCycle.UNSET,
		"opening_lead": policies.opening_lead == HeartsPolicies.OpeningLead.UNSET,
		"first_trick": policies.first_trick == HeartsPolicies.FirstTrick.UNSET,
		"breaking_hearts": policies.hearts_breaking == HeartsPolicies.HeartsBreaking.UNSET,
		"shooting_the_moon": policies.moon == HeartsPolicies.Moon.UNSET,
		"match_end": policies.target_score <= 0,
	}
	var left_out: int = 0
	for key: String in unset:
		assert_bool(keys.has(key)).is_equal(not unset[key])
		left_out += 1 if unset[key] else 0
	assert_int(left_out).is_greater(0)
	for key: String in ["follow_suit", "trick_winner", "penalties"]:
		assert_bool(keys.has(key)).is_true()
	# Thirteen cards each is not true of a scenario either.
	assert_bool(keys.has("deal")).is_false()


func test_m7_no_entry_mentions_a_rule_the_snapshot_lacks() -> void:
	var bare: HeartsRuleset = HeartsRuleset.new()
	bare.heart_points = 1
	bare.queen_of_spades_points = 13
	var texts: PackedStringArray = PackedStringArray()
	for entry: RuleReferenceEntry in HeartsRulesReference.entries(HeartsSetup.snapshot_of(bare)):
		texts.append(entry.text)
		if entry.example != null:
			texts.append(entry.example.caption + " " + entry.example.outcome)
	var all: String = "\n".join(texts)
	assert_str(all).not_contains("two of clubs")
	assert_str(all).not_contains("first trick")
	assert_str(all).not_contains("moon")
	assert_str(all).not_contains("reaches")


func test_m11_the_passing_rule_describes_the_round_without_naming_a_first_hand() -> void:
	var text: String = _entries(HandTestSupport.standard_ruleset())["passing"].text
	assert_str(text).is_equal(
		(
			"Before play each seat gives away 3 cards. The direction changes with each hand,"
			+ " in a round of four: to the left, to the right, across the table, and then a"
			+ " hand with no pass. The number of the hand decides which. Every seat chooses"
			+ " before any passed card arrives."
		)
	)
	assert_str(text).not_contains("first hand")


func test_l1_the_match_end_example_shows_totals_a_match_can_reach() -> void:
	for target: int in [100, 50, 10, 1]:
		for moon: HeartsPolicies.Moon in [
			HeartsPolicies.Moon.ADD_TO_OTHERS, HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
		]:
			for points: Vector2i in [
				Vector2i(1, 13), Vector2i(2, 7), Vector2i(0, 5), Vector2i(1, 0)
			]:
				var ruleset: HeartsRuleset = HandTestSupport.ruleset_with(&"target_score", target)
				ruleset.moon = moon
				ruleset.heart_points = points.x
				ruleset.queen_of_spades_points = points.y
				var example: RuleExample = _entries(ruleset)["match_end"].example
				var label: String = "target %d moon %d points %s" % [target, moon, points]
				assert_object(example).override_failure_message(label).is_not_null()
				var totals: Array[int] = example.totals
				assert_int(totals.min()).override_failure_message(label).is_greater_equal(0)
				assert_int(totals.max()).override_failure_message(label).is_greater_equal(target)
				# Whole hands with no moon: the totals add up to them.
				var hand: int = 13 * points.x + points.y
				var sum: int = totals[0] + totals[1] + totals[2] + totals[3]
				assert_int(sum % hand).override_failure_message(label).is_equal(0)
				# One hand fewer and nobody had reached the target.
				var hands: int = roundi(float(sum) / float(hand))
				var top: int = totals.max()
				var earlier: int = roundi(float(top) / float(hands)) * (hands - 1)
				assert_int(earlier).override_failure_message(label).is_less(target)
				assert_str(example.caption).contains("After %d hand" % hands)
	var standard: RuleExample = _entries(HandTestSupport.standard_ruleset())["match_end"].example
	assert_array(standard.totals).is_equal([100, 0, 30, 0])
	assert_array(standard.winners).is_equal([Hearts.Seat.EMILY, Hearts.Seat.JAMES])
	assert_str(standard.caption).is_equal(
		"After 5 hands the totals are William 100, Emily 0, the learner 30 and James 0."
	)
	assert_str(standard.outcome).is_equal(
		"William has reached 100, so the match is over. Emily and James share the win on 0."
	)


func test_l2_the_hearts_example_states_the_premise_its_policy_needs() -> void:
	var heart: RuleExample = _entries(HandTestSupport.standard_ruleset())["breaking_hearts"].example
	assert_str(heart.caption).ends_with("and leads and no heart has been played.")
	var either: RuleExample = (
		_with(&"hearts_breaking", HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED)["breaking_hearts"]
		. example
	)
	assert_str(either.caption).ends_with(
		"and leads and neither a heart nor the queen of spades has been played."
	)
	assert_str(HandTestSupport.ids(either.illegal)).is_equal("7H 3H")
	var free: RuleExample = (
		_with(&"hearts_breaking", HeartsPolicies.HeartsBreaking.ANY_TIME)["breaking_hearts"].example
	)
	assert_str(free.caption).ends_with("and leads.")
	assert_array(free.illegal).is_empty()
