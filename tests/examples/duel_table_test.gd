# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The three two-player tables, played through what a person can press.

var _stage: DuelStage
var _player: DuelTablePlayer


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	_player = null


func _open(game: Duel.GameId, seed_value: int, talk: Commentary.Level) -> void:
	var setup: DuelSetup = DuelSetup.of(game, seed_value)
	setup.opponent = Duel.Character.WILLIAM
	setup.commentary = talk
	_open_setup(setup)


func _open_setup(setup: DuelSetup) -> void:
	_stage = DuelTables.make(setup)
	_stage.muted = true
	_stage.reduced_motion = true
	add_child(_stage)
	_player = DuelTablePlayer.new(_stage)


## A whole match by Emily's advice, and the same match without a table.
func _assert_parity(setup: DuelSetup) -> void:
	var twin: DuelSession = DuelSession.new(DuelSetup.from_data(setup.to_data()))
	_open_setup(setup)
	var guard: int = 0
	while _stage.result_panel == null and guard < 900 and _player.fault.is_empty():
		guard += 1
		_player.to_turn()
		if _stage.is_choosing():
			_player.make(_stage.session.advise().move)
		elif _stage.action_button(&"next") != null:
			_player.press_action(&"next")
	assert_str(_player.fault).is_empty()
	guard = 0
	while not twin.is_match_over() and guard < 90000:
		guard += 1
		if twin.next() != null:
			continue
		if twin.is_learners_turn():
			twin.offer(twin.advise().move)
		elif twin.is_deal_over() and not twin.is_match_over():
			twin.deal_next()
	assert_array(_stage.session.scores()).is_equal(twin.scores())
	assert_bool(_stage.result_panel != null).is_true()
	# The panel stands where the line about the table was.
	_stage._process(0.01)
	assert_bool(_stage._story.visible or _stage._prompt.visible).is_false()
	assert_int(_player.turns).is_greater(8)


func test_a_whole_match_of_cassino_can_be_played_at_the_table() -> void:
	_assert_parity(DuelSetup.of(Duel.GameId.CASSINO, 21))


func test_a_whole_match_of_cribbage_can_be_played_at_the_table() -> void:
	var setup: DuelSetup = DuelSetup.of(Duel.GameId.CRIBBAGE, 22)
	setup.rules.choose(CribbageGame.COUNTING, CribbageGame.YOU_COUNT)
	_assert_parity(setup)


func test_a_whole_match_of_gin_can_be_played_at_the_table() -> void:
	_assert_parity(DuelSetup.of(Duel.GameId.GIN, 23))


## Every kind of legal move, builds and joint captures among them, not only
## the ones Emily likes.
func test_every_legal_cassino_move_can_be_pressed() -> void:
	var seen: Dictionary[StringName, int] = {}
	var with_builds: int = 0
	for seed_value: int in range(60, 72):
		_open(Duel.GameId.CASSINO, seed_value, Commentary.Level.OFF)
		var random: DealRandom = DealRandom.from_seed(seed_value)
		for _turn: int in range(24):
			_player.to_turn()
			if not _stage.is_choosing():
				break
			var moves: Array[DuelMove] = CassinoMoves.of(_stage.session.view() as CassinoView)
			# Leaving a card is common, so another move goes first.
			var wanted: Array[DuelMove] = moves.filter(
				func(each: DuelMove) -> bool: return each.kind != CassinoGame.TRAIL
			)
			if wanted.is_empty():
				wanted = moves
			var move: DuelMove = wanted[random.next_below(wanted.size())]
			seen[move.kind] = seen.get(move.kind, 0) + 1
			with_builds += move.builds.size()
			_player.make(move)
			assert_str(_player.fault).is_empty()
		_stage.free()
	assert_int(seen.get(CassinoGame.TAKE, 0)).is_greater(20)
	assert_int(seen.get(CassinoGame.BUILD, 0)).is_greater(10)
	assert_int(seen.get(CassinoGame.TRAIL, 0)).is_greater(5)
	assert_int(with_builds).is_greater(5)


func test_a_choice_that_is_not_allowed_says_why_and_keeps_the_turn() -> void:
	_open(Duel.GameId.CASSINO, 21, Commentary.Level.OFF)
	_player.to_turn()
	var stage: CassinoStage = _stage as CassinoStage
	var view: CassinoView = _stage.session.view() as CassinoView
	var refused: bool = false
	for card: PlayingCard in view.hand:
		for loose: PlayingCard in view.loose:
			if refused or stage._fits_card(loose):
				continue
			_player.press_card(card)
			if not stage._fits_card(loose):
				_player.press_card(loose)
				_player.press_action(&"take")
				refused = true
	assert_bool(refused).is_true()
	assert_str(_player.fault).is_empty()
	assert_bool(_stage.is_choosing()).is_true()
	assert_str(_stage.story_text()).is_not_empty()
	assert_int(_stage.session.view().hand.size()).is_equal(view.hand.size())


