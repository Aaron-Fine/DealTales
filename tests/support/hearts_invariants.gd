# SPDX-License-Identifier: MPL-2.0
class_name HeartsInvariants
extends RefCounted
## One generated legal hand, checked at every step against a second,
## independent account of the game.
##
## A run is fully named by its index: the index picks the ruleset out of
## every combination of policies, the deal seed, the hand number, whether
## the four seats play at random or as bots, and which strategy profile
## each bot plays. `just test-random` and
## the GdUnit4 suite both call [method check_run]. A failure text carries
## everything needed to replay it.
##
## The oracle is this file's own bookkeeping. It starts from the dealt
## cards and the values written on the ruleset, follows the accepted
## actions, and works out for itself who is to play, which cards are legal,
## who wins each trick, what each seat took and what the hand scores. It
## reads suits and ranks and calls none of the rule helpers under test.
## What the game reports is read through the [code]_observed[/code]
## methods and must equal the oracle's answer exactly.
##
## The standout judge is checked the same way. Every play of every seat is
## judged at a threshold of one point and compared with [StandoutOracle],
## which is given this file's account of the cards and nothing else. A
## seat with one legal card must never get a verdict. The learner's plays
## go through the game, and the standout cues it raised must be the ones
## the oracle expects at the game's own threshold.

const CARD_COUNT: int = 52
const HAND_SIZE: int = 13
const SEATS: int = 4
const PASS_SIZE: int = 3
const POINT_SETS: Array[Vector2i] = [Vector2i(1, 13), Vector2i(2, 7), Vector2i(0, 5)]
## Seats to step clockwise for each hand of the usual cycle: left, right,
## across, then no pass.
const CYCLE_STEPS: Array[int] = [1, 3, 2, 0]

var index: int = 0
var problems: Array[String] = []
var ruleset: HeartsRuleset
var uses_bots: bool = false
var game: HeartsGame
## Set before [method play] to check a setup other than the run's own.
var setup_override: HandSetup
## Set before [method play] to seat other profiles than the run's own.
var profiles_override: ProfileAssignment
## Which strategy profile plays each seat when the seats play as bots.
var profiles: ProfileAssignment

var _random: DealRandom
var _hand_number: int = 1
## The oracle's account: who holds what, the open trick in play order,
## what each seat has taken, who leads, and whether a heart may lead.
var _held: Array[CardList] = []
var _trick_seats: Array[int] = []
var _trick_cards: Array[PlayingCard] = []
var _taken: Array[CardList] = []
var _leader: int = 0
var _tricks_done: int = 0
var _hearts_open: bool = false
## Every card of the settled tricks, and the tricks in which the oracle
## expects a standout cue for the learner.
var _gone: Array[PlayingCard] = []
var _expected_cues: Array[String] = []
## Why each card of the open trick was legal, by the oracle's account.
var _trick_reasons: Array[Hearts.RuleReason] = []


## Returns an empty text when run [param run_index] kept every invariant.
static func check_run(run_index: int) -> String:
	var run: HeartsInvariants = HeartsInvariants.new()
	run.index = run_index
	run.play()
	return run.report()


## The ruleset of a run. 192 combinations, then they repeat.
static func ruleset_for(run_index: int) -> HeartsRuleset:
	var rules: HeartsRuleset = HeartsSettings.default_ruleset()
	rules.first_trick = (1 + run_index % 2) as HeartsPolicies.FirstTrick
	rules.hearts_breaking = (1 + slot(run_index, 2, 4)) as HeartsPolicies.HeartsBreaking
	rules.moon = (1 + slot(run_index, 8, 2)) as HeartsPolicies.Moon
	rules.pass_cycle = (1 + slot(run_index, 16, 4)) as HeartsPolicies.PassCycle
	var points: Vector2i = POINT_SETS[slot(run_index, 64, POINT_SETS.size())]
	rules.heart_points = points.x
	rules.queen_of_spades_points = points.y
	return rules


