# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
const K = CassinoPlay.Kind
const R = CassinoResult.Reason


func test_c03_ace_is_low_only_in_cassino() -> void:
	var ace: PlayingCard = PlayingCard.from_id(&"AC")
	assert_int(ace.rank).is_equal(14)
	assert_int(CassinoRules.value(ace)).is_equal(1)


func test_c01_c02_c08_c10_c11_generated_rounds() -> void:
	var worst: int = 0
	var at: String = ""
	var count: int = maxi(200, OS.get_environment("CASSINO_ROUNDS").to_int())
	for number: int in count:
		var rules: CassinoRuleset = CassinoRuleset.new()
		if number & 1:
			rules.raise_own = CassinoRuleset.Policy.OFF
		if number & 2:
			rules.sweeps = CassinoRuleset.Policy.OFF
		var game: CassinoRound = (
			CassinoMatch.start(number, CassinoMatch.Length.ONE_ROUND, rules).current
		)
		var state: CassinoState = game.state
		var random: DealRandom = DealRandom.from_seed(number + 1000)
		for step: int in 48:
			var start: int = Time.get_ticks_usec()
			var plays: Array[CassinoPlay] = CassinoRules.legal_plays(state, state.turn)
			var elapsed: int = Time.get_ticks_usec() - start
			if elapsed > worst:
				worst = elapsed
				at = (
					"seed %d step %d loose %d plays %d"
					% [number, step, state.loose.size(), plays.size()]
				)
			if (
				plays.is_empty()
				or not _conserved(state)
				or state.turn != step % 2
				or state.deal != 1 + (step >> 3)
			):
				fail("Invalid turn at seed %d step %d" % [number, step])
				return
			var play: CassinoPlay = plays[random.next_below(plays.size())]
			if not game.commit(state.turn, play).allowed:
				fail("Rejected generated play at seed %d step %d" % [number, step])
				return
		var score: CassinoScore = CassinoScore.new(state)
		var expected: int = 11 if score.cards[0] != score.cards[1] else 8
		if score.spades[0] == score.spades[1]:
			expected -= 1
		if state.last_capturer < 0:
			expected = 0
		if (
			not game.finished
			or not state.builds.is_empty()
			or not _conserved(state)
			or score.base[0] + score.base[1] != expected
		):
			fail("Invalid settlement at seed %d" % number)
			return
	print("Cassino max %d us at %s over %d rounds" % [worst, at, count])


func _conserved(state: CassinoState) -> bool:
	var cards: Array[PlayingCard] = state.stock.duplicate()
	cards.append_array(state.loose)
	for seat: int in 2:
		cards.append_array(state.hands[seat].cards())
		cards.append_array(state.taken[seat].cards())
	for pile: CassinoBuild in state.builds:
		var backed: bool = false
		for held: PlayingCard in state.hands[pile.owner].cards():
			if CassinoRules.value(held) == pile.value:
				backed = true
		if not backed:
			return false
		for group: CardList in pile.groups:
			var total: int = 0
			for card: PlayingCard in group.cards():
				total += CassinoRules.value(card)
				cards.append(card)
			if total != pile.value:
				return false
	var seen: Dictionary[PlayingCard, bool] = {}
	for card: PlayingCard in cards:
		seen[card] = true
	return cards.size() == 52 and seen.size() == 52


func _cards(ids: String) -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	for code: String in ids.split(" ", false):
		cards.append(PlayingCard.from_id(code))
	return cards


func _position(hand: String, loose: String, other: String = "") -> CassinoRound:
	var game: CassinoRound = CassinoMatch.start(42).current
	game.state.hands = [CardList.new(_cards(hand)), CardList.new(_cards(other))]
	game.state.loose = _cards(loose)
	game.state.stock.clear()
	return game