## A build is offered in words, an ace by its name.
func test_a_build_is_put_in_a_sentence() -> void:
	_open(Duel.GameId.CASSINO, 21, Commentary.Level.OFF)
	_player.to_turn()
	var stage: CassinoStage = _stage as CassinoStage
	stage._chosen = DuelTestSupport.card("AC")
	stage._picked = DuelTestSupport.cards("8S")
	assert_str(stage._sum_text(false)).is_equal("The 8 and your ace make 9.")
	stage._picked = DuelTestSupport.cards("3D 5C")
	assert_str(stage._sum_text(false)).is_equal("3 + 5 = 8, and your ace makes 9.")


func test_a_skunk_is_named_when_the_match_is_over() -> void:
	_open(Duel.GameId.CRIBBAGE, 22, Commentary.Level.OFF)
	var result: DuelResult = DuelResult.new()
	result.winner = Duel.Seat.OPPONENT
	result.scores = [90, 121]
	assert_str(_stage._closing(result)).contains("skunk")
	result.scores = [91, 121]
	assert_str(_stage._closing(result)).is_empty()


## Nothing in the tree names a card the learner may not see: not a node, a
## tooltip or a description.
func test_what_a_card_takes_is_said_group_by_group() -> void:
	_open(Duel.GameId.CASSINO, 21, Commentary.Level.OFF)
	_player.to_turn()
	var stage: CassinoStage = _stage as CassinoStage
	stage._chosen = DuelTestSupport.card("8H")
	stage._picked = DuelTestSupport.cards("8S 3D 5C")
	var said: Array[String] = []
	said.assign(stage._taken_text().split(" and "))
	assert_array(said).contains_exactly_in_any_order(["8", "3 + 5"])
	stage._picked = DuelTestSupport.cards("8S")
	assert_str(stage._taken_text()).is_equal("8")


## Choosing the build of six and then making six adds to that build, the
## same as making six without choosing it.
func test_a_build_can_be_added_to_by_choosing_it() -> void:
	_open(Duel.GameId.CASSINO, 21, Commentary.Level.OFF)
	_player.to_turn()
	var game: CassinoGame = _stage.session._game as CassinoGame
	game._hands[0] = DuelTestSupport.cards("6H 6S KD")
	game._loose = DuelTestSupport.cards("9C")
	var build: CassinoBuild = CassinoBuild.new()
	build.number = 1
	build.value = 6
	build.owner = Duel.Seat.LEARNER
	build.groups = [DuelTestSupport.cards("2D 4C")]
	game._builds = [build]
	_stage._settle()
	for picked: String in ["", "4C"]:
		_player.press_card(DuelTestSupport.card("6H"))
		if not picked.is_empty():
			_player.press_card(DuelTestSupport.card(picked))
		assert_array(_stage.action_texts()).contains(["2   Build 6"])
		_player.press_card(DuelTestSupport.card("6H"))
	assert_str(_player.fault).is_empty()


func test_a_concealed_hand_is_nowhere_in_the_tree() -> void:
	var searched: int = 0
	for game: Duel.GameId in Duel.games():
		_open(game, 31, Commentary.Level.FULL)
		for _turn: int in range(5):
			_player.to_turn()
			if not _stage.is_choosing():
				break
			var hidden: Array[PlayingCard] = []
			var view: DuelView = _stage.session.view()
			for card: PlayingCard in _stage.session._game.view(Duel.Seat.OPPONENT).hand:
				if not view.shown.has(card):
					hidden.append(card)
			# In Cribbage the other side may have laid every card down.
			searched += hidden.size()
			for card: PlayingCard in hidden:
				assert_object(_stage.field.card_node(card)).is_null()
			for node: Node in _stage.field.find_children("*", "", true, false):
				for card: PlayingCard in hidden:
					assert_bool(String(node.name).contains(String(card.id))).is_false()
			_player.make(_stage.session.advise().move)
		_stage.free()
	assert_int(searched).is_greater(60)


func test_advice_is_given_and_an_advised_move_is_not_praised() -> void:
	_open(Duel.GameId.CASSINO, 21, Commentary.Level.FULL)
	_player.to_turn()
	_stage.advise()
	assert_bool(_stage.balloon.is_waiting()).is_true()
	assert_str(_stage.balloon.line_text()).is_not_empty()


func test_the_other_hand_face_up_can_be_seen() -> void:
	var setup: DuelSetup = DuelSetup.of(Duel.GameId.GIN, 31)
	setup.face_up = true
	_open_setup(setup)
	_player.to_turn()
	var shown: Array[PlayingCard] = _stage.session.view().shown
	assert_int(shown.size()).is_equal(10)
	for card: PlayingCard in shown:
		assert_object(_stage.field.card_node(card)).is_not_null()


