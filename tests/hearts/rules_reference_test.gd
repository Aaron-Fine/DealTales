# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The rules reference: every rule of the match in words that read the
## values in play, each with an example the real rules worked out. G03,
## T03 and R03 for the reference.

const KEYS: Array[String] = [
	"deal",
	"passing",
	"opening_lead",
	"follow_suit",
	"void_discard",
	"first_trick",
	"breaking_hearts",
	"trick_winner",
	"penalties",
	"shooting_the_moon",
	"match_end",
]


func _entries(ruleset: HeartsRuleset = null) -> Dictionary[String, RuleReferenceEntry]:
	var source: HeartsRuleset = ruleset if ruleset != null else HandTestSupport.standard_ruleset()
	var found: Dictionary[String, RuleReferenceEntry] = {}
	for entry: RuleReferenceEntry in HeartsRulesReference.entries(HeartsSetup.snapshot_of(source)):
		found[String(entry.key)] = entry
	return found


func _with(setting: StringName, value: int) -> Dictionary[String, RuleReferenceEntry]:
	return _entries(HandTestSupport.ruleset_with(setting, value))


func _ids(cards: Array[PlayingCard]) -> String:
	return HandTestSupport.ids(cards)


func test_g03_every_rule_is_listed_once_in_the_order_a_hand_meets_it() -> void:
	var listed: Array[RuleReferenceEntry] = HeartsRulesReference.entries(
		HeartsSetup.snapshot_of(HandTestSupport.standard_ruleset())
	)
	var keys: Array[String] = []
	for entry: RuleReferenceEntry in listed:
		keys.append(String(entry.key))
		assert_str(entry.title).is_not_empty()
		assert_str(entry.text).is_not_empty()
		assert_str(entry.text).not_contains("%")
		assert_bool(Hearts.RuleId.values().has(entry.rule)).is_true()
		# T03: a worked example for each rule of play.
		if entry.key != &"deal":
			assert_object(entry.example).is_not_null()
			assert_str(entry.example.caption).is_not_empty()
			assert_str(entry.example.outcome).is_not_empty()
			assert_str(entry.example.caption + entry.example.outcome).not_contains("%")
	assert_array(keys).is_equal(KEYS)


func test_the_standard_rules_read_as_the_standard_game() -> void:
	var entries: Dictionary[String, RuleReferenceEntry] = _entries()
	assert_str(entries["passing"].text).is_equal(
		(
			"Before play each seat gives away 3 cards. The pass goes to the left on the first"
			+ " hand, to the right on the second and across the table on the third. The fourth"
			+ " hand has no pass, and then the round starts again."
			+ " Every seat chooses before any passed card arrives."
		)
	)
	assert_str(entries["penalties"].text).is_equal(
		(
			"Points count against the seat that takes them. Each heart costs 1 point"
			+ " and the queen of spades costs 13 points. One hand holds 26 points in all."
		)
	)
	assert_str(entries["shooting_the_moon"].text).is_equal(
		(
			"A seat that takes all thirteen hearts and the queen of spades in one hand"
			+ " scores nothing for it, and every other seat scores 26 points."
		)
	)
	assert_str(entries["match_end"].text).starts_with(
		"A match played to a target ends after the hand in which a seat reaches 100 points."
	)
	assert_str(entries["first_trick"].text).starts_with(
		"No heart and no queen of spades may be played to the first trick."
	)
	assert_str(entries["breaking_hearts"].text).starts_with(
		"A heart may not be led until a heart has been played to an earlier trick."
	)