## Which of [param count] choices a run takes once [param step] runs have
## gone by for each choice.
static func slot(run_index: int, step: int, count: int) -> int:
	return floori(float(run_index) / float(step)) % count


static func plays_as_bots(run_index: int) -> bool:
	return slot(run_index, 192, 2) == 1


## The profile of each seat in a run: 81 assignments, then they repeat.
static func profiles_for(run_index: int) -> ProfileAssignment:
	var kinds: Array[int] = []
	for seat: int in range(SEATS):
		kinds.append(1 + slot(run_index, int(pow(3, seat)), 3))
	return ProfileAssignment.from_values(kinds)


func play() -> void:
	ruleset = ruleset_for(index)
	uses_bots = plays_as_bots(index)
	_random = DealRandom.from_seed(index * 7919 + 17)
	_hand_number = 1 + slot(index, 5, 4)
	var setup: HandSetup = setup_override
	if setup == null:
		setup = HandSetup.seeded(ruleset, index, Hearts.Visibility.CONCEALED)
		setup.first_hand_number = _hand_number
		setup.profiles = profiles_override if profiles_override != null else profiles_for(index)
	else:
		ruleset = setup.ruleset
		_hand_number = setup.first_hand_number
	profiles = setup.profiles
	game = HeartsGame.new()
	var prepared: SetupReport = game.prepare(setup)
	if not prepared.is_ok():
		problems.append("setup refused: %s" % str(prepared.issues))
		return
	game.begin_hand()
	var hand: HeartsRound = game.current_round
	_begin_account(hand.deal)
	_check_cards(hand)
	var passes: bool = _pass_step() != 0
	_expect((hand.phase == HeartsRound.Phase.PASSING) == passes, "the pass does not fit the cycle")
	if hand.phase == HeartsRound.Phase.PASSING:
		_pass(hand)
	_leader = _holder_of_two_of_clubs()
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
	var dealt: String = "none"
	if game != null and game.current_round != null:
		for action: HandAction in game.current_round.actions():
			accepted.append(str(action))
		if game.current_round.deal != null:
			dealt = game.current_round.deal.fingerprint()
	var settings: String = "none"
	if ruleset != null:
		settings = ",".join(HeartsSettingsText.summary_keys(HeartsSetup.snapshot_of(ruleset)))
	return (
		"run %d FAILED: %s\n  ruleset: %s\n  mode: %s\n  deal: %s\n  actions: %s"
		% [
			index,
			"; ".join(problems),
			settings,
			(
				"bots %s" % profiles.fingerprint()
				if uses_bots and profiles != null
				else "random legal"
			),
			dealt,
			"; ".join(accepted),
		]
	)


## What the game says a seat may play. A test overrides this to show that
## a wrong answer is caught.
func _observed_legal(hand: HeartsRound, seat: Hearts.Seat) -> Array[PlayingCard]:
	var legal: Array[PlayingCard] = []
	for option: RuleResult in hand.evaluate(seat):
		if option.allowed:
			legal.append(option.card)
	return legal


## The card a seat plays when the seats play at random. A test overrides
## this to steer a hand.
func _choose(_seat: Hearts.Seat, legal: Array[PlayingCard]) -> PlayingCard:
	return legal[_random.next_below(legal.size())]


## The points the judge credits a play with at a threshold of one, or
## zero when it is no standout. A test overrides this to show that a
## wrong verdict is caught.
func _observed_standout(hand: HeartsRound, seat: Hearts.Seat, card: PlayingCard) -> int:
	var verdict: StandoutVerdict = StandoutJudge.judge(
		hand.observation(seat), card, game.rules.snapshot, 1
	)
	return verdict.points if verdict.is_standout else 0


## Who the game says won the trick it just settled.
func _observed_winner(trick: TrickResult) -> int:
	return trick.winner


## The points the game charges each seat for the finished hand.
func _observed_points(hand: HeartsRound) -> Array[int]:
	return hand.score.points


