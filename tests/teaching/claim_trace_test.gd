# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Verification row 4, "Teachers invent reasons": every claim a reason's
## text makes is checked against the whole table, hidden hands included,
## for every decision of many played hands. The checks here read cards and
## call no strategy rule, so a rule that fires where its claim is false is
## caught. N01: a forced play gets the forced reason and no tactic.

const SEEDS: int = 60
const QUEEN: StringName = &"QS"

var _counts: Dictionary[Hearts.StrategyReason, int] = {}
var _problems: Array[String] = []


func _own(hand: HeartsRound, seat: Hearts.Seat, suit: PlayingCard.Suit) -> Array[PlayingCard]:
	var found: Array[PlayingCard] = []
	for card: PlayingCard in hand.hand(seat):
		if card.suit == suit:
			found.append(card)
	return found


func _legal(hand: HeartsRound, seat: Hearts.Seat) -> Array[PlayingCard]:
	var legal: Array[PlayingCard] = []
	for option: RuleResult in hand.evaluate(seat):
		if option.allowed:
			legal.append(option.card)
	return legal


func _winner(trick: Array[TrickPlay]) -> PlayingCard:
	var best: PlayingCard = trick[0].card
	for play: TrickPlay in trick:
		if play.card.suit == best.suit and play.card.rank > best.rank:
			best = play.card
	return best


func _has_penalty(trick: Array[TrickPlay]) -> bool:
	for play: TrickPlay in trick:
		if play.card.is_penalty_card():
			return true
	return false


## True when another seat still holds the queen of spades.
func _queen_elsewhere(hand: HeartsRound, seat: Hearts.Seat) -> bool:
	for other: Hearts.Seat in Hearts.seats():
		if other != seat and hand.hand(other).has(PlayingCard.from_id(QUEEN)):
			return true
	return false


func _top(cards: Array[PlayingCard]) -> PlayingCard.Rank:
	var best: PlayingCard.Rank = PlayingCard.Rank.TWO
	for card: PlayingCard in cards:
		best = maxi(best, card.rank) as PlayingCard.Rank
	return best


## The seat that played [param card] to a settled trick led in
## [param suit], or -1.
func _showed_void_with(hand: HeartsRound, card: PlayingCard, suit: PlayingCard.Suit) -> int:
	for trick: TrickResult in hand.tricks():
		for play: TrickPlay in trick.plays:
			if play.card == card and trick.led_suit == suit and card.suit != suit:
				return play.seat
	return -1


## Whether a card led by [param seat] can win, read from all four hands.
func _cannot_win(hand: HeartsRound, seat: Hearts.Seat, card: PlayingCard) -> bool:
	var higher: bool = false
	for other: Hearts.Seat in Hearts.seats():
		if other == seat:
			continue
		for held: PlayingCard in _own(hand, other, card.suit):
			if held.rank < card.rank:
				return false
			higher = true
	return higher