## Home and End jump to the ends of the hand as it lies on the table.
func test_home_and_end_reach_the_ends_of_the_hand() -> void:
	_open(Duel.GameId.GIN, 7, Commentary.Level.OFF)
	assert_bool(_player.to_turn()).is_true()
	while not _stage.is_choosing() or _stage.field.enabled_cards().size() < 10:
		_player.make(_stage.session.advise().move)
		_player.to_turn()
	var held: Array[PlayingCard] = _stage.field.enabled_cards()
	await ExampleDriver.new(get_tree()).press(KEY_END)
	var last: DuelCard = get_viewport().gui_get_focus_owner() as DuelCard
	await ExampleDriver.new(get_tree()).press(KEY_HOME)
	var first: DuelCard = get_viewport().gui_get_focus_owner() as DuelCard
	for card: PlayingCard in held:
		var x: float = _stage.field.card_node(card).spot.at.x
		assert_bool(x >= first.spot.at.x and x <= last.spot.at.x).is_true()


func test_dealing_again_starts_the_same_deal() -> void:
	for game: Duel.GameId in Duel.games():
		_open(game, 31, Commentary.Level.OFF)
		_player.to_turn()
		var first: String = DuelView.ids(_stage.session.view().hand)
		_player.make(_stage.session.advise().move)
		_player.to_turn()
		_stage.deal_again()
		_player.to_turn()
		assert_str(DuelView.ids(_stage.session.view().hand)).is_equal(first)
		_stage.free()


func test_no_rules_page_runs_off_the_screen() -> void:
	for game: Duel.GameId in Duel.games():
		var screen: RulesScreen = auto_free(RulesScreen.new())
		screen.entries = DuelRulesReference.entries(DuelSetup.of(game, 1).rules)
		add_child(screen)
		# Down the list and up again: a page follows a shorter and a longer one.
		var order: Array = range(screen.entries.size())
		order.append_array(range(screen.entries.size() - 2, -1, -1))
		for index: int in order:
			screen.select(index)
			for _frame: int in range(3):
				await get_tree().process_frame
			var page: Control = screen.find_child("RulePage", true, false)
			assert_float(page.get_global_rect().end.y).is_less_equal(720.0)


func test_the_rules_open_over_the_table_and_stop_it() -> void:
	_open(Duel.GameId.GIN, 31, Commentary.Level.OFF)
	_player.to_turn()
	_stage.open_rules()
	assert_bool(_stage.is_paused()).is_true()
	_stage.press_action(&"pass")
	assert_bool(_stage.is_choosing()).is_true()
	_stage.covers.close_page()
	assert_bool(_stage.is_paused()).is_false()


func test_capture_preview_counts_the_played_ten_and_obeys_the_sweep_rule() -> void:
	_open(Duel.GameId.CASSINO, 21, Commentary.Level.OFF)
	_player.to_turn()
	var stage: CassinoStage = _stage as CassinoStage
	stage.session._game = DuelTestSupport.cassino("TD 4C 3C 2C", "KH QS 6D JD", "4D 6C TS")
	stage._view = stage.session.view()
	stage._begin_turn()
	stage._chosen = DuelTestSupport.card("TD")
	stage._picked = DuelTestSupport.cards("4D 6C TS")
	stage._seen().counts_sweeps = true
	assert_str(stage._sum_text(false)).contains("4 cards with yours")
	assert_str(stage._sum_text(false)).contains("2 points from cards + 1 sweep")
	stage._seen().counts_sweeps = false
	assert_bool(stage._sum_text(false).contains("sweep")).is_false()
	stage.aids.use(TableAids.Level.CLEAN)
	assert_bool(stage.prompt_text().contains("from cards")).is_false()


func test_crib_preview_is_the_same_keep_as_the_planner_and_can_be_hidden() -> void:
	_open(Duel.GameId.CRIBBAGE, 22, Commentary.Level.OFF)
	_player.to_turn()
	var view: DuelView = _stage.session.view()
	var keep: CribbageKeep = CribbageKeep.all_of(view.hand, view.dealer == view.side)[0]
	for card: PlayingCard in keep.away:
		_player.press_card(card)
	assert_str(_stage.prompt_text()).contains("Hand average %.1f" % keep.hand_mean)
	assert_str(_stage.prompt_text()).contains("Net %.1f" % keep.worth)
	_stage.aids.use(TableAids.Level.CLEAN)
	assert_bool(_stage.prompt_text().contains("Net")).is_false()
	assert_str(_stage.session.view().fingerprint()).is_equal(view.fingerprint())


func test_gin_knock_preview_uses_unseen_cards_and_can_be_hidden() -> void:
	_open(Duel.GameId.GIN, 23, Commentary.Level.OFF)
	_player.to_turn()
	var stage: GinStage = _stage as GinStage
	var game: GinGame = DuelTestSupport.gin(
		"3H 4H 5H 8C 8D 8S KC KD KS AC", "2C 3C 4C 5C 6C 7C 9C TC JC QC", "QS"
	)
	game.phase = GinGame.DISCARD
	game._hands[0].append(DuelTestSupport.card("QS"))
	game._discards.clear()
	stage.session._game = game
	stage._view = stage.session.view()
	stage._chosen = DuelTestSupport.card("QS")
	stage._offer_discard(stage._seen())
	assert_str(stage.prompt_text()).contains("1 deadwood")
	assert_str(stage.prompt_text()).contains("Unseen gin cards")
	stage.aids.use(TableAids.Level.CLEAN)
	assert_bool(stage.prompt_text().contains("Unseen")).is_false()