func _begin_account(deal: HeartsDeal) -> void:
	_held.clear()
	_taken.clear()
	for seat: Hearts.Seat in Hearts.seats():
		_held.append(CardList.new(deal.hand(seat)))
		_taken.append(CardList.new())
	_trick_seats.clear()
	_trick_cards.clear()
	_tricks_done = 0
	_hearts_open = false
	_gone.clear()
	_expected_cues.clear()


## How many seats clockwise this hand's pass travels. Zero for no pass.
func _pass_step() -> int:
	match ruleset.pass_cycle:
		HeartsPolicies.PassCycle.LEFT_RIGHT_ACROSS_HOLD:
			return CYCLE_STEPS[(_hand_number - 1) % CYCLE_STEPS.size()]
		HeartsPolicies.PassCycle.LEFT_RIGHT_ACROSS:
			return CYCLE_STEPS[(_hand_number - 1) % 3]
		HeartsPolicies.PassCycle.ALWAYS_LEFT:
			return 1
	return 0


func _pass(hand: HeartsRound) -> void:
	var chosen: Array[CardList] = []
	for seat: Hearts.Seat in Hearts.seats():
		var cards: Array[PlayingCard] = []
		if uses_bots:
			cards = game.bot_pass(seat).cards
		else:
			var pool: Array[PlayingCard] = _held[seat].cards()
			while cards.size() < PASS_SIZE:
				cards.append(pool.pop_at(_random.next_below(pool.size())))
		if not hand.submit_pass(seat, cards).allowed:
			problems.append("%s: a chosen pass was refused" % Hearts.seat_key(seat))
			return
		chosen.append(CardList.new(cards))
		_expect(cards.size() == PASS_SIZE, "a pass is three cards")
	hand.exchange()
	for seat: int in range(SEATS):
		for card: PlayingCard in chosen[seat].cards():
			_held[seat].remove(card)
			_held[(seat + _pass_step()) % SEATS].add(card)
	_check_cards(hand)


func _play_one(hand: HeartsRound) -> void:
	var expected_seat: int = (_leader + _trick_cards.size()) % SEATS
	_expect(hand.turn == expected_seat, "the wrong seat is to play")
	var seat: Hearts.Seat = hand.turn
	var expected: Array[PlayingCard] = _expected_legal(_held[expected_seat].cards())
	var legal: Array[PlayingCard] = _observed_legal(hand, seat)
	_expect(not legal.is_empty(), "the legal set is empty")
	_expect(
		_same_cards(legal, expected),
		(
			"legal cards are [%s], expected [%s]"
			% [CardList.new(legal).ids(), CardList.new(expected).ids()]
		)
	)
	if legal.is_empty() or not problems.is_empty():
		return
	var card: PlayingCard = _choose(seat, expected)
	if uses_bots:
		card = game.bot_play(seat).card
		_expect(expected.has(card), "a bot chose %s, which is not legal" % card)
	_check_standout(hand, seat, expected, card)
	var why: Hearts.RuleReason = _expected_reason(_held[expected_seat].cards(), card)
	var verdict: RuleResult = game.play(seat, card)
	_expect(verdict.allowed, "a legal card was refused: %s" % card)
	_expect(
		verdict.reason == why,
		(
			"trick %d: %s was allowed as %s, expected %s"
			% [
				_tricks_done + 1,
				card,
				Hearts.rule_reason_key(verdict.reason),
				Hearts.rule_reason_key(why)
			]
		)
	)
	_trick_reasons.append(why)
	_account_play(expected_seat, card)
	if _trick_cards.size() == SEATS:
		_settle()
	_check_cards(hand)


