# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Verification row 3 and T02: changing only cards the acting seat cannot
## know leaves what it observes, and what each of the three strategy
## profiles decides and why, exactly as they were. The card tracker's
## memory is part of that: it is rebuilt from the observation each time.
##
## Each pair of worlds is reachable. A hand is played out once and its
## accepted actions kept. At a chosen action the seat about to act is
## fixed, two cards it cannot know change places between two other seats
## in the deal, and the same earlier actions are replayed on the changed
## deal. The pair counts only when the rules accept every one of them, so
## the same public history really can come from both deals. Hands are
## compared card by card and observations field by field, private fields
## included.

const SEEDS: int = 16
const TWO_OF_CLUBS: StringName = &"2C"
## How many different strategy reasons the compared decisions must cover.
const REASONS_SEEN: int = 14


func _dump(value: Variant) -> String:
	return AudienceLog.new().describe(value, 0)


## The actions of one bot-played hand from the given deal.
func _history(deal: HeartsDeal) -> Array[HandAction]:
	var runner: HeartsRunner = HeartsRunner.new()
	var setup: HandSetup = HandSetup.from_deal(
		HandTestSupport.standard_ruleset(), deal, Hearts.Visibility.CONCEALED
	)
	setup.profiles = ProfileAssignment.teaching()
	var result: MatchResult = runner.run(setup)
	return result.hands[0].actions


func _round_at(deal: HeartsDeal, prefix: Array[HandAction]) -> HeartsRound:
	var hand: HeartsRound = HeartsRound.from_deal(HandTestSupport.rules(), deal)
	return hand if DealTestSupport.replay(hand, prefix) else null


## The seats other than [param actor] that still hold a dealt card the
## actor cannot know, each with one such card picked by [param random].
func _hidden_picks(
	deal: HeartsDeal, hand: HeartsRound, actor: Hearts.Seat, random: DealRandom
) -> Dictionary[Hearts.Seat, PlayingCard]:
	var picks: Dictionary[Hearts.Seat, PlayingCard] = {}
	for seat: Hearts.Seat in Hearts.seats():
		if seat == actor:
			continue
		var unknown: Array[PlayingCard] = []
		for card: PlayingCard in hand.hand(seat):
			# A card dealt to the seat and still there was never passed, so
			# the actor has not seen it. Once play starts the two of clubs
			# is public, because its holder leads. While seats still pass
			# it is as hidden as any other card.
			var public: bool = card.id == TWO_OF_CLUBS and hand.phase != HeartsRound.Phase.PASSING
			if deal.hand(seat).has(card) and not public:
				unknown.append(card)
		if not unknown.is_empty():
			picks[seat] = unknown[random.next_below(unknown.size())]
	return picks


## A reachable twin of the position before action [param cut]: the deal
## with two cards hidden from the actor swapped, or null when no swap
## tried keeps the earlier actions legal.
func _twin_deal(
	deal: HeartsDeal, actions: Array[HandAction], cut: int, random: DealRandom
) -> HeartsDeal:
	var actor: Hearts.Seat = actions[cut].seat
	var prefix: Array[HandAction] = actions.slice(0, cut)
	var here: HeartsRound = _round_at(deal, prefix)
	for _attempt: int in range(6):
		var picks: Dictionary[Hearts.Seat, PlayingCard] = _hidden_picks(deal, here, actor, random)
		var seats: Array[Hearts.Seat] = picks.keys()
		if seats.size() < 2:
			return null
		var first: Hearts.Seat = seats[random.next_below(seats.size())]
		seats.erase(first)
		var second: Hearts.Seat = seats[random.next_below(seats.size())]
		var twin: HeartsDeal = DealTestSupport.swapped_deal(
			deal, first, picks[first], second, picks[second]
		)
		if _round_at(twin, prefix) != null:
			return twin
	return null


