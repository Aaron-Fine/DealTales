# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Techniques in layers: how a planner weighs them, which one gives the
## reason, and how a host changes a player. The two-player games' own
## techniques are tested beside their rules.


## Wants the king of spades gone, whatever it costs.
class NoKing:
	extends DuelTechnique
	var strength: float = 0.0

	func _init(how_much: float) -> void:
		key = &"no_king"
		title = "Away with the king"
		idea = "A test’s own idea."
		strength = how_much

	func value(_outlook: DuelOutlook, move: DuelMove) -> float:
		return strength if move.card == PlayingCard.from_id(&"KS") else 0.0

	func explain(_outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		if instead == null:
			return null
		return because(move, "The king goes, not %s." % instead.card.id)


## Ten cards after a draw, with the king of spades safe in a run.
func _discarding() -> GinView:
	var game: GinGame = DuelTestSupport.gin(
		"JS QS KS 2C 3C 4C 7H 9D 5S TD 8C", "AC AD AH 2D 2H 3D 3H 4D 4H 6S", "6D"
	)
	game.phase = GinGame.DISCARD
	return game.view(Duel.Seat.LEARNER) as GinView


func _james() -> DuelProfile:
	return DuelKit.profile(Duel.GameId.GIN, Duel.Character.JAMES)


func test_a_layer_that_changes_the_choice_gives_the_reason() -> void:
	var plain: DuelChoice = DuelPlanner.new(_james()).choose(_discarding())
	assert_str(String(plain.move.card.id)).is_equal("TD")
	assert_str(String(plain.reason)).is_equal("dearest_loose")
	var odd: DuelProfile = _james().with_technique(NoKing.new(50.0))
	var choice: DuelChoice = DuelPlanner.new(odd).choose(_discarding())
	assert_str(String(choice.move.card.id)).is_equal("KS")
	assert_str(String(choice.reason)).is_equal("no_king")
	assert_str(choice.why).is_equal("The king goes, not TD.")


func test_a_layer_too_weak_to_change_the_choice_stays_silent() -> void:
	var odd: DuelProfile = _james().with_technique(NoKing.new(50.0), 0.01)
	var choice: DuelChoice = DuelPlanner.new(odd).choose(_discarding())
	assert_str(String(choice.move.card.id)).is_equal("TD")
	assert_str(String(choice.reason)).is_equal("dearest_loose")


func test_changing_a_profile_leaves_the_first_one_as_it_was() -> void:
	var first: DuelProfile = _james()
	var changed: DuelProfile = first.with_technique(NoKing.new(1.0), 2.0).without(&"knock_at_once")
	assert_bool(first.has(&"no_king")).is_false()
	assert_bool(first.has(&"knock_at_once")).is_true()
	assert_float(changed.weight_of(&"no_king")).is_equal(2.0)
	assert_bool(changed.has(&"knock_at_once")).is_false()
	# The same key again takes the place of the first.
	var count: int = changed.techniques().size()
	assert_int(changed.with_technique(NoKing.new(9.0)).techniques().size()).is_equal(count)


func test_a_host_can_seat_a_player_of_its_own() -> void:
	var usual: DuelSetup = DuelSetup.of(Duel.GameId.CASSINO, 5)
	usual.opponent = Duel.Character.EMILY
	var changed: DuelSetup = DuelSetup.of(Duel.GameId.CASSINO, 5)
	changed.opponent = Duel.Character.EMILY
	changed.opponent_profile = DuelKit.profile(Duel.GameId.CASSINO, Duel.Character.JAMES)
	var as_james: DuelSetup = DuelSetup.of(Duel.GameId.CASSINO, 5)
	var ways: Array[Array] = []
	for setup: DuelSetup in [usual, changed, as_james]:
		ways.append(DuelRunner.play(setup, Duel.Character.WILLIAM).scores)
	assert_array(ways[1]).is_equal(ways[2])
	assert_array(ways[0]).is_not_equal(ways[1])


func test_every_shipped_technique_can_be_read_about() -> void:
	for game: Duel.GameId in Duel.games():
		for who: Duel.Character in Duel.characters():
			for technique: DuelTechnique in DuelKit.profile(game, who).techniques():
				assert_str(String(technique.key)).is_not_empty()
				assert_str(technique.title).is_not_empty()
				assert_str(technique.idea).is_not_empty()


func test_odds_are_those_of_a_drawn_hand() -> void:
	# Two of ten cards wanted, three drawn: 1 - (8/10)(7/9)(6/8).
	assert_float(DuelOutlook.odds(2, 10, 3)).is_equal_approx(8.0 / 15.0, 0.0001)
	assert_float(DuelOutlook.odds(1, 4, 4)).is_equal(1.0)
	assert_float(DuelOutlook.odds(0, 4, 4)).is_equal(0.0)