## The judge against the oracle, for the card about to be played.
func _check_standout(
	hand: HeartsRound, seat: Hearts.Seat, legal: Array[PlayingCard], card: PlayingCard
) -> void:
	var holders: Array[int] = []
	for other: int in range(SEATS):
		for taken: PlayingCard in _taken[other].cards():
			if _costs(taken) and not holders.has(other):
				holders.append(other)
	var oracle: StandoutOracle = StandoutOracle.of(
		ruleset.heart_points, ruleset.queen_of_spades_points, 1
	)
	var held: Array[PlayingCard] = _held[seat].cards()
	var expected: int = oracle.points(
		seat, held, legal, card, _trick_seats, _trick_cards, _gone, holders
	)
	var seen: int = _observed_standout(hand, seat, card)
	_expect(
		legal.size() > 1 or seen == 0,
		"trick %d: a forced %s was judged a standout" % [_tricks_done + 1, card]
	)
	_expect(
		seen == expected,
		"trick %d: %s is a standout of %d, expected %d" % [_tricks_done + 1, card, seen, expected]
	)
	oracle.least = game.cue_thresholds.standout_points
	if seat == Hearts.Seat.LEARNER:
		if oracle.points(seat, held, legal, card, _trick_seats, _trick_cards, _gone, holders) > 0:
			_expected_cues.append(
				"%s/trick%d/%s" % [game.hand_id, _tricks_done + 1, NarrativeCue.STANDOUT_PLAY]
			)


## The legal set, worked out from the held cards, the open trick and the
## ruleset's own values.
func _expected_legal(held: Array[PlayingCard]) -> Array[PlayingCard]:
	var first_trick: bool = _tricks_done == 0
	var kept: Array[PlayingCard] = []
	if _trick_cards.is_empty():
		if first_trick:
			for card: PlayingCard in held:
				if _is(card, PlayingCard.Suit.CLUBS, PlayingCard.Rank.TWO):
					kept.append(card)
			return kept if not kept.is_empty() else held
		var shut: bool = (
			not _hearts_open and ruleset.hearts_breaking != HeartsPolicies.HeartsBreaking.ANY_TIME
		)
		for card: PlayingCard in held:
			if not shut or card.suit != PlayingCard.Suit.HEARTS:
				kept.append(card)
		if _spares_queen() and kept.size() == 1 and _is_queen(kept[0]):
			return held
		return kept if not kept.is_empty() else held
	var led: PlayingCard.Suit = _trick_cards[0].suit
	for card: PlayingCard in held:
		if card.suit == led:
			kept.append(card)
	if not kept.is_empty():
		return kept
	if first_trick and ruleset.first_trick == HeartsPolicies.FirstTrick.NO_PENALTY_CARDS:
		for card: PlayingCard in held:
			if not _costs(card):
				kept.append(card)
	return kept if not kept.is_empty() else held


## Why the card about to be played may be played, worked out from the
## oracle's own account: the open trick, the trick count, whether a heart
## may lead and the values written on the ruleset. A forced exception is
## expected only when the hand, as the oracle holds it, has nothing else.
func _expected_reason(held: Array[PlayingCard], card: PlayingCard) -> Hearts.RuleReason:
	var first_trick: bool = _tricks_done == 0
	var only_hearts: bool = true
	var only_costly: bool = true
	for other: PlayingCard in held:
		only_hearts = only_hearts and other.suit == PlayingCard.Suit.HEARTS
		only_costly = only_costly and _costs(other)
	var why: Hearts.RuleReason = Hearts.RuleReason.VOID_IN_LED_SUIT
	if _trick_cards.is_empty():
		why = Hearts.RuleReason.OPEN_LEAD_NOT_HEARTS
		if first_trick and _is(card, PlayingCard.Suit.CLUBS, PlayingCard.Rank.TWO):
			why = Hearts.RuleReason.LEADS_TWO_OF_CLUBS
		elif _hearts_open or ruleset.hearts_breaking == HeartsPolicies.HeartsBreaking.ANY_TIME:
			why = Hearts.RuleReason.OPEN_LEAD
		elif _spares_queen() and _is_queen(card):
			why = Hearts.RuleReason.QUEEN_MAY_LEAD
		elif _spares_queen() and card.suit == PlayingCard.Suit.HEARTS and only_costly:
			why = Hearts.RuleReason.ONLY_HEARTS_OR_QUEEN_TO_LEAD
		elif only_hearts:
			why = Hearts.RuleReason.ONLY_HEARTS_TO_LEAD
	elif card.suit == _trick_cards[0].suit:
		why = Hearts.RuleReason.FOLLOWS_SUIT
	elif first_trick and ruleset.first_trick == HeartsPolicies.FirstTrick.NO_PENALTY_CARDS:
		if only_costly:
			why = Hearts.RuleReason.ONLY_PENALTY_CARDS
	return why