func test_c02_c03_c04_selection_rechecked_on_card_change() -> void:
	var game: CassinoRound = _position("8C 7C JC", "5D 3H 4C 4D 2S AH JD JS")
	var state: CassinoState = game.state
	var play: CassinoPlay = CassinoPlay.new(
		K.CAPTURE, PlayingCard.from_id("8C"), _cards("5D 3H 4C 4D")
	)
	assert_bool(CassinoRules.evaluate(state, 0, play).allowed).is_true()
	play.card = PlayingCard.from_id("7C")
	assert_int(game.commit(0, play).reason).is_equal(R.GROUPS)
	assert_int(state.hands[0].size()).is_equal(3)
	play.card = PlayingCard.from_id("8C")
	play.loose = _cards("4C 4C")
	assert_int(game.commit(0, play).reason).is_equal(R.SELECTION)
	play.loose = _cards("5D 2S AH 4C")
	assert_array(CassinoRules.evaluate(state, 0, play).evidence).is_equal(_cards("4C"))
	assert_int(game.commit(0, play).reason).is_equal(R.GROUPS)
	play.card = PlayingCard.from_id("JC")
	play.loose = _cards("JD JS")
	assert_array(CassinoRules.evaluate(state, 0, play).evidence).is_equal(_cards("JS"))
	assert_int(game.commit(0, play).reason).is_equal(R.FACE)
	play.loose = _cards("JD")
	assert_bool(CassinoRules.evaluate(state, 0, play).allowed).is_true()
	play.card = PlayingCard.from_id("8C")
	play.loose = _cards("5D 2S AH")
	assert_bool(game.commit(0, play).allowed).is_true()
	assert_array(state.loose).is_equal(_cards("3H 4C 4D JD JS"))


func test_c04_small_selections_against_brute_force() -> void:
	var random: DealRandom = DealRandom.from_seed(456)
	for sample: int in 40:
		var deck: Array[PlayingCard] = random.shuffled_deck()
		var held: PlayingCard = deck.pop_back()
		var state: CassinoState = CassinoState.new()
		state.hands[0].add(held)
		state.loose = deck.slice(0, 6)
		var groups: CassinoGroups = CassinoGroups.new(state.loose)
		var target: int = CassinoRules.value(held)
		var offered: Array[CassinoPlay] = CassinoRules.legal_plays(state, 0)
		for mask: int in range(1, 64):
			var cards: Array[PlayingCard] = groups.cards(mask)
			var play: CassinoPlay = CassinoPlay.new(K.CAPTURE, held, cards)
			var expected: bool = _brute(cards, target, 0)
			assert_bool(CassinoRules.evaluate(state, 0, play).allowed).is_equal(expected)
			var found: bool = false
			for option: CassinoPlay in offered:
				if option.same_as(play):
					assert_bool(found).is_false()
					found = true
			var total: int = 0
			for card: PlayingCard in cards:
				total += CassinoRules.value(card)
			if found or total == target:
				assert_bool(found).is_equal(expected)


func _brute(cards: Array[PlayingCard], target: int, subtotal: int) -> bool:
	if cards.is_empty():
		return subtotal == 0
	if target > 10:
		return cards.size() == 1 and cards[0].rank == target
	for card: PlayingCard in cards:
		var total: int = subtotal + CassinoRules.value(card)
		if total <= target:
			var rest: Array[PlayingCard] = cards.duplicate()
			rest.erase(card)
			if _brute(rest, target, total % target):
				return true
	return false


func test_c04_c05_crowded_table() -> void:
	for count: int in [24, 30]:
		var state: CassinoState = _position("TC 9C 8C 7C", "").state
		for rank: String in "A2345678":
			for suit: String in "DSHC":
				var card: PlayingCard = PlayingCard.from_id(rank + suit)
				if state.loose.size() < count and not state.hands[0].has(card):
					state.loose.append(card)
		var start: int = Time.get_ticks_usec()
		var offered: Array[CassinoPlay] = CassinoRules.legal_plays(state, 0)
		var selection: CassinoPlay = CassinoPlay.new(
			K.CAPTURE, PlayingCard.from_id("TC"), state.loose
		)
		var invalid: CassinoResult = CassinoRules.evaluate(state, 0, selection)
		selection.card = PlayingCard.from_id("7C" if count == 24 else "9C")
		if count == 30:
			selection.loose.erase(PlayingCard.from_id("3D"))
		var valid: CassinoResult = CassinoRules.evaluate(state, 0, selection)
		var elapsed: int = Time.get_ticks_usec() - start
		print("crowded ", count, " cards ", offered.size(), " plays ", elapsed, " us")
		assert_bool(valid.allowed).is_true()
		assert_int(invalid.reason).is_equal(R.GROUPS)
		assert_bool(offered.is_empty()).is_false()
		assert_int(elapsed).is_less(50000)