func test_t03_the_examples_of_choice_show_what_the_rules_allow() -> void:
	var entries: Dictionary[String, RuleReferenceEntry] = _entries()
	var opening: RuleExample = entries["opening_lead"].example
	assert_str(_ids(opening.hand)).is_equal("2C 9C KD 4S 7H")
	assert_str(_ids(opening.legal)).is_equal("2C")
	assert_str(_ids(opening.illegal)).is_equal("9C KD 4S 7H")
	assert_array(opening.trick).is_empty()
	assert_str(opening.outcome).is_equal("Emily may play the two of clubs and nothing else.")
	var follow: RuleExample = entries["follow_suit"].example
	assert_str(String(follow.trick[0].card.id)).is_equal("9D")
	assert_int(follow.trick[0].seat).is_equal(Hearts.Seat.WILLIAM)
	assert_int(follow.seat).is_equal(Hearts.Seat.EMILY)
	assert_str(_ids(follow.legal)).is_equal("3D JD")
	assert_str(_ids(follow.illegal)).is_equal("5C QS 8H")
	assert_str(follow.caption).is_equal(
		(
			"William leads the nine of diamonds. Emily holds the three of diamonds, the jack"
			+ " of diamonds, the five of clubs, the queen of spades and the eight of hearts."
		)
	)
	assert_str(follow.outcome).is_equal(
		"Emily may play the three of diamonds and the jack of diamonds and nothing else."
	)
	var void_discard: RuleExample = entries["void_discard"].example
	assert_str(_ids(void_discard.legal)).is_equal("5C QS 8H 2S")
	assert_array(void_discard.illegal).is_empty()
	assert_str(void_discard.outcome).is_equal("Emily may play any of them.")
	var first: RuleExample = entries["first_trick"].example
	assert_str(_ids(first.legal)).is_equal("4D KD")
	assert_str(_ids(first.illegal)).is_equal("QS 8H")
	var hearts: RuleExample = entries["breaking_hearts"].example
	assert_str(_ids(hearts.legal)).is_equal("6S JD")
	assert_str(_ids(hearts.illegal)).is_equal("7H 3H")
	assert_str(hearts.caption).ends_with("and leads and no heart has been played.")


func test_t03_the_examples_of_a_trick_a_moon_and_an_ending_are_worked_out() -> void:
	var entries: Dictionary[String, RuleReferenceEntry] = _entries()
	var winner: RuleExample = entries["trick_winner"].example
	assert_int(winner.winner).is_equal(Hearts.Seat.EMILY)
	assert_int(winner.points).is_equal(0)
	assert_str(winner.caption).is_equal(
		(
			"William leads. The cards are: William the nine of diamonds, Emily the king of"
			+ " diamonds, the learner the ace of spades, James the three of diamonds."
		)
	)
	assert_str(winner.outcome).is_equal("Emily wins with the king of diamonds and takes 0 points.")
	var cost: RuleExample = entries["penalties"].example
	assert_int(cost.winner).is_equal(Hearts.Seat.LEARNER)
	assert_int(cost.points).is_equal(14)
	assert_str(cost.outcome).is_equal(
		"The learner wins with the eight of clubs and takes 14 points."
	)
	var moon: RuleExample = entries["shooting_the_moon"].example
	assert_array(moon.taken).is_equal([26, 0, 0, 0])
	assert_array(moon.charged).is_equal([0, 26, 26, 26])
	assert_str(moon.outcome).is_equal(
		"William scores 0 for the hand and each other seat scores 26."
	)
	var passing: RuleExample = entries["passing"].example
	(
		assert_array(passing.directions)
		. is_equal(
			[
				Hearts.PassDirection.LEFT,
				Hearts.PassDirection.RIGHT,
				Hearts.PassDirection.ACROSS,
				Hearts.PassDirection.HOLD,
			]
		)
	)
	assert_str(passing.outcome).is_equal(
		(
			"Hand 1 passes to the left, hand 2 passes to the right,"
			+ " hand 3 passes across the table, hand 4 passes to nobody."
		)
	)
	var ending: RuleExample = entries["match_end"].example
	assert_array(ending.totals).is_equal([101, 60, 88, 60])
	assert_array(ending.winners).is_equal([Hearts.Seat.EMILY, Hearts.Seat.JAMES])
	assert_str(ending.outcome).is_equal(
		"William has reached 100, so the match is over. Emily and James share the win on 60."
	)