func _spares_queen() -> bool:
	return ruleset.hearts_breaking == HeartsPolicies.HeartsBreaking.QUEEN_SPARED


func _account_play(seat: int, card: PlayingCard) -> void:
	_held[seat].remove(card)
	_trick_seats.append(seat)
	_trick_cards.append(card)
	var queen_opens: bool = (
		ruleset.hearts_breaking == HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED
	)
	if card.suit == PlayingCard.Suit.HEARTS or (queen_opens and _is_queen(card)):
		_hearts_open = true


## The winner is the highest card of the suit that was led, read from the
## plays in order.
func _settle() -> void:
	var best: int = 0
	for play_index: int in range(1, SEATS):
		var card: PlayingCard = _trick_cards[play_index]
		if card.suit == _trick_cards[0].suit and card.rank > _trick_cards[best].rank:
			best = play_index
	var winner: int = _trick_seats[best]
	var cost: int = 0
	for card: PlayingCard in _trick_cards:
		cost += _points(card)
		_taken[winner].add(card)
		_gone.append(card)
	var trick: TrickResult = game.settle_trick()
	_expect(trick != null and trick.plays.size() == SEATS, "a trick of four")
	var back: TrickView = game.previous_trick()
	_expect(
		back != null and back.rule_reasons == _trick_reasons,
		"trick %d: the look back gives other reasons than the plays had" % (_tricks_done + 1)
	)
	_trick_reasons.clear()
	if trick != null:
		var seen: int = _observed_winner(trick)
		_expect(
			seen == winner,
			"trick %d went to seat %d, expected %d" % [_tricks_done + 1, seen, winner]
		)
		_expect(
			trick.points == cost,
			"trick %d cost %d, expected %d" % [_tricks_done + 1, trick.points, cost]
		)
	_trick_seats.clear()
	_trick_cards.clear()
	_leader = winner
	_tricks_done += 1


## The game's cards must be the oracle's cards, seat by seat, and 52 in
## all with none twice.
func _check_cards(hand: HeartsRound) -> void:
	var state: HeartsState = hand.position()
	var seen: Dictionary[StringName, bool] = {}
	var total: int = 0
	for seat: Hearts.Seat in Hearts.seats():
		_expect(
			_same_cards(state.hand(seat), _held[seat].cards()), "a hand differs from the account"
		)
		_expect(
			_same_cards(state.captured(seat), _taken[seat].cards()),
			"taken cards differ from the account"
		)
		for card: PlayingCard in state.hand(seat) + state.captured(seat):
			seen[card.id] = true
			total += 1
	var on_table: Array[PlayingCard] = []
	for placed: TrickPlay in state.trick():
		on_table.append(placed.card)
		seen[placed.card.id] = true
		total += 1
	_expect(_same_cards(on_table, _trick_cards), "the open trick differs from the account")
	_expect(
		total == CARD_COUNT and seen.size() == CARD_COUNT, "52 distinct cards are not conserved"
	)


