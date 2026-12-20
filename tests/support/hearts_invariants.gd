# SPDX-License-Identifier: MPL-2.0
class_name HeartsInvariants
extends RefCounted
## One generated legal hand with every invariant checked at every step.
##
## A run is fully named by its index: the index picks the ruleset out of
## every combination of policies, the deal seed, the hand number, and
## whether the four seats play at random or as bots. `just test-random` and
## the GdUnit4 suite both call [method check_run]. A failure text carries
## everything needed to replay it.

const CARD_COUNT: int = 52
const POINT_SETS: Array[Vector2i] = [Vector2i(1, 13), Vector2i(2, 7), Vector2i(0, 5)]

var index: int = 0
var problems: Array[String] = []
var ruleset: HeartsRuleset
var uses_bots: bool = false
var game: HeartsGame
var _random: DealRandom
var _rules: HeartsRulesSnapshot


## Returns an empty text when run [param run_index] kept every invariant.
static func check_run(run_index: int) -> String:
	var run: HeartsInvariants = HeartsInvariants.new()
	run.index = run_index
	run.play()
	return run.report()


## The ruleset of a run. 108 combinations, then they repeat.
static func ruleset_for(run_index: int) -> HeartsRuleset:
	var rules: HeartsRuleset = HeartsSettings.default_ruleset()
	rules.first_trick = (1 + run_index % 2) as HeartsPolicies.FirstTrick
	rules.hearts_breaking = (1 + slot(run_index, 2, 3)) as HeartsPolicies.HeartsBreaking
	rules.moon = (1 + slot(run_index, 6, 2)) as HeartsPolicies.Moon
	rules.pass_cycle = (1 + slot(run_index, 12, 3)) as HeartsPolicies.PassCycle
	rules.pass_count = 0 if rules.pass_cycle == HeartsPolicies.PassCycle.NONE else 3
	var points: Vector2i = POINT_SETS[slot(run_index, 36, POINT_SETS.size())]
	rules.heart_points = points.x
	rules.queen_of_spades_points = points.y
	return rules


## Which of [param count] choices a run takes once [param step] runs have
## gone by for each choice.
static func slot(run_index: int, step: int, count: int) -> int:
	return floori(float(run_index) / float(step)) % count


static func plays_as_bots(run_index: int) -> bool:
	return slot(run_index, 108, 2) == 1


func play() -> void:
	ruleset = ruleset_for(index)
	uses_bots = plays_as_bots(index)
	_random = DealRandom.from_seed(index * 7919 + 17)
	var setup: HandSetup = HandSetup.seeded(ruleset, index, Hearts.Visibility.CONCEALED)
	setup.first_hand_number = 1 + slot(index, 5, 4)
	game = HeartsGame.new()
	var prepared: SetupReport = game.prepare(setup)
	if not prepared.is_ok():
		problems.append("setup refused: %s" % str(prepared.issues))
		return
	_rules = game.rules.snapshot
	game.begin_hand()
	var hand: HeartsRound = game.current_round
	_check_cards(hand)
	if hand.phase == HeartsRound.Phase.PASSING:
		_pass(hand)
	var guard: int = 0
	while hand.phase == HeartsRound.Phase.PLAYING and problems.is_empty() and guard < 60:
		guard += 1
		_play_one(hand)
	if problems.is_empty():
		_check_end(hand)


func report() -> String:
	if problems.is_empty():
		return ""
	var accepted: PackedStringArray = PackedStringArray()
	if game != null and game.current_round != null:
		for action: HandAction in game.current_round.actions():
			accepted.append(str(action))
	return (
		"run %d FAILED: %s\n  ruleset: %s\n  mode: %s\n  deal: %s\n  actions: %s"
		% [
			index,
			"; ".join(problems),
			",".join(HeartsSettingsText.summary_keys(HeartsSetup.snapshot_of(ruleset))),
			"bots" if uses_bots else "random legal",
			game.current_round.deal.fingerprint() if game != null else "",
			"; ".join(accepted),
		]
	)


func _pass(hand: HeartsRound) -> void:
	for seat: Hearts.Seat in Hearts.seats():
		var cards: Array[PlayingCard] = []
		if uses_bots:
			cards = game.bot_pass(seat).cards
		else:
			var held: Array[PlayingCard] = hand.hand(seat)
			while cards.size() < _rules.policies.pass_count:
				cards.append(held.pop_at(_random.next_below(held.size())))
		if not hand.submit_pass(seat, cards).allowed:
			problems.append("%s: a chosen pass was refused" % Hearts.seat_key(seat))
			return
	hand.exchange()
	for seat: Hearts.Seat in Hearts.seats():
		_expect(hand.hand(seat).size() == HeartsDeal.HAND_SIZE, "13 cards after the pass")
	_check_cards(hand)