## What each of the three profiles would do here, and why: T02.
func _decision_text(hand: HeartsRound, seat: Hearts.Seat) -> String:
	var seen: SeatObservation = hand.observation(seat)
	var parts: PackedStringArray = PackedStringArray()
	for kind: StrategyProfile.Kind in StrategyProfile.kinds():
		if hand.phase == HeartsRound.Phase.PASSING:
			var pass_choice: PassDecision = StrategyProfile.choose_pass(kind, seen, 3)
			(
				parts
				. append(
					(
						"pass %s because %d with %s about %s"
						% [
							HandTestSupport.ids(pass_choice.cards),
							pass_choice.reason,
							HandTestSupport.ids(pass_choice.supporting_cards),
							pass_choice.subject_suit if pass_choice.has_subject_suit else -1,
						]
					)
				)
			)
			continue
		var choice: PlayDecision = StrategyProfile.strategy(kind).choose(seen)
		(
			parts
			. append(
				(
					"play %s because %d with %s about %s %s"
					% [
						choice.card,
						choice.reason,
						HandTestSupport.ids(choice.supporting_cards),
						choice.subject_seat if choice.has_subject_seat else -1,
						choice.subject_suit if choice.has_subject_suit else -1,
					]
				)
			)
		)
	return " | ".join(parts)


func test_a_seat_decides_the_same_in_every_reachable_world_it_cannot_tell_apart() -> void:
	var pairs: int = 0
	var unreachable: int = 0
	var passes: int = 0
	var late: int = 0
	var reasons: Dictionary[String, bool] = {}
	for seed_value: int in range(SEEDS):
		var deal: HeartsDeal = DealTestSupport.seed_deal(seed_value, 1 + seed_value % 4)
		var actions: Array[HandAction] = _history(deal)
		var random: DealRandom = DealRandom.from_seed(seed_value + 9000)
		for _cut: int in range(10):
			var cut: int = random.next_below(actions.size() - 8)
			var actor: Hearts.Seat = actions[cut].seat
			var twin: HeartsDeal = _twin_deal(deal, actions, cut, random)
			if twin == null:
				unreachable += 1
				continue
			var prefix: Array[HandAction] = actions.slice(0, cut)
			var here: HeartsRound = _round_at(deal, prefix)
			var there: HeartsRound = _round_at(twin, prefix)
			# The worlds really differ, in hands the actor does not hold.
			var differing: int = 0
			for seat: Hearts.Seat in Hearts.seats():
				if there.hand(seat) != here.hand(seat):
					differing += 1
			assert_int(differing).is_equal(2)
			assert_array(there.hand(actor)).is_equal(here.hand(actor))
			assert_int(there.phase).is_equal(here.phase)
			if here.phase == HeartsRound.Phase.PLAYING:
				assert_int(here.turn).is_equal(actor)
				assert_int(there.turn).is_equal(actor)
			# What the actor observes is the same, field by field.
			(
				assert_str(_dump(there.observation(actor)))
				. override_failure_message(
					"seed %d cut %d: %s observes a hidden difference" % [seed_value, cut, actor]
				)
				. is_equal(_dump(here.observation(actor)))
			)
			# So is what it decides, and why.
			var decision: String = _decision_text(here, actor)
			assert_str(_decision_text(there, actor)).is_equal(decision)
			for part: String in decision.split(" | "):
				reasons[part.get_slice(" because ", 1).get_slice(" ", 0)] = true
			pairs += 1
			if here.phase == HeartsRound.Phase.PASSING:
				passes += 1
			elif cut > 30:
				late += 1
	assert_int(pairs).is_greater(100)
	assert_int(passes).is_greater(3)
	assert_int(late).is_greater(15)
	assert_int(unreachable).is_less(pairs)
	assert_int(reasons.size()).is_greater_equal(REASONS_SEEN)


## The judge's verdict on every legal card of the seat to act, at a
## threshold of one point so that every certain difference shows.
func _verdict_text(hand: HeartsRound, seat: Hearts.Seat) -> String:
	var seen: SeatObservation = hand.observation(seat)
	var rules: HeartsRulesSnapshot = HeartsSetup.snapshot_of(HandTestSupport.standard_ruleset())
	var parts: PackedStringArray = PackedStringArray()
	for card: PlayingCard in seen.allowed_cards():
		parts.append(StandoutJudge.judge(seen, card, rules, 1).fingerprint())
	return " | ".join(parts)


