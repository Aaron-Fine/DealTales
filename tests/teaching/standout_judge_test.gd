# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The standout judge on written-out positions: each case it accepts and
## each near miss it declines. N01: a forced play, a play with nothing
## worse to compare, an uncertain comparison and a lucky result earn no
## verdict. Every position is what the learner's seat observes, nothing
## more.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER
const DECLINED_NONE: StandoutVerdict.Declined = StandoutVerdict.Declined.NONE
## The learner took the first trick and nobody holds a penalty card.
const NO_HOLDER: Array[String] = ["W:2C E:TC L:AC J:6C"]
## James then took the two of hearts.
const ONE_HOLDER: Array[String] = ["W:2C E:TC L:AC J:6C", "L:3D J:KD W:2H E:4D"]
## Emily then took the three of hearts, so no seat can shoot the moon.
const TWO_HOLDERS: Array[String] = [
	"W:2C E:TC L:AC J:6C", "L:3D J:KD W:2H E:4D", "J:5D W:3H E:AD L:6D"
]
## The learner plays last. The queen of spades lies under Emily's jack.
const QUEEN_ON_CLUBS: String = "J:9C W:QS E:JC"


func _judged(
	hand: String,
	open_trick: String,
	chosen: String,
	settled: Array[String] = TWO_HOLDERS,
	least: int = CueThresholds.DEFAULT_STANDOUT_POINTS,
	ruleset: HeartsRuleset = null
) -> StandoutVerdict:
	var source: HeartsRuleset = ruleset if ruleset != null else HandTestSupport.standard_ruleset()
	var seen: SeatObservation = ProfileFixture.observation(
		LEARNER, hand, settled, open_trick, source
	)
	return StandoutJudge.judge(
		seen, PlayingCard.from_id(StringName(chosen)), HeartsSetup.snapshot_of(source), least
	)


func _reason(verdict: StandoutVerdict) -> String:
	return String(verdict.declined_key())


func test_ducking_under_the_winner_when_last_avoids_the_points_on_the_table() -> void:
	var verdict: StandoutVerdict = _judged("5C KC 4S 8H", QUEEN_ON_CLUBS, "5C")
	assert_bool(verdict.is_standout).is_true()
	assert_str(String(verdict.objective_key())).is_equal("trick_points_avoided")
	assert_str(String(verdict.case_key())).is_equal("duck_under")
	assert_int(verdict.points).is_equal(13)
	assert_int(verdict.threshold).is_equal(3)
	assert_str(HandTestSupport.ids([verdict.chosen, verdict.winning])).is_equal("5C JC")
	assert_str(String(verdict.alternative.id)).is_equal("KC")
	assert_str(HandTestSupport.ids(verdict.alternatives)).is_equal("KC")
	assert_int(verdict.table_points).is_equal(13)
	assert_bool(verdict.last_to_play).is_true()
	assert_int(verdict.legal_count).is_equal(2)
	assert_int(verdict.seat).is_equal(LEARNER)


func test_only_the_points_already_on_the_table_count_as_avoided() -> void:
	# Three hearts on the table. The queen of hearts would win them and
	# add her own point, which is not counted: three.
	var hearts: String = "J:9H W:TH E:JH"
	var verdict: StandoutVerdict = _judged("5H QH 2S", hearts, "5H")
	assert_bool(verdict.is_standout).is_true()
	assert_int(verdict.points).is_equal(3)
	assert_int(verdict.table_points).is_equal(3)
	# One point more is asked for: the same play is below the threshold.
	var stricter: StandoutVerdict = _judged("5H QH 2S", hearts, "5H", TWO_HOLDERS, 4)
	assert_str(_reason(stricter)).is_equal("below_threshold")
	assert_int(stricter.points).is_equal(3)
	# The values are the ruleset's: hearts worth two make it six.
	var dear: HeartsRuleset = HandTestSupport.ruleset_with(&"heart_points", 2)
	assert_int(_judged("5H QH 2S", hearts, "5H", TWO_HOLDERS, 4, dear).points).is_equal(6)
	assert_bool(_judged("5H QH 2S", hearts, "5H", TWO_HOLDERS, 4, dear).is_standout).is_true()


func test_near_miss_keeping_the_queen_off_a_trick_she_would_win_is_no_standout() -> void:
	# No points on the table. The queen would win and cost thirteen, but
	# that is her own cost, not something the trick held.
	var verdict: StandoutVerdict = _judged("QS 5S 2D", "J:9S W:2D E:JS", "5S")
	assert_bool(verdict.is_standout).is_false()
	assert_str(_reason(verdict)).is_equal("no_worse_choice")
	assert_int(verdict.table_points).is_equal(0)


