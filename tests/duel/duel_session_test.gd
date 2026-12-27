# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The match a scene pulls from: order, pauses, resuming and what it says.


func _setup(game: Duel.GameId, seed_value: int = 5) -> DuelSetup:
	return DuelSetup.of(game, seed_value)


## Pulls until the session waits. A pull that never ends is a failure.
func _drain(session: DuelSession) -> Array[DuelBeat]:
	var beats: Array[DuelBeat] = []
	while beats.size() < 500:
		var beat: DuelBeat = session.next()
		if beat == null:
			return beats
		beats.append(beat)
	fail("the session does not stop")
	return beats


func _story(session: DuelSession, moves: int) -> Array[String]:
	var told: Array[String] = []
	var coach: DuelStrategy = DuelKit.strategy(session.setup.rules.game, Duel.Character.WILLIAM)
	for _index: int in range(moves):
		for beat: DuelBeat in _drain(session):
			told.append(beat.event.text if beat.event != null else "- " + beat.line.text)
		if session.is_match_over():
			break
		if session.is_deal_over():
			session.deal_next()
		else:
			session.offer(coach.choose(session.view_for_stand_in()).move)
	return told


## Ninety generated matches of the three games, step by step. The larger
## runs are `just test-duels`.
func test_generated_matches_hold_at_every_step() -> void:
	for run: int in range(90):
		var problem: String = DuelInvariants.check_run(run)
		if not problem.is_empty():
			fail(problem)
			return


func test_the_same_seed_tells_the_same_story() -> void:
	for game: Duel.GameId in Duel.games():
		var first: Array[String] = _story(DuelSession.new(_setup(game)), 40)
		var second: Array[String] = _story(DuelSession.new(_setup(game)), 40)
		assert_array(first).is_equal(second)
		assert_int(first.size()).is_greater(40)


func test_every_word_names_the_character_and_leaves_no_placeholder() -> void:
	for game: Duel.GameId in Duel.games():
		var setup: DuelSetup = _setup(game)
		setup.opponent = Duel.Character.EMILY
		var story: String = "\n".join(_story(DuelSession.new(setup), 60))
		assert_str(story).not_contains("%")
		assert_str(story).not_contains("{")
		assert_str(story).contains("Emily")


func test_each_lesson_is_given_once_and_not_again_next_time() -> void:
	for game: Duel.GameId in Duel.games():
		var session: DuelSession = DuelSession.new(_setup(game))
		_story(session, 60)
		assert_int(session.introduced.size()).is_greater(3)
		var setup: DuelSetup = _setup(game, 9)
		setup.introduced = session.introduced
		var again: DuelSession = DuelSession.new(setup)
		for beat: DuelBeat in _drain(again):
			if beat.line != null and beat.line.kind == DuelLine.Kind.LESSON:
				assert_bool(session.introduced.has(beat.line.key)).is_false()


func test_silence_means_no_line_at_all() -> void:
	for game: Duel.GameId in Duel.games():
		var setup: DuelSetup = _setup(game)
		setup.commentary = Commentary.Level.OFF
		var session: DuelSession = DuelSession.new(setup)
		for told: String in _story(session, 40):
			assert_bool(told.begins_with("- ")).is_false()


func test_a_refused_move_changes_nothing() -> void:
	var session: DuelSession = DuelSession.new(_setup(Duel.GameId.CRIBBAGE))
	_drain(session)
	var earlier: String = session.view().fingerprint()
	var answer: DuelCheck = session.offer(DuelMove.of(CribbageGame.LAY_AWAY))
	assert_bool(answer.allowed).is_false()
	assert_str(answer.text).is_not_empty()
	assert_str(session.view().fingerprint()).is_equal(earlier)


func test_dealing_again_brings_the_same_cards() -> void:
	for game: Duel.GameId in Duel.games():
		var session: DuelSession = DuelSession.new(_setup(game))
		_drain(session)
		var hand: String = DuelTestSupport.ids(session.view().hand)
		session.offer(session.advise().move)
		session.deal_again()
		var first: DuelBeat = session.next()
		assert_str(DuelTestSupport.ids(first.event.view.hand)).is_equal(hand)