func _claims_hold(hand: HeartsRound, decision: PlayDecision) -> bool:
	var seat: Hearts.Seat = decision.seat
	var card: PlayingCard = decision.card
	var trick: Array[TrickPlay] = hand.position().trick()
	var leads: bool = trick.is_empty()
	var legal: Array[PlayingCard] = _legal(hand, seat)
	var void_now: bool = not leads and _own(hand, seat, trick[0].card.suit).is_empty()
	var follows: bool = not leads and not void_now
	var same_suit: Array[PlayingCard] = _own(hand, seat, card.suit)
	var holds_queen: bool = hand.hand(seat).has(PlayingCard.from_id(QUEEN))
	var holds: bool = false
	match decision.reason:
		Hearts.StrategyReason.FORCED_PLAY:
			holds = legal.size() == 1
		Hearts.StrategyReason.CREATE_VOID:
			holds = same_suit.size() == 1 and not card.is_penalty_card()
		Hearts.StrategyReason.SHORTEN_SUIT:
			var short: bool = same_suit.size() >= 2 and same_suit.size() <= 3
			holds = leads and short and decision.supporting_cards == same_suit
		Hearts.StrategyReason.PRESERVE_LOW:
			var losing: int = 0
			var higher_loser: bool = false
			for held: PlayingCard in same_suit:
				if held.rank < _winner(trick).rank:
					losing += 1
					higher_loser = higher_loser or held.rank > card.rank
			holds = follows and losing >= 2 and not higher_loser
			holds = holds and card.rank < _winner(trick).rank
		Hearts.StrategyReason.DUCK_UNDER:
			holds = follows and card.rank < _winner(trick).rank
		Hearts.StrategyReason.LOWEST_LEGAL:
			holds = true
			for other: PlayingCard in legal:
				holds = holds and other.rank >= card.rank
		Hearts.StrategyReason.DISCARD_QUEEN:
			holds = void_now and card.is_queen_of_spades()
		Hearts.StrategyReason.DISCARD_HEART:
			holds = void_now and card.is_heart() and card.rank == _top(same_suit)
		Hearts.StrategyReason.DISCARD_HIGH:
			holds = void_now and card.rank == _top(legal)
		Hearts.StrategyReason.OPENING_CLUB:
			holds = (
				follows
				and hand.position().opening_trick
				and card.suit == PlayingCard.Suit.CLUBS
				and card.rank == _top(same_suit)
				and (
					hand.observation(seat).rule_snapshot.policies.first_trick
					== HeartsPolicies.FirstTrick.NO_PENALTY_CARDS
				)
			)
		Hearts.StrategyReason.COSTLY_WIN:
			var cost: int = 0
			var rules: HeartsRulesSnapshot = hand.observation(seat).rule_snapshot
			for play: TrickPlay in trick:
				cost += rules.penalty_for(play.card)
			holds = follows and trick.size() == 3 and cost > 0 and not card.is_queen_of_spades()
			for other: PlayingCard in legal:
				holds = (
					holds
					and other.rank > _winner(trick).rank
					and (other.is_queen_of_spades() or other.rank <= card.rank)
				)
		Hearts.StrategyReason.AVOID_HIGH_SPADE:
			var spades: Array[PlayingCard] = _own(hand, seat, PlayingCard.Suit.SPADES)
			holds = (
				leads
				and _queen_elsewhere(hand, seat)
				and spades.size() == 1
				and spades[0].rank > PlayingCard.Rank.QUEEN
				and card.suit != PlayingCard.Suit.SPADES
			)
		Hearts.StrategyReason.TAKE_SAFE_TRICK:
			var wins: bool = follows and card.rank > _winner(trick).rank
			var free: bool = not _has_penalty(trick) and not card.is_penalty_card()
			holds = trick.size() == 3 and free and wins
		Hearts.StrategyReason.KEEP_QUEEN:
			holds = holds_queen and not card.is_queen_of_spades()
		Hearts.StrategyReason.UNLOAD_QUEEN:
			var under: bool = follows and _winner(trick).rank > PlayingCard.Rank.QUEEN
			holds = under and card.is_queen_of_spades()
		Hearts.StrategyReason.FLUSH_QUEEN:
			var low: bool = _top(same_suit) < PlayingCard.Rank.QUEEN
			var spade: bool = card.suit == PlayingCard.Suit.SPADES
			holds = leads and spade and low and _queen_elsewhere(hand, seat)
		Hearts.StrategyReason.SHED_HIGH_SPADE:
			var high: bool = card.suit == PlayingCard.Suit.SPADES and card.rank > 12
			holds = void_now and high and _queen_elsewhere(hand, seat)
		Hearts.StrategyReason.AVOID_SHOWN_VOID:
			var suit: PlayingCard.Suit = decision.subject_suit
			var shown_by: int = _showed_void_with(hand, decision.supporting_cards[0], suit)
			var truly_void: bool = _own(hand, decision.subject_seat, suit).is_empty()
			var stays_out: bool = leads and card.suit != suit
			holds = shown_by == decision.subject_seat and truly_void and stays_out
		Hearts.StrategyReason.SAFE_LOW_LEAD:
			holds = leads and _cannot_win(hand, seat, card)
	return holds