func test_n02_the_standout_verdict_is_the_same_in_every_world_the_seat_cannot_tell_apart() -> void:
	# Hidden cards change places among the other seats and everything
	# public stays as it was. The verdict on each legal card must not move,
	# in a position where a verdict is given and in one where it is not.
	var pairs: int = 0
	var standouts: int = 0
	var held_back: int = 0
	var learner_pairs: int = 0
	for seed_value: int in range(SEEDS):
		var deal: HeartsDeal = DealTestSupport.seed_deal(seed_value, 1 + seed_value % 4)
		var actions: Array[HandAction] = _history(deal)
		var random: DealRandom = DealRandom.from_seed(seed_value + 4100)
		for cut: int in range(actions.size() - 4):
			if actions[cut].kind != HandAction.Kind.PLAY:
				continue
			var actor: Hearts.Seat = actions[cut].seat
			var prefix: Array[HandAction] = actions.slice(0, cut)
			var here: HeartsRound = _round_at(deal, prefix)
			var verdicts: String = _verdict_text(here, actor)
			var telling: bool = verdicts.contains("none/") or verdicts.contains("moon_open/")
			# Every position with a certain difference, and one in five
			# of the rest.
			if not telling and random.next_below(5) != 0:
				continue
			var twin: HeartsDeal = _twin_deal(deal, actions, cut, random)
			if twin == null:
				continue
			var there: HeartsRound = _round_at(twin, prefix)
			assert_bool(_dump(there.position()) == _dump(here.position())).is_false()
			assert_array(there.hand(actor)).is_equal(here.hand(actor))
			(
				assert_str(_verdict_text(there, actor))
				. override_failure_message(
					(
						"seed %d cut %d: the verdict for %s moved with a hidden card"
						% [seed_value, cut, actor]
					)
				)
				. is_equal(verdicts)
			)
			pairs += 1
			if actor == Hearts.Seat.LEARNER:
				learner_pairs += 1
			if verdicts.contains(" none/"):
				standouts += 1
			if verdicts.contains(" moon_open/"):
				held_back += 1
	assert_int(pairs).is_greater(300)
	assert_int(learner_pairs).is_greater(60)
	assert_int(standouts).is_greater(60)
	assert_int(held_back).is_greater(30)


func test_the_audience_view_is_the_same_in_every_world_the_learner_cannot_tell_apart() -> void:
	var learner: Hearts.Seat = Hearts.Seat.LEARNER
	var pairs: int = 0
	var none: Array[int] = [0, 0, 0, 0]
	for seed_value: int in range(SEEDS):
		var deal: HeartsDeal = DealTestSupport.seed_deal(seed_value, 1 + seed_value % 4)
		var actions: Array[HandAction] = _history(deal)
		var random: DealRandom = DealRandom.from_seed(seed_value + 77)
		for cut: int in range(actions.size() - 6):
			if actions[cut].seat != learner:
				continue
			var twin: HeartsDeal = _twin_deal(deal, actions, cut, random)
			if twin == null:
				continue
			var prefix: Array[HandAction] = actions.slice(0, cut)
			var here: HeartsRound = _round_at(deal, prefix)
			var there: HeartsRound = _round_at(twin, prefix)
			assert_bool(_dump(there.position()) == _dump(here.position())).is_false()
			var shown: TableSnapshot = TableSnapshot.audience_view(
				here.position(), Hearts.Visibility.CONCEALED, 1, none, here.has_leader
			)
			var shown_there: TableSnapshot = TableSnapshot.audience_view(
				there.position(), Hearts.Visibility.CONCEALED, 1, none, there.has_leader
			)
			assert_str(_dump(shown_there)).is_equal(_dump(shown))
			pairs += 1
	assert_int(pairs).is_greater(80)