func test_c07_c08_join_alone_and_two_obligations() -> void:
	var game: CassinoRound = _position("5C 5H 7S", "", "7C")
	var five: CassinoBuild = CassinoBuild.new(5, [CardList.new(_cards("2D 3H"))], 1)
	var seven: CassinoBuild = CassinoBuild.new(7, [CardList.new(_cards("3D 4H"))], 0)
	game.state.builds = [five, seven]
	var wrong: CassinoPlay = CassinoPlay.new(
		K.CAPTURE, PlayingCard.from_id("7S"), [], [seven, five]
	)
	assert_array(CassinoRules.evaluate(game.state, 0, wrong).evidence).is_equal(five.cards())
	var join: CassinoPlay = CassinoPlay.new(K.BUILD, PlayingCard.from_id("5C"), [], [], 5)
	var result: CassinoResult = game.commit(0, join)
	(
		assert_bool(result.canonical.same_as(CassinoPlay.new(K.BUILD, join.card, [], [five], 5)))
		. is_true()
	)
	assert_bool(game.state.build_at(5).multiple).is_true()
	assert_int(game.state.build_at(5).owner).is_equal(0)
	game.state.turn = 0
	assert_int(CassinoRules.legal_plays(game.state, 0).size()).is_equal(2)


func test_c05_c06_c08_c09_raise_transfers_obligation_and_capture_releases_it() -> void:
	var game: CassinoRound = _position("3C 5H 8H", "2D 8D", "3S 8S")
	var state: CassinoState = game.state
	var build: CassinoPlay = CassinoPlay.new(
		K.BUILD, PlayingCard.from_id("3C"), _cards("2D"), [], 5
	)
	var unbacked: CassinoPlay = CassinoPlay.new(
		K.BUILD, PlayingCard.from_id("5H"), _cards("2D"), [], 7
	)
	assert_int(game.commit(0, unbacked).reason).is_equal(R.NO_MATCH)
	assert_bool(game.commit(0, build).allowed).is_true()
	var five: CassinoBuild = state.build_at(5)
	assert_bool(five.multiple).is_false()
	var increase: CassinoPlay = CassinoPlay.new(K.BUILD, PlayingCard.from_id("3S"), [], [five], 8)
	assert_bool(game.commit(1, increase).allowed).is_true()
	var eight: CassinoBuild = state.build_at(8)
	assert_int(eight.owner).is_equal(1)
	var trail: CassinoPlay = CassinoPlay.new(K.TRAIL, PlayingCard.from_id("5H"))
	assert_bool(game.commit(0, trail).allowed).is_true()
	var take: CassinoPlay = CassinoPlay.new(K.CAPTURE, PlayingCard.from_id("8S"), _cards("8D"))
	var refused: CassinoResult = game.commit(1, take)
	assert_int(refused.reason).is_equal(R.LAST_MATCH)
	assert_array(refused.evidence).contains(_cards("3C 2D 3S 8S"))
	assert_int(game.commit(1, CassinoPlay.new(K.TRAIL, take.card)).reason).is_equal(R.OWNER_TRAIL)
	take.builds = [eight]
	assert_bool(game.commit(1, take).allowed).is_true()
	assert_int(state.taken[1].size()).is_equal(5)