## The claim of a short-suit pass: the cards shown as evidence are the
## seat's cards of that suit, the very same ones and no others, and every
## one of them is passed.
func _passes_whole_suit(suit_cards: Array[PlayingCard], passed: PassDecision) -> bool:
	var whole: bool = passed.supporting_cards.size() == suit_cards.size()
	for card: PlayingCard in suit_cards:
		whole = whole and passed.cards.has(card) and passed.supporting_cards.has(card)
	for card: PlayingCard in passed.supporting_cards:
		whole = whole and suit_cards.has(card)
	return whole


func _short_suit(passed: Array[PlayingCard], evidence: Array[PlayingCard]) -> PassDecision:
	return (
		PassDecision
		. new(Hearts.Seat.EMILY, passed, Hearts.StrategyReason.PASS_SHORT_SUIT)
		. supported_by(evidence)
		. about_suit(PlayingCard.Suit.DIAMONDS)
	)


## Plays one hand and checks every bot decision before it is made.
func _trace(seed_value: int, profiles: ProfileAssignment, ruleset: HeartsRuleset = null) -> void:
	var setup: HandSetup = HandTestSupport.seeded(seed_value)
	if ruleset != null:
		setup.ruleset = ruleset
	setup.first_hand_number = 1 + seed_value % 4
	setup.profiles = profiles
	var game: HeartsGame = HandTestSupport.begun_game(setup)
	var hand: HeartsRound = game.current_round
	if hand.phase == HeartsRound.Phase.PASSING:
		for seat: Hearts.Seat in Hearts.seats():
			var passed: PassDecision = game.bot_pass(seat)
			_counts[passed.reason] = _counts.get(passed.reason, 0) + 1
			var whole_suit: bool = true
			if passed.reason == Hearts.StrategyReason.PASS_SHORT_SUIT:
				whole_suit = _passes_whole_suit(_own(hand, seat, passed.subject_suit), passed)
			if not whole_suit or passed.cards.size() != 3:
				_problems.append("seed %d: %s passes without its claim" % [seed_value, seat])
		for seat: Hearts.Seat in Hearts.seats():
			hand.submit_pass(seat, game.bot_pass(seat).cards)
		hand.exchange()
	while hand.phase == HeartsRound.Phase.PLAYING:
		var seat: Hearts.Seat = hand.turn
		var decision: PlayDecision = game.bot_play(seat)
		_counts[decision.reason] = _counts.get(decision.reason, 0) + 1
		var text: String = HeartsReasonText.play_text(decision, hand.observation(seat))
		var worded: bool = (
			text.contains(HeartsRuleText.card_phrase(decision.card)) and not text.contains("%")
		)
		if not _claims_hold(hand, decision) or not worded:
			(
				_problems
				. append(
					(
						"seed %d trick %d: %s plays %s for %s, which does not hold: %s"
						% [
							seed_value,
							hand.tricks().size() + 1,
							Hearts.seat_key(seat),
							decision.card,
							Hearts.strategy_reason_key(decision.reason),
							text,
						]
					)
				)
			)
		game.play(seat, decision.card)
		if hand.is_trick_complete():
			game.settle_trick()


func test_every_claim_of_every_decision_holds_on_the_whole_table() -> void:
	_counts.clear()
	_problems.clear()
	var tables: Array[ProfileAssignment] = [
		ProfileAssignment.teaching(),
		ProfileAssignment.uniform(StrategyProfile.Kind.CARD_TRACKING),
		ProfileAssignment.uniform(StrategyProfile.Kind.POSITIONAL),
		ProfileAssignment.all_casual(),
	]
	for seed_value: int in range(SEEDS):
		_trace(seed_value, tables[seed_value % tables.size()])
	# With all positional seats, trick four leads 3D instead of a lone KS.
	# Five diamonds leave no short suit to explain the alternative lead.
	_trace(11, ProfileAssignment.uniform(StrategyProfile.Kind.POSITIONAL))
	assert_array(_problems.slice(0, 5)).is_empty()
	# Every reason fired, so every claim was put to the test.
	var missing: Array[String] = []
	for reason: Hearts.StrategyReason in Hearts.StrategyReason.values():
		if _counts.get(reason, 0) == 0:
			missing.append(String(Hearts.strategy_reason_key(reason)))
	assert_array(missing).is_empty()
	assert_int(_counts[Hearts.StrategyReason.FORCED_PLAY]).is_greater(100)


