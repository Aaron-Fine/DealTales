# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite

const Teacher = preload("res://addons/dealtales/cassino/cassino_teacher.gd")
const Reasons = preload("res://addons/dealtales/cassino/cassino_reasons.gd")


func test_public_inputs_and_claims() -> void:
	var heard: Dictionary[StringName,bool] = {}
	for number: int in 20:
		var game: CassinoRound = CassinoRound.new(DealRandom.from_seed(number + 1), number % 2)
		while not game.finished:
			var seen: Teacher.Observation = Teacher.Observation.new(game)
			var state: CassinoState = game.state
			var hidden: CardList = state.hands[1 - state.turn]
			state.hands[1 - state.turn] = CardList.new()
			state.stock.reverse()
			var twin: Teacher.Observation = Teacher.Observation.new(game)
			state.stock.reverse()
			state.hands[1 - state.turn] = hidden
			if twin.fingerprint() != seen.fingerprint():
				fail("Hidden input in observation")
				return
			var choices: Array[Teacher.Decision] = []
			for profile: Teacher.Profile in Teacher.Profile.values():
				var choice: Teacher.Decision = Teacher.choose(seen, profile)
				var repeat: Teacher.Decision = Teacher.choose(twin, profile)
				if (
					not choice.play.same_as(repeat.play)
					or choice.reason != repeat.reason
					or choice.support != repeat.support
					or not Reasons.holds(game, choice)
				):
					fail(
						(
							"False or private claim %s at seed %d turn %d"
							% [choice.reason, number + 1, game.history.size()]
						)
					)
					return
				heard[choice.reason] = true
				choices.append(choice)
			var forged: Teacher.Decision = Teacher.Decision.new(
				choices[0].play,
				&"take" if choices[0].play.kind == CassinoPlay.Kind.TRAIL else &"trail"
			)
			if Reasons.holds(game, forged):
				fail("Accepted a false claim")
				return
			game.commit(state.turn, choices[number % 3].play)

	for reason: StringName in Reasons.TEXT:
		assert_bool(heard.has(reason)).is_true()