func test_r03_every_changed_value_changes_the_words_and_the_example() -> void:
	var seven: Dictionary[String, RuleReferenceEntry] = _with(&"queen_of_spades_points", 7)
	assert_str(seven["penalties"].text).contains("the queen of spades costs 7 points")
	assert_str(seven["penalties"].text).contains("One hand holds 20 points in all.")
	assert_int(seven["penalties"].example.points).is_equal(8)
	assert_array(seven["shooting_the_moon"].example.charged).is_equal([0, 20, 20, 20])
	assert_str(seven["shooting_the_moon"].text).contains("every other seat scores 20 points")
	var two: Dictionary[String, RuleReferenceEntry] = _with(&"heart_points", 2)
	assert_str(two["penalties"].text).contains("Each heart costs 2 points")
	assert_int(two["penalties"].example.points).is_equal(15)
	assert_array(two["shooting_the_moon"].example.taken).is_equal([39, 0, 0, 0])
	var subtract: Dictionary[String, RuleReferenceEntry] = _with(
		&"moon", HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	)
	assert_str(subtract["shooting_the_moon"].text).is_equal(
		(
			"A seat that takes all thirteen hearts and the queen of spades in one hand"
			+ " has 26 points taken off its score, and the other seats score nothing for it."
		)
	)
	assert_array(subtract["shooting_the_moon"].example.charged).is_equal([-26, 0, 0, 0])
	var any_card: Dictionary[String, RuleReferenceEntry] = _with(
		&"first_trick", HeartsPolicies.FirstTrick.ANY_CARD
	)
	assert_str(any_card["first_trick"].text).starts_with("A seat with no club may play any card")
	assert_str(_ids(any_card["first_trick"].example.legal)).is_equal("QS 8H 4D KD")
	var any_time: Dictionary[String, RuleReferenceEntry] = _with(
		&"hearts_breaking", HeartsPolicies.HeartsBreaking.ANY_TIME
	)
	assert_str(any_time["breaking_hearts"].text).is_equal("A heart may be led at any time.")
	assert_str(_ids(any_time["breaking_hearts"].example.legal)).is_equal("7H 3H 6S JD")
	var queen_breaks: Dictionary[String, RuleReferenceEntry] = _with(
		&"hearts_breaking", HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED
	)
	assert_str(queen_breaks["breaking_hearts"].text).contains("or the queen of spades")
	var left: Dictionary[String, RuleReferenceEntry] = _with(
		&"pass_cycle", HeartsPolicies.PassCycle.ALWAYS_LEFT
	)
	assert_str(left["passing"].text).starts_with(
		"Before every hand each seat gives 3 cards to the seat on its left."
	)
	assert_array(left["passing"].example.directions).is_equal(
		[
			Hearts.PassDirection.LEFT,
			Hearts.PassDirection.LEFT,
			Hearts.PassDirection.LEFT,
			Hearts.PassDirection.LEFT
		]
	)
	var none: Dictionary[String, RuleReferenceEntry] = _with(
		&"pass_cycle", HeartsPolicies.PassCycle.NONE
	)
	assert_str(none["passing"].text).is_equal("Nobody passes cards in this match.")
	assert_int(none["passing"].example.directions[0]).is_equal(Hearts.PassDirection.HOLD)
	var short: Dictionary[String, RuleReferenceEntry] = _with(&"target_score", 50)
	assert_str(short["match_end"].text).contains("reaches 50 points")
	assert_array(short["match_end"].example.totals).is_equal([51, 10, 38, 10])


func test_every_policy_combination_yields_a_complete_reference() -> void:
	var combinations: int = 0
	for run_index: int in range(108):
		var listed: Array[RuleReferenceEntry] = HeartsRulesReference.entries(
			HeartsSetup.snapshot_of(HeartsInvariants.ruleset_for(run_index))
		)
		assert_int(listed.size()).is_equal(KEYS.size())
		for entry: RuleReferenceEntry in listed:
			assert_str(entry.text).is_not_empty()
			if entry.example != null and entry.example.has_seat and entry.example.taken.is_empty():
				assert_int(entry.example.legal.size() + entry.example.illegal.size()).is_equal(
					entry.example.hand.size()
				)
				assert_array(entry.example.legal).is_not_empty()
		combinations += 1
	assert_int(combinations).is_equal(108)


func test_g03_h02_a_session_shows_its_own_rules_at_every_commentary_level() -> void:
	var texts: Array[String] = []
	for level: Commentary.Level in Commentary.levels():
		var setup: HandSetup = HandTestSupport.seeded(4)
		setup.ruleset = HandTestSupport.ruleset_with(&"queen_of_spades_points", 7)
		setup.commentary = level
		var harness: HandHarness = HandHarness.started(setup)
		harness.run()
		var calls: int = harness.table.calls.size() + harness.lines.calls.size()
		var digest: String = harness.digest()
		var listed: Array[RuleReferenceEntry] = harness.session.rules_reference()
		assert_int(listed.size()).is_equal(KEYS.size())
		assert_int(harness.table.calls.size() + harness.lines.calls.size()).is_equal(calls)
		assert_str(harness.digest()).is_equal(digest)
		var joined: PackedStringArray = PackedStringArray()
		for entry: RuleReferenceEntry in listed:
			joined.append(entry.text)
		texts.append("\n".join(joined))
		assert_str(texts[texts.size() - 1]).contains("the queen of spades costs 7 points")
	assert_str(texts[1]).is_equal(texts[0])
	assert_str(texts[2]).is_equal(texts[0])
	assert_array(HandHarness.new().session.rules_reference()).is_empty()