## A match put away in its third deal and taken up from plain data ends
## the way the match that was never stopped ends.
func test_a_stored_match_goes_on_to_the_same_end() -> void:
	for game: Duel.GameId in Duel.games():
		var straight: DuelSession = DuelSession.new(_quiet(game))
		var stored: Dictionary = {}
		while not _finished(straight):
			if straight.is_deal_over():
				straight.deal_next()
				if straight.view().deal_number == 3:
					var written: String = JSON.stringify(straight.to_resume().to_data())
					stored = JSON.parse_string(written)
				continue
			_move(straight)
		if stored.is_empty():
			fail("the match had no third deal")
			return
		var later: DuelSession = DuelSession.new(DuelSetup.from_data(stored))
		while not _finished(later):
			if later.is_deal_over():
				later.deal_next()
				continue
			_move(later)
		assert_array(later.result().scores).is_equal(straight.result().scores)
		assert_int(later.result().deals).is_equal(straight.result().deals)


func _quiet(game: Duel.GameId) -> DuelSetup:
	var setup: DuelSetup = _setup(game, 21)
	setup.commentary = Commentary.Level.OFF
	return setup


func _finished(session: DuelSession) -> bool:
	_drain(session)
	return session.is_match_over()


func _move(session: DuelSession) -> void:
	var coach: DuelStrategy = DuelKit.strategy(session.setup.rules.game, Duel.Character.JAMES)
	session.offer(coach.choose(session.view_for_stand_in()).move)


## A lesson nobody read was not given: dealing again gives it.
func test_a_lesson_cut_off_by_a_new_deal_is_still_given() -> void:
	for game: Duel.GameId in Duel.games():
		var session: DuelSession = DuelSession.new(_setup(game))
		session.next()
		assert_array(session.introduced).is_empty()
		session.deal_again()
		var given: Array[StringName] = []
		for beat: DuelBeat in _drain(session):
			if beat.line != null and beat.line.kind == DuelLine.Kind.LESSON:
				given.append(beat.line.key)
		var intro: StringName = StringName("%s_intro" % Duel.GAME_KEYS[game])
		assert_int(given.count(intro)).is_equal(1)


## A host may call the characters what it likes. What they say is filed
## under who they are.
func test_a_host_can_name_the_other_player() -> void:
	var setup: DuelSetup = _setup(Duel.GameId.GIN)
	setup.opponent_name = "Mira"
	setup.introduced = [&"gin_intro"]
	var later: DuelSetup = DuelSetup.from_data(setup.to_data())
	assert_str(later.name_of_opponent()).is_equal("Mira")
	assert_array(later.introduced).is_equal([&"gin_intro"])
	var session: DuelSession = DuelSession.new(later)
	var told: String = "\n".join(_story(session, 40))
	assert_str(told).contains("Mira")
	assert_str(told).not_contains("James")


func test_a_match_from_before_a_rule_option_was_added_can_be_played_on() -> void:
	var stored: Dictionary = _setup(Duel.GameId.GIN).to_data()
	var rules: Dictionary = stored["rules"]
	rules.erase(String(GinGame.BONUSES))
	var setup: DuelSetup = DuelSetup.from_data(stored)
	var usual: int = GinGame.default_rules().value(GinGame.BONUSES)
	assert_int(setup.rules.value(GinGame.BONUSES)).is_equal(usual)


func test_damaged_data_is_refused_and_never_repaired() -> void:
	var good: Dictionary = _setup(Duel.GameId.GIN).to_data()
	assert_object(DuelSetup.from_data(good)).is_not_null()
	for key: String in ["schema", "game", "rules", "seed", "opponent", "face_up", "commentary"]:
		var missing: Dictionary = good.duplicate(true)
		missing.erase(key)
		assert_object(DuelSetup.from_data(missing)).is_null()
		var wrong: Dictionary = good.duplicate(true)
		wrong[key] = "nonsense"
		assert_object(DuelSetup.from_data(wrong)).is_null()
	var marked: Dictionary = good.duplicate(true)
	marked["mark"] = {"state": -4, "scores": [0, 0], "dealer": 0, "deal": 1}
	assert_object(DuelSetup.from_data(marked)).is_null()
	# A match with a side at the target is over and cannot go on.
	marked["mark"] = {"state": 9, "scores": [99, 0], "dealer": 0, "deal": 4}
	assert_object(DuelSetup.from_data(marked)).is_not_null()
	marked["mark"] = {"state": 9, "scores": [100, 0], "dealer": 0, "deal": 4}
	assert_object(DuelSetup.from_data(marked)).is_null()


## Advice rests on what the learner sees: other cards in the hidden hand
## and the stock lead to the same words.
func test_advice_does_not_look_at_the_other_hand() -> void:
	for game: Duel.GameId in Duel.games():
		var session: DuelSession = DuelSession.new(_setup(game, 31))
		_drain(session)
		var earlier: DuelChoice = session.advise()
		_swap_hidden(session)
		var later: DuelChoice = session.advise()
		assert_str(later.move.fingerprint()).is_equal(earlier.move.fingerprint())
		assert_str(later.why).is_equal(earlier.why)


