# SPDX-License-Identifier: MPL-2.0
class_name LessonDeals
extends RefCounted
## Deals a new trick for the first lesson, another one every time.
##
## Four random cards each and a random leader make a position, and
## positions are drawn until one teaches something. In such a trick
##
## [br]- the learner follows somebody else’s lead, has to follow suit, holds
## another suit that is refused, and has a choice, and
## [br]- the choice matters: with one card the learner pays for the trick
## and with another somebody else does.
##
## Two tricks in three also have the queen of spades in them, whatever the
## learner plays.
##
## All of it is found by playing the trick out with each card the learner may
## choose, under the lesson's own rules and strategy.

## The ID of every trick dealt here. It names no seed, since cues carry it
## to an audience.
const TRICK_ID: StringName = &"hearts.trick"
const HAND: int = 4
## Tricks that teach come up every twenty draws or so, and with the queen
## in them every hundred.
const MOST_DRAWS: int = 5000


## The trick of this seed. The same seed gives the same trick.
static func of_seed(seed_value: int) -> HeartsFixture:
	var random: DealRandom = DealRandom.from_seed(seed_value)
	# The first draws from seeds next to each other are alike.
	random.next_below(2)
	random.next_below(2)
	var with_queen: bool = random.next_below(3) > 0
	for _draw: int in range(MOST_DRAWS):
		var drawn: HeartsFixture = _drawn(random, with_queen)
		if teaches(drawn, with_queen):
			return drawn
	return load(HeartsFixture.LAST_CLUB_PATH) as HeartsFixture


## Whether the learner has to follow, may choose, and pays with one card
## and not with another. [param with_queen] asks for the queen of spades in
## the trick as well.
static func teaches(fixture: HeartsFixture, with_queen: bool = false) -> bool:
	var report: SetupReport = HeartsSetup.validate(fixture)
	if not report.is_ok() or Hearts.is_learner(fixture.leader):
		return false
	var rules: HeartsRules = HeartsRules.new(report.rules)
	var state: HeartsState = report.initial_state.duplicate_state()
	while not Hearts.is_learner(state.turn):
		_play_for(rules, state)
	var legal: Array[PlayingCard] = []
	for option: RuleResult in rules.evaluate(state, state.turn):
		if option.allowed:
			legal.append(option.card)
		if option.reason == Hearts.RuleReason.VOID_IN_LED_SUIT:
			return false
	if legal.size() < 2 or legal.size() == state.hand(state.turn).size():
		return false
	var pays: bool = false
	var spared: bool = false
	for card: PlayingCard in legal:
		var trick: TrickResult = _settled(rules, state, card)
		if with_queen and not trick.queen_of_spades_taken():
			return false
		if trick.points > 0 and Hearts.is_learner(trick.winner):
			pays = true
		elif trick.points > 0:
			spared = true
	return pays and spared


static func _drawn(random: DealRandom, with_queen: bool) -> HeartsFixture:
	var fixture: HeartsFixture = HeartsFixture.new()
	fixture.fixture_id = TRICK_ID
	var deck: Array[PlayingCard] = random.shuffled_deck()
	if with_queen:
		# Someone other than the learner holds her: the first card of a hand.
		var at: int = deck.find(PlayingCard.of(PlayingCard.Suit.SPADES, PlayingCard.Rank.QUEEN))
		var others: Array[int] = [0, 1, 3]
		var place: int = others[random.next_below(others.size())] * HAND
		deck[at] = deck[place]
		deck[place] = PlayingCard.from_id(&"QS")
	for seat: int in range(Hearts.SEAT_COUNT):
		var hand: Array[PlayingCard] = deck.slice(seat * HAND, seat * HAND + HAND)
		hand.sort_custom(PlayingCard.hand_order)
		var ids: PackedStringArray = PackedStringArray()
		for card: PlayingCard in hand:
			ids.append(String(card.id))
		fixture.hands.append(ids)
	var leaders: Array[Hearts.Seat] = [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]
	fixture.leader = leaders[random.next_below(leaders.size())]
	fixture.hearts_broken = true
	var usual: HeartsFixture = load(HeartsFixture.LAST_CLUB_PATH)
	fixture.concept_ids = usual.concept_ids.duplicate()
	fixture.ruleset = usual.ruleset
	return fixture


static func _settled(rules: HeartsRules, before: HeartsState, card: PlayingCard) -> TrickResult:
	var state: HeartsState = before.duplicate_state()
	rules.commit_play(state, state.turn, card)
	while not state.is_trick_complete():
		_play_for(rules, state)
	return rules.capture_trick(state)


static func _play_for(rules: HeartsRules, state: HeartsState) -> void:
	var seat: Hearts.Seat = state.turn
	var seen: SeatObservation = SeatObservation.new(
		seat, state.hand(seat), state.trick(), rules.evaluate(state, seat)
	)
	rules.commit_play(state, seat, HeartsStrategy.for_lesson().choose(seen).card)