func test_a_certain_winner_is_counted_from_the_cards_played_when_not_last() -> void:
	# The ace of clubs went in the first trick, so the king is the top
	# club left and takes the trick whatever James plays.
	var verdict: StandoutVerdict = _judged("5C KC 4S", "W:JC E:QS", "5C")
	assert_bool(verdict.is_standout).is_true()
	assert_bool(verdict.last_to_play).is_false()
	assert_int(verdict.points).is_equal(13)
	assert_str(String(verdict.alternative.id)).is_equal("KC")


func test_near_miss_a_card_that_only_might_win_is_uncertain() -> void:
	# The king of clubs is in another hand, so the queen may or may not win.
	var verdict: StandoutVerdict = _judged("5C QC 4S", "W:JC E:QS", "5C")
	assert_bool(verdict.is_standout).is_false()
	assert_str(_reason(verdict)).is_equal("uncertain")
	assert_object(verdict.alternative).is_null()


func test_near_miss_a_forced_play_is_never_a_standout() -> void:
	var verdict: StandoutVerdict = _judged("5C 4S 8H", QUEEN_ON_CLUBS, "5C")
	assert_bool(verdict.is_standout).is_false()
	assert_str(_reason(verdict)).is_equal("forced")
	assert_int(verdict.legal_count).is_equal(1)
	# A card the rules bar is not a choice either.
	assert_str(_reason(_judged("5C KC 4S", QUEEN_ON_CLUBS, "4S"))).is_equal("forced")


func test_near_miss_equal_outcomes_are_no_standout() -> void:
	# Both clubs lose to the jack: neither takes the queen.
	var verdict: StandoutVerdict = _judged("5C 7C 4S", QUEEN_ON_CLUBS, "5C")
	assert_str(_reason(verdict)).is_equal("no_worse_choice")
	assert_str(_reason(_judged("5C 7C 4S", QUEEN_ON_CLUBS, "7C"))).is_equal("no_worse_choice")


func test_near_miss_taking_the_trick_is_never_a_standout() -> void:
	assert_str(_reason(_judged("5C KC 4S", QUEEN_ON_CLUBS, "KC"))).is_equal("risks_trick")
	# Also when the trick is empty of points: a lucky safe win is no skill.
	assert_str(_reason(_judged("5C KC", "J:9C W:2S E:JC", "KC"))).is_equal("risks_trick")


func test_near_miss_a_small_difference_is_below_the_threshold() -> void:
	var one_heart: String = "J:9C W:5H E:JC"
	var verdict: StandoutVerdict = _judged("5C KC 4S", one_heart, "5C")
	assert_str(_reason(verdict)).is_equal("below_threshold")
	assert_int(verdict.points).is_equal(1)
	assert_bool(_judged("5C KC 4S", one_heart, "5C", TWO_HOLDERS, 1).is_standout).is_true()


func test_zero_switches_the_judge_off() -> void:
	var verdict: StandoutVerdict = _judged("5C KC 4S", QUEEN_ON_CLUBS, "5C", TWO_HOLDERS, 0)
	assert_bool(verdict.is_standout).is_false()
	assert_str(_reason(verdict)).is_equal("off")


func test_a_lead_is_never_judged() -> void:
	assert_str(_reason(_judged("5C KC 4S", "", "5C"))).is_equal("on_lead")


func test_discarding_the_queen_when_void_sheds_her_points() -> void:
	var verdict: StandoutVerdict = _judged("QS 4S 7C", "W:9D E:TD", "QS")
	assert_bool(verdict.is_standout).is_true()
	assert_str(String(verdict.objective_key())).is_equal("penalty_points_shed")
	assert_str(String(verdict.case_key())).is_equal("discard_penalty")
	assert_int(verdict.points).is_equal(13)
	assert_int(verdict.chosen_points).is_equal(13)
	assert_str(String(verdict.alternative.id)).is_equal("4S")
	assert_str(HandTestSupport.ids(verdict.alternatives)).is_equal("4S 7C")
	assert_bool(verdict.last_to_play).is_false()
	# Against a heart she sheds twelve more, against a club thirteen.
	var mixed: StandoutVerdict = _judged("QS KH 7C", "W:9D E:TD", "QS")
	assert_int(mixed.points).is_equal(13)
	assert_str(String(mixed.alternative.id)).is_equal("7C")
	assert_str(HandTestSupport.ids(mixed.alternatives)).is_equal("KH 7C")
	assert_int(_judged("QS KH", "W:9D E:TD", "QS").points).is_equal(12)


