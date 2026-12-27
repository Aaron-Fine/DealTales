# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Advice for the learner's turn and the look back at a scored hand.

const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const CONCEALED: Hearts.Visibility = Hearts.Visibility.CONCEALED
const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER


func _started(seed_value: int, visibility: Hearts.Visibility) -> HandHarness:
	return HandHarness.started(StandoutScript.setup(seed_value, visibility, Commentary.Level.OFF))


## Follows the advice from the pass to the last card. It is legal every
## time, changes nothing by being asked for and is the same whether the
## other hands are open or not.
func test_advice_is_legal_and_never_rests_on_what_is_shown() -> void:
	for seed_value: int in range(40, 52):
		var said: Array[String] = []
		for visibility: Hearts.Visibility in [OPEN, CONCEALED]:
			var harness: HandHarness = _started(seed_value, visibility)
			var words: PackedStringArray = PackedStringArray()
			harness.to_learner()
			while harness.results.is_empty() and words.size() < 20:
				var digest: String = harness.digest()
				var advice: HandAdvice = harness.session.advise()
				assert_str(harness.digest()).is_equal(digest)
				assert_str(advice.text).contains("You ")
				words.append(advice.text)
				if harness.phase() == HandObservation.Phase.PASS_INPUT:
					harness.table.choose_pass(HandTestSupport.ids(advice.cards))
				else:
					assert_array(harness.session.observe().legal_cards).contains(advice.cards)
					harness.table.choose(String(advice.cards[0].id))
				assert_int(harness.session.observe().refusal_count).is_equal(0)
				harness.run()
			assert_int(words.size()).is_greater(12)
			said.append("\n".join(words))
		assert_str(said[0]).is_equal(said[1])


func test_there_is_no_advice_when_it_is_not_the_learners_turn() -> void:
	var harness: HandHarness = _started(41, CONCEALED)
	harness.to_learner()
	harness.table.choose_pass(HandTestSupport.ids(harness.session.advise().cards))
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_ANIMATING)
	assert_object(harness.session.advise()).is_null()


## The learner's discard of the queen on this deal earns praise, as
## standout_cue_test shows. Asked for and followed, the same card earns
## none. Asked for on another turn it still does.
func test_following_advice_is_not_praised() -> void:
	for advised: bool in [true, false]:
		var plan: HandSetup = StandoutScript.setup(StandoutScript.QUEEN_DISCARD, OPEN)
		var harness: HandHarness = HandHarness.started(plan)
		var todo: Array[HandAction] = StandoutScript.learner_actions(StandoutScript.headless(plan))
		var guard: int = 0
		while guard < StandoutScript.GUARD and harness.results.is_empty():
			guard += 1
			var queen: bool = not todo.is_empty() and todo[0].cards.has(PlayingCard.from_id(&"QS"))
			if harness.phase() == HandObservation.Phase.LEARNER_INPUT and queen == advised:
				harness.session.advise()
			StandoutScript.step(harness, todo)
		var played: MatchResult = harness.results[-1]
		var praise: int = StandoutScript.standouts(played).size()
		assert_int(praise).is_equal(0 if advised else 1)


func test_one_trick_can_be_reviewed_in_play_and_thirteen_after_it() -> void:
	var harness: HandHarness = _started(41, CONCEALED)
	assert_array(harness.session.tricks_to_review()).is_empty()
	harness.to_learner()
	var most: int = 0
	while harness.results.is_empty():
		if harness.phase() == HandObservation.Phase.LEARNER_INPUT:
			most = maxi(most, harness.session.tricks_to_review().size())
		if not harness.act():
			break
		harness.run()
	assert_int(most).is_equal(1)
	var all: Array[TrickView] = harness.session.tricks_to_review()
	assert_int(all.size()).is_equal(13)
	var points: int = 0
	for index: int in range(all.size()):
		assert_int(all[index].number).is_equal(index + 1)
		assert_array(all[index].decisions).is_empty()
		points += all[index].points
	assert_int(points).is_equal(26)
	harness.session.restart()
	assert_array(harness.session.tricks_to_review()).is_empty()


func test_review_prefers_a_real_decision_to_the_last_forced_card() -> void:
	var harness: HandHarness = _started(41, CONCEALED)
	harness.to_learner()
	while harness.results.is_empty() and harness.act():
		harness.run()
	assert_int(harness.session.journal.history.size()).is_equal(13)
	assert_str(harness.session.journal.review).contains("legal choices")
	assert_bool(harness.session.journal.review.contains("only legal card")).is_false()