func _swap_hidden(session: DuelSession) -> void:
	var game: DuelGame = session._game
	var hands: Array[Array] = game.get("_hands")
	var pile: String = "_stock" if game is GinGame else "_deck"
	var stock: Array[PlayingCard] = game.get(pile)
	for index: int in range(hands[1].size()):
		var held: PlayingCard = hands[1][index]
		hands[1][index] = stock[index]
		stock[index] = held


func test_a_move_somebody_else_suggested_earns_no_praise() -> void:
	for game: Duel.GameId in Duel.games():
		for seed_value: int in range(1, 12):
			var setup: DuelSetup = _setup(game, seed_value)
			var session: DuelSession = DuelSession.new(setup)
			for _index: int in range(25):
				for beat: DuelBeat in _drain(session):
					if beat.line != null:
						assert_bool(beat.line.is_praise).is_false()
				if session.is_match_over():
					break
				if session.is_deal_over():
					session.deal_next()
				else:
					session.offer(session.advise().move)


## At a table with the hands down no line and no event may name a card the
## learner has not seen.
func test_nothing_told_names_a_card_still_hidden() -> void:
	for game: Duel.GameId in Duel.games():
		for seed_value: int in range(1, 9):
			var setup: DuelSetup = _setup(game, seed_value)
			setup.opponent = Duel.Character.EMILY
			var session: DuelSession = DuelSession.new(setup)
			for _index: int in range(40):
				# Read a beat at a time: the hand as it is now is hidden.
				var beat: DuelBeat = session.next()
				if beat == null:
					if session.is_match_over() or session.is_deal_over():
						break
					session.offer(session.advise().move)
					continue
				_expect_nothing_hidden(session, beat)


func _expect_nothing_hidden(session: DuelSession, beat: DuelBeat) -> void:
	var words: String = beat.event.text if beat.event != null else beat.line.text
	var cards: Array[PlayingCard] = beat.event.cards if beat.event != null else beat.line.cards
	var hidden: Array[PlayingCard] = session._game._cards_of(Duel.Seat.OPPONENT)
	if session.is_deal_over() or session._game.is_deal_over():
		return
	if beat.event != null and beat.event.view != null:
		assert_array(beat.event.view.shown).is_empty()
	var gin: GinView = session.view() as GinView
	for card: PlayingCard in hidden:
		# What was taken from the pile was taken in the open.
		if gin != null and gin.other_took.has(card):
			continue
		assert_str(words.to_lower()).not_contains(HeartsRuleText.card_phrase(card))
		assert_bool(cards.has(card)).is_false()


func test_a_face_up_table_shows_the_other_hand_to_the_scene_alone() -> void:
	var setup: DuelSetup = _setup(Duel.GameId.GIN)
	setup.face_up = true
	var session: DuelSession = DuelSession.new(setup)
	_drain(session)
	assert_int(session.view().shown.size()).is_greater_equal(10)
	assert_array(session.view_for_stand_in().shown).is_empty()
	assert_array(session._game.view(Duel.Seat.OPPONENT).shown).is_empty()


func test_every_reaction_has_a_key_the_host_can_write_for() -> void:
	for game: Duel.GameId in Duel.games():
		var session: DuelSession = DuelSession.new(_setup(game, 3))
		_story(session, 400)
		for cue: StringName in session.cues:
			assert_bool(DuelReactions.KEYS.has(cue)).is_true()


func test_review_distinguishes_alternatives_and_never_links_a_reply_across_a_count() -> void:
	var journal: DuelJournal = DuelJournal.new(&"cribbage")
	var view: CribbageView = CribbageView.new()
	view.count = 8
	var play: DuelMove = DuelTestSupport.move(CribbageGame.PLAY, "7D")
	var coach: DuelChoice = DuelChoice.of(play, &"fifteen", "Make fifteen.")
	journal.decision(view, play, coach)
	assert_str(journal.review).contains("Coach agrees")
	assert_str(journal.review).contains("Count before play: 8")
	journal.decision(view, DuelTestSupport.move(CribbageGame.PLAY, "3H"), coach)
	assert_str(journal.review).contains("Alternative")
	var choice: String = journal.review
	var count: DuelMove = DuelMove.of(CribbageGame.COUNT)
	journal.decision(view, count, DuelChoice.of(count, &"count"))
	var reply: DuelEvent = DuelEvent.new()
	reply.side = Duel.Seat.OPPONENT
	reply.text = "The next hand scores twelve."
	reply.points = 12
	journal.record(reply)
	assert_str(journal.review).is_equal(choice)
	assert_array(journal.history).contains([reply.text])