func test_the_check_notices_a_claim_that_does_not_hold() -> void:
	var game: HeartsGame = HandTestSupport.begun_game(
		HandSetup.from_deal(
			HandTestSupport.standard_ruleset(), HandTestSupport.moon_deal(), Hearts.Visibility.OPEN
		)
	)
	var hand: HeartsRound = game.current_round
	var two: PlayingCard = PlayingCard.from_id(&"2C")
	var forced: PlayDecision = game.bot_play(Hearts.Seat.EMILY)
	assert_int(forced.reason).is_equal(Hearts.StrategyReason.FORCED_PLAY)
	assert_bool(_claims_hold(hand, forced)).is_true()
	# The two of clubs cannot win a trick, and the check knows it.
	assert_bool(_cannot_win(hand, Hearts.Seat.EMILY, two)).is_true()
	# The same card under a reason it has not earned: Emily holds twelve clubs.
	var support: Array[PlayingCard] = [two]
	for reason: Hearts.StrategyReason in [
		Hearts.StrategyReason.CREATE_VOID,
		Hearts.StrategyReason.KEEP_QUEEN,
		Hearts.StrategyReason.DISCARD_QUEEN,
		Hearts.StrategyReason.FLUSH_QUEEN,
		Hearts.StrategyReason.TAKE_SAFE_TRICK,
	]:
		var invented: PlayDecision = PlayDecision.new(Hearts.Seat.EMILY, two, reason, support)
		assert_bool(_claims_hold(hand, invented)).is_false()


func test_l7_the_claims_hold_under_the_other_policies_too() -> void:
	var any_card: HeartsRuleset = HandTestSupport.ruleset_with(
		&"first_trick", HeartsPolicies.FirstTrick.ANY_CARD
	)
	var either: HeartsRuleset = HandTestSupport.ruleset_with(
		&"hearts_breaking", HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED
	)
	var free_queen: HeartsRuleset = HandTestSupport.ruleset_with(&"queen_of_spades_points", 0)
	var subtract: HeartsRuleset = HandTestSupport.ruleset_with(
		&"moon", HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	)
	var names: Array[String] = ["any_card", "heart_or_queen", "zero_point_queen", "subtract_moon"]
	var rulesets: Array[HeartsRuleset] = [any_card, either, free_queen, subtract]
	var tables: Array[ProfileAssignment] = [
		ProfileAssignment.teaching(),
		ProfileAssignment.uniform(StrategyProfile.Kind.CARD_TRACKING),
		ProfileAssignment.uniform(StrategyProfile.Kind.POSITIONAL),
		ProfileAssignment.all_casual(),
	]
	for index: int in range(rulesets.size()):
		_counts.clear()
		_problems.clear()
		for seed_value: int in range(100, 124):
			_trace(seed_value, tables[seed_value % tables.size()], rulesets[index])
		(
			assert_array(_problems.slice(0, 3))
			. override_failure_message("%s: %s" % [names[index], _problems.slice(0, 3)])
			. is_empty()
		)
		assert_int(_counts.size()).is_greater(8)


func test_l6_short_suit_evidence_must_be_the_suit_itself() -> void:
	var held: Array[PlayingCard] = HandTestSupport.cards("4D 9D")
	var passed: Array[PlayingCard] = HandTestSupport.cards("4D 9D AS")
	var honest: PassDecision = _short_suit(passed, HandTestSupport.cards("4D 9D"))
	assert_bool(_passes_whole_suit(held, honest)).is_true()
	# As many cards as the suit holds, and not the suit's cards.
	var other: PassDecision = _short_suit(passed, HandTestSupport.cards("4D AS"))
	assert_bool(_passes_whole_suit(held, other)).is_false()
	var unrelated: PassDecision = _short_suit(passed, HandTestSupport.cards("KC QC"))
	assert_bool(_passes_whole_suit(held, unrelated)).is_false()
	# A card of the suit kept back.
	var kept: PassDecision = _short_suit(HandTestSupport.cards("4D KC AS"), held)
	assert_bool(_passes_whole_suit(held, kept)).is_false()