func test_near_miss_a_discard_that_sheds_less_than_another_would() -> void:
	# A heart goes while the queen stays: another card would shed more.
	assert_str(_reason(_judged("QS KH 7C", "W:9D E:TD", "KH"))).is_equal("no_worse_choice")
	# A card worth nothing sheds nothing.
	assert_str(_reason(_judged("QS 4S 7C", "W:9D E:TD", "4S"))).is_equal("no_worse_choice")
	# A heart shed against a club is one point: real, and too small.
	var heart: StandoutVerdict = _judged("KH 7C", "W:9D E:TD", "KH")
	assert_str(_reason(heart)).is_equal("below_threshold")
	assert_int(heart.points).is_equal(1)


func test_policy_a_queen_worth_nothing_is_never_shed_for_credit() -> void:
	var free: HeartsRuleset = HandTestSupport.ruleset_with(&"queen_of_spades_points", 0)
	var verdict: StandoutVerdict = _judged("QS 4S 7C", "W:9D E:TD", "QS", TWO_HOLDERS, 1, free)
	assert_bool(verdict.is_standout).is_false()
	assert_str(_reason(verdict)).is_equal("no_worse_choice")
	# Nor is a trick that holds only her worth avoiding.
	var duck: StandoutVerdict = _judged("5C KC", QUEEN_ON_CLUBS, "5C", TWO_HOLDERS, 1, free)
	assert_str(_reason(duck)).is_equal("no_worse_choice")


func test_policy_the_first_trick_bar_leaves_the_queen_no_choice() -> void:
	# Void in clubs on the first trick. Under the standard rules the queen
	# may not be discarded there, so she is no choice and the spade that
	# goes instead sheds nothing.
	var first: Array[String] = []
	assert_str(_reason(_judged("QS 4S 7D", "W:2C E:TC", "QS", first))).is_equal("forced")
	assert_str(_reason(_judged("QS 4S 7D", "W:2C E:TC", "4S", first))).is_equal("no_worse_choice")
	# Where any card may be played she can go, but nobody holds a penalty
	# card yet, so the moon is open and the judge says nothing.
	var any_card: HeartsRuleset = HandTestSupport.ruleset_with(
		&"first_trick", HeartsPolicies.FirstTrick.ANY_CARD
	)
	var verdict: StandoutVerdict = _judged("QS 4S 7D", "W:2C E:TC", "QS", first, 3, any_card)
	assert_str(_reason(verdict)).is_equal("moon_open")
	assert_int(verdict.points).is_equal(13)


func test_the_queen_under_a_higher_spade_sheds_her_points() -> void:
	var verdict: StandoutVerdict = _judged("QS 5S 2D", "E:KS", "QS")
	assert_bool(verdict.is_standout).is_true()
	assert_str(String(verdict.case_key())).is_equal("under_higher")
	assert_str(String(verdict.objective_key())).is_equal("penalty_points_shed")
	assert_int(verdict.points).is_equal(13)
	assert_str(HandTestSupport.ids([verdict.alternative, verdict.winning])).is_equal("5S KS")
	# The ace would take the trick and shed nothing: as certain.
	var with_ace: StandoutVerdict = _judged("QS AS 2D", "E:KS", "QS")
	assert_bool(with_ace.is_standout).is_true()
	assert_str(String(with_ace.alternative.id)).is_equal("AS")
	# Over a lower spade the queen may win the trick: nothing is certain.
	assert_str(_reason(_judged("QS 5S 2D", "E:JS", "QS"))).is_equal("risks_trick")
	# Keeping her and playing the low spade sheds nothing.
	assert_str(_reason(_judged("QS 5S 2D", "E:KS", "5S"))).is_equal("no_worse_choice")


