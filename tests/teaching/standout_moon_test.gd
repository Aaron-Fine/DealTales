# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The standout judge's moon guard on written-out positions. A comparison
## is made only where no seat can take every penalty card any more,
## whichever of the two compared cards is played. J1 and J2 of the judge
## review. Every history here is one a table could have played.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER


func _judged(
	hand: String,
	open_trick: String,
	chosen: String,
	settled: Array[String],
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


## J1 of the judge review. The moon must be out of reach whichever of the
## two compared cards is played. A card worth nothing adds no penalty card
## to the trick, so with it the one holder may still be alone.
func test_j1_a_comparison_that_leaves_a_moon_possible_is_not_made() -> void:
	var any_card: HeartsRuleset = HandTestSupport.ruleset_with(
		&"first_trick", HeartsPolicies.FirstTrick.ANY_CARD
	)
	# James took the two of hearts in the first trick. Emily is winning a
	# trick of diamonds with no penalty card in it and the learner, void,
	# plays last. With the five of spades James stays the only holder.
	var settled: Array[String] = ["E:2C L:3C J:AC W:2H"]
	var open_trick: String = "J:2D W:3D E:AD"
	var verdict: StandoutVerdict = _judged("QS 5S", open_trick, "QS", settled, 3, any_card)
	assert_bool(verdict.is_standout).is_false()
	assert_str(_reason(verdict)).is_equal("moon_open")
	assert_int(verdict.points).is_equal(13)
	# Against a heart the trick holds a penalty card either way and Emily
	# takes it: that comparison stands, and it is the only one made.
	var with_heart: StandoutVerdict = _judged("QS 5S 4H", open_trick, "QS", settled, 3, any_card)
	assert_bool(with_heart.is_standout).is_true()
	assert_int(with_heart.points).is_equal(12)
	assert_str(String(with_heart.alternative.id)).is_equal("4H")
	assert_str(HandTestSupport.ids(with_heart.alternatives)).is_equal("4H")
	# Asked for thirteen, the comparison that reaches it is the unsafe one.
	var strict: StandoutVerdict = _judged("QS 5S 4H", open_trick, "QS", settled, 13, any_card)
	assert_str(_reason(strict)).is_equal("moon_open")


## J2 of the judge review. The one holder has played to this trick and is
## not winning it, so whoever takes the trick is a second holder: the
## learner need not play last for that to be certain.
func test_j2_a_holder_who_has_lost_the_trick_cannot_take_its_penalty_card() -> void:
	var settled: Array[String] = ["W:2C E:3C L:4C J:AC", "J:2D W:AD E:3D L:2H"]
	var verdict: StandoutVerdict = _judged("QS 3H", "W:4D E:KD", "QS", settled)
	assert_bool(verdict.is_standout).is_true()
	assert_bool(verdict.last_to_play).is_false()
	assert_int(verdict.points).is_equal(12)
	assert_str(String(verdict.case_key())).is_equal("discard_penalty")
	# With a plain card as the only other choice the trick need hold no
	# penalty card, and William may stay the only holder.
	assert_str(_reason(_judged("QS 5S", "W:4D E:KD", "QS", settled))).is_equal("moon_open")
	# While William is still winning the trick the penalty may go to him.
	assert_str(_reason(_judged("QS 3H", "W:KD E:4D", "QS", settled))).is_equal("moon_open")


## The holder is still to play, and every diamond above the card winning
## the trick has been played: the holder cannot take it.
func test_j2_a_holder_with_no_higher_card_left_cannot_take_the_trick() -> void:
	# James alone holds a penalty card and plays after the learner. Every
	# diamond above William's ten has been played, so James cannot take
	# the trick and its penalty card goes to William.
	var settled: Array[String] = [
		"W:2C E:3C L:4C J:AC", "J:KD W:JD E:QD L:2H", "J:3D W:AD E:4D L:5S"
	]
	var verdict: StandoutVerdict = _judged("QS 4H", "W:TD E:5D", "QS", settled)
	assert_bool(verdict.is_standout).is_true()
	assert_bool(verdict.last_to_play).is_false()
	assert_int(verdict.points).is_equal(12)
	# With the nine winning, the ten is still out and James may take it.
	assert_str(_reason(_judged("QS 4H", "W:9D E:5D", "QS", settled))).is_equal("moon_open")
