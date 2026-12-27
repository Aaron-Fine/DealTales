# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## What the thoughtful profiles learned from the expert review: spend a
## high card where it costs nothing, and do not let a moon run.

const POSITIONAL: StrategyProfile.Kind = StrategyProfile.Kind.POSITIONAL
const TRACKING: StrategyProfile.Kind = StrategyProfile.Kind.CARD_TRACKING
const EMILY: Hearts.Seat = Hearts.Seat.EMILY
const JAMES: Hearts.Seat = Hearts.Seat.JAMES
const OPENING: String = "W:2C E:TC L:AC J:QC"


func test_the_first_trick_is_won_with_the_highest_card_because_it_is_free() -> void:
	var seen: SeatObservation = ProfileFixture.observation(EMILY, "3C KC 5D QS 4H", [], "W:2C")
	for kind: StrategyProfile.Kind in [POSITIONAL, TRACKING]:
		assert_str(ProfileFixture.choice(kind, seen)).is_equal("KC free_first_trick")


func test_a_trick_that_cannot_be_ducked_is_won_with_the_highest_card() -> void:
	var clubs: SeatObservation = ProfileFixture.observation(
		JAMES, "KC JC 2D", [OPENING], "W:5C E:9H L:7C"
	)
	# The queen of spades would add 13 to her own trick, so the king goes.
	var spades: SeatObservation = ProfileFixture.observation(
		JAMES, "QS KS 2D", [OPENING], "W:5S E:9H L:7S"
	)
	for kind: StrategyProfile.Kind in [POSITIONAL, TRACKING]:
		assert_str(ProfileFixture.choice(kind, clubs)).is_equal("KC spend_high")
		assert_str(ProfileFixture.choice(kind, spades)).is_equal("KS spend_high")


func test_a_seat_with_every_point_so_far_is_kept_from_the_moon() -> void:
	var taken: Array[String] = [OPENING, "L:QS J:KS W:AS E:JS"]
	# Last to play, Emily takes one heart off William's trick.
	var last: SeatObservation = ProfileFixture.observation(
		EMILY, "QD 2D 9C 4H", taken, "L:3D J:5H W:JD"
	)
	# Out of the suit, she gives him no heart.
	var out: SeatObservation = ProfileFixture.observation(EMILY, "KD 5D 9H", taken, "W:7C")
	for kind: StrategyProfile.Kind in [POSITIONAL, TRACKING]:
		assert_str(ProfileFixture.choice(kind, last)).is_equal("QD stop_moon")
		assert_str(ProfileFixture.choice(kind, out)).is_equal("KD stop_moon")
	# Somebody else has a point as well, so nobody can shoot the moon.
	var shared: Array[String] = taken.duplicate()
	shared.append("W:3C E:6C L:KC J:2H")
	var over: SeatObservation = ProfileFixture.observation(EMILY, "KD 5D 9H", shared, "W:7C")
	assert_str(ProfileFixture.choice(POSITIONAL, over)).is_equal("9H discard_heart")