func test_c05_c06_c07_c09_join_raise_policy_and_whole_build_capture() -> void:
	var game: CassinoRound = _position("2H 5H 7S", "3H 4S", "AH 5D 6C")
	var state: CassinoState = game.state
	var five: CassinoBuild = CassinoBuild.new(5, [CardList.new(_cards("2C 3D"))], 0)
	state.builds.append(five)
	var settings: CassinoRuleset = CassinoRuleset.new()
	settings.raise_own = CassinoRuleset.Policy.OFF
	state.rules = settings.snapshot()
	settings.raise_own = CassinoRuleset.Policy.ON
	var increase: CassinoPlay = CassinoPlay.new(
		K.BUILD, PlayingCard.from_id("2H"), _cards("3H 4S"), [five], 7
	)
	assert_int(game.commit(0, increase).reason).is_equal(R.OWN_RAISE)
	state.rules = settings.snapshot()
	assert_bool(CassinoRules.evaluate(state, 0, increase).formed.multiple).is_true()
	var join: CassinoPlay = CassinoPlay.new(K.BUILD, increase.card, _cards("3H"), [], 5)
	assert_bool(game.commit(0, join).allowed).is_true()
	assert_int(state.builds.size()).is_equal(1)
	var pile: CassinoBuild = state.build_at(5)
	assert_bool(pile.multiple).is_true()
	increase = CassinoPlay.new(K.BUILD, PlayingCard.from_id("AH"), [], [pile], 6)
	assert_int(game.commit(1, increase).reason).is_equal(R.MULTIPLE)
	var take: CassinoPlay = CassinoPlay.new(K.CAPTURE, PlayingCard.from_id("5D"), [], [pile])
	assert_bool(game.commit(1, take).allowed).is_true()
	assert_int(state.taken[1].size()).is_equal(5)
	settings.set("sweeps", 77)
	assert_object(settings.snapshot()).is_null()
	for reason: CassinoResult.Reason in R.values():
		assert_str(CassinoRuleText.sentence(reason)).ends_with(".")


func test_c10_c11_real_sweep_residue_and_ties() -> void:
	var game: CassinoRound = _position("TD", "AS 9C", "2S")
	var state: CassinoState = game.state
	var sweep: CassinoPlay = CassinoPlay.new(K.CAPTURE, PlayingCard.from_id("TD"), state.loose)
	var trail: CassinoPlay = CassinoPlay.new(K.TRAIL, PlayingCard.from_id("2S"))
	assert_bool(game.commit(0, sweep).allowed).is_true()
	assert_bool(game.commit(1, trail).allowed).is_true()
	assert_array(state.sweeps).is_equal([1, 0])
	assert_int(state.taken[0].size()).is_equal(4)
	assert_array(CassinoScore.new(state).points).is_equal([9, 0])
	var settings: CassinoRuleset = CassinoRuleset.new()
	settings.sweeps = CassinoRuleset.Policy.OFF
	state.rules = settings.snapshot()
	assert_array(CassinoScore.new(state).points).is_equal([8, 0])
	state.taken[1] = CardList.new(_cards("3S 4S 5D 6C"))
	assert_array(CassinoScore.new(state).points).is_equal([4, 0])


func test_c01_c10_c12_no_capture_redeal_and_match_boundary() -> void:
	var game: CassinoMatch = CassinoMatch.start(42)
	var state: CassinoState = game.current.state
	assert_array(state.loose).is_equal(CassinoMatch.start(42).current.state.loose)
	assert_int(state.loose.size()).is_equal(4)
	assert_object(game.advance()).is_null()
	while not game.current.finished:
		var held: PlayingCard = state.hands[state.turn].cards()[0]
		(
			assert_bool(game.current.commit(state.turn, CassinoPlay.new(K.TRAIL, held)).allowed)
			. is_true()
		)
	assert_int(state.loose.size()).is_equal(52)
	assert_array(game.advance().points).is_equal([0, 0])
	assert_int(game.current.state.turn).is_equal(1)
	assert_int(game.current.dealer).is_equal(0)
	game.current = _position("AC", "AD")
	game.current.commit(0, CassinoPlay.new(K.CAPTURE, PlayingCard.from_id("AC"), _cards("AD")))
	assert_array(game.advance().points).is_equal([6, 0])
	assert_int(game.winner).is_equal(0)
	assert_object(game.advance()).is_null()
	game = CassinoMatch.start(42, CassinoMatch.Length.TO_21)
	game.current = _position("AC", "AD")
	game.current.commit(0, CassinoPlay.new(K.CAPTURE, PlayingCard.from_id("AC"), _cards("AD")))
	game.advance()
	assert_int(game.winner).is_equal(-1)
	game.totals = [21, 21]
	game.current.state.turn = -1
	game.advance()
	assert_int(game.winner).is_equal(-1)
	game.current.state.taken[1].add(PlayingCard.from_id("AC"))
	game.current.state.turn = -1
	game.advance()
	assert_int(game.winner).is_equal(1)