func test_policy_while_a_moon_is_possible_the_judge_says_nothing() -> void:
	# Nobody holds a penalty card: whoever takes the queen could go on to
	# take everything.
	var open_moon: StandoutVerdict = _judged("5C KC 4S", QUEEN_ON_CLUBS, "5C", NO_HOLDER)
	assert_str(_reason(open_moon)).is_equal("moon_open")
	assert_int(open_moon.points).is_equal(13)
	# Only the learner holds one: taking the queen could be their own moon.
	var own: Array[String] = ["W:2C E:TC L:AC J:6C", "L:KD J:3D W:2H E:4D"]
	assert_str(_reason(_judged("5C KC 4S", QUEEN_ON_CLUBS, "5C", own))).is_equal("moon_open")
	# Only James holds one and James is winning the trick: his moon lives.
	var to_james: String = "J:JC W:QS E:9C"
	assert_str(_reason(_judged("5C KC 4S", to_james, "5C", ONE_HOLDER))).is_equal("moon_open")
	# Only James holds one and the learner is not last: who wins is open.
	assert_str(_reason(_judged("QS 4S 7C", "W:9D E:TD", "QS", ONE_HOLDER))).is_equal("moon_open")
	# Only James holds one, the learner is last and Emily takes the queen:
	# two seats hold penalty cards whichever card is played.
	var settled: StandoutVerdict = _judged("5C KC 4S", QUEEN_ON_CLUBS, "5C", ONE_HOLDER)
	assert_bool(settled.is_standout).is_true()
	# Both moon policies score a moon, so both are guarded alike.
	for moon: HeartsPolicies.Moon in [
		HeartsPolicies.Moon.ADD_TO_OTHERS, HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	]:
		var ruleset: HeartsRuleset = HandTestSupport.ruleset_with(&"moon", moon)
		var guarded: StandoutVerdict = _judged(
			"5C KC 4S", QUEEN_ON_CLUBS, "5C", NO_HOLDER, 3, ruleset
		)
		assert_str(_reason(guarded)).is_equal("moon_open")


func test_a_hand_begun_mid_way_cannot_be_counted() -> void:
	# The lesson position has no history: the king's rank among the clubs
	# left is unknown, and so is who holds penalty cards.
	var rules: HeartsRules = HandTestSupport.rules()
	var state: HeartsState = HandTestSupport.state(
		["JC 4D 7D KH", "3C 9C 8D 5H", "5C KC 4S 8H", "QS AD 6D 2H"],
		Hearts.Seat.WILLIAM,
		true,
		false
	)
	HandTestSupport.commit(rules, state, "JC 9C")
	var third: SeatObservation = SeatObservation.from_state(state, LEARNER, rules)
	var five: PlayingCard = PlayingCard.from_id(&"5C")
	assert_str(_reason(StandoutJudge.judge(third, five, rules.snapshot, 1))).is_equal("uncertain")
	# Last to play, the comparison is certain and the moon is not.
	var late: HeartsState = HandTestSupport.state(
		["QS 4D 7D KH", "JC 3C 8D 5H", "5C KC 4S 8H", "9C AD 6D 2H"], Hearts.Seat.JAMES, true, false
	)
	HandTestSupport.commit(rules, late, "9C QS JC")
	var last: SeatObservation = SeatObservation.from_state(late, LEARNER, rules)
	assert_str(_reason(StandoutJudge.judge(last, five, rules.snapshot, 1))).is_equal("moon_open")
	# Under the lesson's ruleset no moon is scored, so the same play counts.
	var lesson: HeartsFixture = load(HeartsFixture.LAST_CLUB_PATH)
	var plain: HeartsRulesSnapshot = HeartsSetup.snapshot_of(lesson.ruleset)
	var verdict: StandoutVerdict = StandoutJudge.judge(last, five, plain, 3)
	assert_bool(verdict.is_standout).is_true()
	assert_int(verdict.points).is_equal(13)


func test_the_judge_reads_only_the_observation_and_changes_nothing() -> void:
	var seen: SeatObservation = ProfileFixture.observation(
		LEARNER, "5C KC 4S 8H", TWO_HOLDERS, QUEEN_ON_CLUBS
	)
	var untouched: String = seen.fingerprint()
	var rules: HeartsRulesSnapshot = HeartsSetup.snapshot_of(HandTestSupport.standard_ruleset())
	var first: StandoutVerdict = StandoutJudge.judge(seen, PlayingCard.from_id(&"5C"), rules, 3)
	var second: StandoutVerdict = StandoutJudge.judge(seen, PlayingCard.from_id(&"5C"), rules, 3)
	assert_str(seen.fingerprint()).is_equal(untouched)
	assert_str(second.fingerprint()).is_equal(first.fingerprint())
	assert_str(first.fingerprint()).contains("none/trick_points_avoided/duck_under points=13>=3")