func _play_one(hand: HeartsRound) -> void:
	var seat: Hearts.Seat = hand.turn
	var before: HeartsState = hand.position()
	var held: Array[PlayingCard] = before.hand(seat)
	var legal: Array[PlayingCard] = []
	for option: RuleResult in hand.evaluate(seat):
		if option.allowed:
			legal.append(option.card)
		_expect(held.has(option.card), "an option names a card outside the hand")
	_expect(not legal.is_empty(), "the legal set is empty")
	if legal.is_empty():
		return
	_check_obligations(before, held, legal)
	var card: PlayingCard = legal[_random.next_below(legal.size())]
	if uses_bots:
		card = game.bot_play(seat).card
		_expect(legal.has(card), "a bot chose %s, which is not legal" % card)
	_expect(hand.play(seat, card).allowed, "a legal card was refused: %s" % card)
	if hand.is_trick_complete():
		var trick: TrickResult = game.settle_trick()
		_expect(trick != null and trick.plays.size() == Hearts.SEAT_COUNT, "a trick of four")
	_check_cards(hand)


## Suit obligations, the opening lead, the first trick and unbroken hearts,
## stated from the position alone and not from the evaluation under test.
func _check_obligations(
	before: HeartsState, held: Array[PlayingCard], legal: Array[PlayingCard]
) -> void:
	var policies: HeartsPolicies = _rules.policies
	var all_penalty: bool = held.all(func(card: PlayingCard) -> bool: return card.is_penalty_card())
	var all_hearts: bool = held.all(func(card: PlayingCard) -> bool: return card.is_heart())
	if before.has_lead():
		var led: PlayingCard.Suit = before.led_suit()
		var holds_led: bool = held.any(func(card: PlayingCard) -> bool: return card.suit == led)
		for card: PlayingCard in legal:
			_expect(not holds_led or card.suit == led, "%s breaks follow suit" % card)
			var barred: bool = (
				before.opening_trick
				and policies.first_trick == HeartsPolicies.FirstTrick.NO_PENALTY_CARDS
				and card.is_penalty_card()
				and not all_penalty
			)
			_expect(not barred, "%s is a penalty card on the first trick" % card)
		if holds_led:
			var matching: int = (
				held.filter(func(card: PlayingCard) -> bool: return card.suit == led).size()
			)
			_expect(legal.size() == matching, "not every card of the led suit is legal")
		return
	if before.opening_trick:
		_expect(legal.size() == 1 and legal[0].is_two_of_clubs(), "the hand must open with 2C")
		return
	var hearts_shut: bool = (
		not before.hearts_broken
		and policies.hearts_breaking != HeartsPolicies.HeartsBreaking.ANY_TIME
	)
	for card: PlayingCard in legal:
		_expect(not (hearts_shut and card.is_heart() and not all_hearts), "%s led too early" % card)
	if not hearts_shut or all_hearts:
		_expect(legal.size() == held.size(), "a free lead must allow every card")


## 52 distinct cards across the hands, the trick and the taken tricks.
func _check_cards(hand: HeartsRound) -> void:
	var state: HeartsState = hand.position()
	var seen: Dictionary[StringName, bool] = {}
	var total: int = 0
	for seat: Hearts.Seat in Hearts.seats():
		for card: PlayingCard in state.hand(seat) + state.captured(seat):
			seen[card.id] = true
			total += 1
	for on_table: TrickPlay in state.trick():
		seen[on_table.card.id] = true
		total += 1
	_expect(
		total == CARD_COUNT and seen.size() == CARD_COUNT, "52 distinct cards are not conserved"
	)


func _check_end(hand: HeartsRound) -> void:
	_expect(hand.phase == HeartsRound.Phase.SCORED, "the hand did not finish")
	_expect(hand.tricks().size() == HeartsDeal.HAND_SIZE, "not exactly 13 tricks")
	if hand.score == null:
		return
	var score: HandScore = hand.score
	var state: HeartsState = hand.position()
	_expect(score.raw_total() == _rules.hand_total(), "raw points are not the hand total")
	var shooters: int = 0
	for seat: Hearts.Seat in Hearts.seats():
		var counted: int = 0
		for card: PlayingCard in state.captured(seat):
			counted += _rules.penalty_for(card)
		_expect(counted == score.raw[seat], "raw points differ from the cards taken")
		if state.penalty_cards_taken(seat) == PlayingCard.PENALTY_CARD_COUNT:
			shooters += 1
			_expect(score.has_shooter and score.shooter == seat, "a moon was not reported")
	_expect(score.has_shooter == (shooters == 1), "a moon was reported without one")
	var charged: int = 0
	for value: int in score.points:
		charged += value
	var expected: int = _rules.hand_total()
	if score.has_shooter:
		expected *= 3 if _rules.policies.moon == HeartsPolicies.Moon.ADD_TO_OTHERS else -1
	_expect(charged == expected, "charged points do not fit the moon policy")
	_expect(game.scored != null and game.is_match_over(), "one hand must end a one-hand match")
	var queen_cues: int = game.scored.cues.size()
	_expect(queen_cues == 1, "exactly one queen cue a hand, found %d" % queen_cues)


func _expect(holds: bool, problem: String) -> void:
	if not holds and not problems.has(problem):
		problems.append(problem)