func _check_end(hand: HeartsRound) -> void:
	_expect(hand.phase == HeartsRound.Phase.SCORED, "the hand did not finish")
	_expect(_tricks_done == HAND_SIZE, "not exactly 13 tricks")
	_expect(hand.tricks().size() == HAND_SIZE, "the game did not record 13 tricks")
	if hand.score == null:
		problems.append("the finished hand has no score")
		return
	var full: int = HAND_SIZE * ruleset.heart_points + ruleset.queen_of_spades_points
	var raw: Array[int] = []
	var shooter: int = -1
	for seat: int in range(SEATS):
		var hearts: int = 0
		var queens: int = 0
		for card: PlayingCard in _taken[seat].cards():
			if card.suit == PlayingCard.Suit.HEARTS:
				hearts += 1
			elif _is_queen(card):
				queens += 1
		raw.append(hearts * ruleset.heart_points + queens * ruleset.queen_of_spades_points)
		if hearts == HAND_SIZE and queens == 1:
			shooter = seat
	var charged: Array[int] = raw.duplicate()
	if shooter >= 0:
		for seat: int in range(SEATS):
			if ruleset.moon == HeartsPolicies.Moon.ADD_TO_OTHERS:
				charged[seat] = 0 if seat == shooter else full
			else:
				charged[seat] = -full if seat == shooter else 0
	var raw_sum: int = 0
	for value: int in raw:
		raw_sum += value
	_expect(raw_sum == full, "raw points are %d, expected %d" % [raw_sum, full])
	_expect(hand.score.raw == raw, "raw points are %s, expected %s" % [hand.score.raw, raw])
	var seen: Array[int] = _observed_points(hand)
	_expect(seen == charged, "the hand scores %s, expected %s" % [seen, charged])
	_expect(hand.score.has_shooter == (shooter >= 0), "the moon was reported wrongly")
	if shooter >= 0 and hand.score.has_shooter:
		_expect(hand.score.shooter == shooter, "the wrong seat was named as the shooter")
	_expect(game.scored != null and game.is_match_over(), "one hand must end a one-hand match")
	var queen_cues: int = -1
	var standouts: Array[String] = []
	if game.scored != null:
		queen_cues = 0
		for cue: NarrativeCue in game.scored.cues:
			if cue.kind == NarrativeCue.QUEEN_TAKEN:
				queen_cues += 1
			elif cue.kind == NarrativeCue.STANDOUT_PLAY:
				standouts.append(String(cue.id))
				_expect(cue.subject == Hearts.Seat.LEARNER, "a bot was credited with a standout")
	_expect(queen_cues == 1, "exactly one queen cue a hand, found %d" % queen_cues)
	_expect(
		standouts == _expected_cues,
		"standout cues are %s, expected %s" % [standouts, _expected_cues]
	)


func _holder_of_two_of_clubs() -> int:
	for seat: int in range(SEATS):
		for card: PlayingCard in _held[seat].cards():
			if _is(card, PlayingCard.Suit.CLUBS, PlayingCard.Rank.TWO):
				return seat
	return 0


func _is(card: PlayingCard, suit: PlayingCard.Suit, rank: PlayingCard.Rank) -> bool:
	return card.suit == suit and card.rank == rank


func _is_queen(card: PlayingCard) -> bool:
	return _is(card, PlayingCard.Suit.SPADES, PlayingCard.Rank.QUEEN)


## True for the fourteen cards the first-trick bar is about, whatever
## they are worth.
func _costs(card: PlayingCard) -> bool:
	return card.suit == PlayingCard.Suit.HEARTS or _is_queen(card)


func _points(card: PlayingCard) -> int:
	if card.suit == PlayingCard.Suit.HEARTS:
		return ruleset.heart_points
	return ruleset.queen_of_spades_points if _is_queen(card) else 0


func _same_cards(first: Array[PlayingCard], second: Array[PlayingCard]) -> bool:
	if first.size() != second.size():
		return false
	for card: PlayingCard in first:
		if not second.has(card):
			return false
	return true


func _expect(holds: bool, problem: String) -> void:
	if not holds and not problems.has(problem):
		problems.append(problem)
