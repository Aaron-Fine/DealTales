# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite


func test_coach_and_cassino_judge_agree_on_the_playtest_deals() -> void:
	for number: int in [4, 13, 17]:
		var setup: DuelSetup = DuelSetup.of(Duel.GameId.CASSINO, number)
		setup.opponent = Duel.Character.WILLIAM
		var session: DuelSession = DuelSession.new(setup)
		var turns: int = 0
		for step: int in range(600):
			var beat: DuelBeat = session.next()
			if beat != null:
				if beat.line != null:
					assert_bool(beat.line.kind == DuelLine.Kind.VERDICT).is_false()
				continue
			if session.is_deal_over() or session.is_match_over():
				break
			var pick: DuelChoice = session.advise()
			turns += 1
			if number == 13 and turns == 5:
				assert_str(pick.move.fingerprint()).is_equal("take TD [4D 6D TS] [] 0")
				var verdict: DuelVerdict = CassinoJudge.new().judge(
					session.view_for_stand_in(), pick.move
				)
				assert_int(verdict.kind).is_not_equal(DuelVerdict.Kind.REMARK)
			assert_bool(session.offer(pick.move).allowed).is_true()
		assert_int(turns).is_equal(24)


func test_exercises_are_repeatable_and_have_real_alternatives() -> void:
	var choices: Dictionary = {}
	for topic: CardExercise.Topic in CardExercise.Topic.values():
		for number: int in range(1, 21):
			var item: CardExercise = CardExercise.make(topic, number)
			assert_array(item.options).is_equal(CardExercise.make(topic, number).options)
			assert_int(item.values.size()).is_greater(1)
			assert_int(item.hints.size()).is_equal(2)
			assert_str(item.feedback(item.best())).contains("fits the goal")
			if topic == CardExercise.Topic.KNOCK:
				choices[item.options[item.best()]] = true
	assert_int(choices.size()).is_equal(2)


func test_exercises_explain_the_coach_preference_even_after_a_different_choice() -> void:
	for kind: CardExercise.Topic in [CardExercise.Topic.PASS, CardExercise.Topic.KNOCK]:
		for number: int in range(1, 21):
			var item: CardExercise = CardExercise.make(kind, number)
			for index: int in range(item.options.size()):
				assert_str(item.feedback(index)).contains("The coach")