func test_h2_a_passing_seat_cannot_tell_who_holds_the_two_of_clubs() -> void:
	var two: PlayingCard = PlayingCard.from_id(TWO_OF_CLUBS)
	var none: Array[int] = [0, 0, 0, 0]
	var compared: int = 0
	for seed_value: int in range(10):
		var deal: HeartsDeal = DealTestSupport.seed_deal(seed_value)
		var here: HeartsRound = HeartsRound.from_deal(HandTestSupport.rules(), deal)
		for holder: Hearts.Seat in Hearts.seats():
			if not deal.hand(holder).has(two):
				continue
			for other: Hearts.Seat in Hearts.seats():
				if other == holder:
					continue
				var there: HeartsRound = HeartsRound.from_deal(
					HandTestSupport.rules(),
					DealTestSupport.swapped_deal(deal, holder, two, other, deal.hand(other)[0])
				)
				for watcher: Hearts.Seat in Hearts.seats():
					if watcher == holder or watcher == other:
						continue
					assert_str(_dump(there.observation(watcher))).is_equal(
						_dump(here.observation(watcher))
					)
					assert_str(_decision_text(there, watcher)).is_equal(
						_decision_text(here, watcher)
					)
					compared += 1
				if holder != Hearts.Seat.LEARNER and other != Hearts.Seat.LEARNER:
					(
						assert_str(
							_dump(
								TableSnapshot.audience_view(
									there.position(),
									Hearts.Visibility.CONCEALED,
									1,
									none,
									there.has_leader
								)
							)
						)
						. is_equal(
							_dump(
								TableSnapshot.audience_view(
									here.position(),
									Hearts.Visibility.CONCEALED,
									1,
									none,
									here.has_leader
								)
							)
						)
					)
	assert_int(compared).is_equal(60)


func test_a_twin_that_the_actor_could_tell_apart_is_noticed() -> void:
	# The check itself: swap a card the actor does hold and the observation
	# must differ.
	var deal: HeartsDeal = DealTestSupport.seed_deal(3, 4)
	var actor: Hearts.Seat = HeartsRound.from_deal(HandTestSupport.rules(), deal).turn
	var other: Hearts.Seat = ((actor + 1) % 4) as Hearts.Seat
	var twin: HeartsDeal = DealTestSupport.swapped_deal(
		deal, actor, deal.hand(actor)[12], other, deal.hand(other)[12]
	)
	var here: HeartsRound = HeartsRound.from_deal(HandTestSupport.rules(), deal)
	var there: HeartsRound = HeartsRound.from_deal(HandTestSupport.rules(), twin)
	assert_str(_dump(there.observation(actor))).is_not_equal(_dump(here.observation(actor)))


func test_a_history_that_cannot_come_from_the_twin_deal_is_left_out() -> void:
	var deal: HeartsDeal = HandTestSupport.moon_deal()
	var actions: Array[HandAction] = _history(deal)
	# Emily leads 2C. James has no club and discards. Give James one of
	# Emily's clubs and that discard is no longer legal, so the same three
	# actions cannot come from the changed deal.
	assert_str(str(actions[0])).is_equal("play emily 2C")
	assert_int(actions[2].seat).is_equal(Hearts.Seat.JAMES)
	var kept: PlayingCard = PlayingCard.from_id(&"2S")
	assert_object(actions[2].cards[0]).is_not_same(kept)
	var twin: HeartsDeal = DealTestSupport.swapped_deal(
		deal, Hearts.Seat.JAMES, kept, Hearts.Seat.EMILY, PlayingCard.from_id(&"3C")
	)
	assert_bool(twin.is_complete()).is_true()
	assert_object(_round_at(deal, actions.slice(0, 3))).is_not_null()
	assert_object(_round_at(twin, actions.slice(0, 2))).is_not_null()
	assert_object(_round_at(twin, actions.slice(0, 3))).is_null()


func test_observation_carries_no_card_of_another_hand() -> void:
	for seed_value: int in range(3):
		var game: HeartsGame = HandTestSupport.begun_game(HandTestSupport.seeded(seed_value))
		var hand: HeartsRound = game.current_round
		var picker: Callable = func(seat: Hearts.Seat, legal: Array[PlayingCard]) -> PlayingCard:
			var seen: SeatObservation = hand.observation(seat)
			var known: Array[PlayingCard] = seen.hand
			known.append_array(seen.knowledge.played_cards())
			known.append_array(seen.knowledge.passed)
			for play: TrickPlay in seen.trick:
				known.append(play.card)
			var found: AudienceLog = AudienceLog.new()
			found.note("observation", [seen])
			for card: PlayingCard in found.cards[0].cards():
				assert_bool(known.has(card)).is_true()
			assert_str(found.entries[0]).not_contains("seed")
			return HandTestSupport.lowest(legal)
		HandTestSupport.play_hand(game, picker)
