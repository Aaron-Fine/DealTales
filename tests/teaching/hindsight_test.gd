# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Looking back at a scored hand: only what was certain, only the learner's
## own cards, and the trick that cost the most.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER


## Tricks as "JAMES:9D LEARNER:QD ...", with the winner worked out by the
## rules.
func _tricks(lines: Array[String]) -> Array[TrickView]:
	var found: Array[TrickView] = []
	var rules: HeartsRules = HandTestSupport.rules()
	for line: String in lines:
		var plays: Array[TrickPlay] = []
		for word: String in line.split(" "):
			var seat: Hearts.Seat = Hearts.Seat[word.get_slice(":", 0)]
			plays.append(
				TrickPlay.new(seat, PlayingCard.from_id(StringName(word.get_slice(":", 1))))
			)
		found.append(
			TrickView.new(&"test.hand", found.size() + 1, rules.settle_trick(plays), [], [])
		)
	return found


func test_the_costliest_certain_duck_is_named() -> void:
	var back: Hindsight = (
		Hindsight
		. find(
			_tricks(
				[
					"JAMES:9D WILLIAM:2H EMILY:3D LEARNER:QD",
					"LEARNER:5D JAMES:6D WILLIAM:7S EMILY:4D",
					"JAMES:TC WILLIAM:3C EMILY:QS LEARNER:KC",
					"LEARNER:4C JAMES:5C WILLIAM:6C EMILY:3H",
				]
			)
		)
	)
	assert_int(back.trick).is_equal(3)
	assert_str(String(back.instead.id)).is_equal("4C")
	assert_str(back.text()).is_equal(
		(
			"Looking back: trick 3 cost you 13 points."
			+ " The four of clubs would have stayed under James’s ten."
		)
	)


func test_nothing_is_said_when_nothing_was_certain() -> void:
	# The learner led, so nothing lay above a lower card yet.
	(
		assert_object(
			(
				Hindsight
				. find(
					_tricks(
						[
							"LEARNER:QD JAMES:9D WILLIAM:2H EMILY:3D",
							"LEARNER:5D JAMES:6D WILLIAM:3H EMILY:4D",
						]
					)
				)
			)
		)
		. is_null()
	)
	# No lower diamond was held: the next one is higher than the nine.
	(
		assert_object(
			(
				Hindsight
				. find(
					_tricks(
						[
							"JAMES:9D WILLIAM:2H EMILY:3D LEARNER:QD",
							"LEARNER:JD JAMES:KD WILLIAM:3H EMILY:4D",
						]
					)
				)
			)
		)
		. is_null()
	)


func test_a_learner_who_took_everything_regrets_nothing() -> void:
	(
		assert_object(
			(
				Hindsight
				. find(
					_tricks(
						[
							"JAMES:9D WILLIAM:2H EMILY:3D LEARNER:QD",
							"LEARNER:5D JAMES:4D WILLIAM:6C EMILY:2D",
						]
					)
				)
			)
		)
		. is_null()
	)
