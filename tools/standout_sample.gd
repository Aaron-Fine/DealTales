# SPDX-License-Identifier: MPL-2.0
# How often the standout judge fires for the learner's seat. Run through
# `just sample-standout`. Arguments after `--`: --count=N matches and
# --start=N, the first seed. Each match is four hands under the standard
# rules with the teaching assignment, as in docs/content-bill.md.
#
# Nobody plays the learner's seat here. Two stand-ins are sampled: the
# casual profile, which ducks and discards the queen whenever it can, and
# a seat that picks any legal card at random. Every play that has a
# certain difference at one point is judged again at each threshold of
# interest, since the alternatives the moon guard allows depend on the
# threshold asked for. Prints a table. Changes nothing.
extends SceneTree

const HANDS: int = 4
const THRESHOLDS: Array[int] = [1, 2, 3, 4, 5, 13, 14]
const BOTS: Array[Hearts.Seat] = [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]
const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER

## For each sampled hand, one entry per play that found a certain
## difference: its verdicts, one per threshold in [constant THRESHOLDS].
var _hands: Array[Array] = []
var _plays: int = 0
var _forced: int = 0


func _initialize() -> void:
	var asked: RandomRunRange = RandomRunRange.parse(OS.get_cmdline_user_args())
	if asked.error != "":
		printerr("sample-standout: %s" % asked.error)
		quit(1)
		return
	for random_learner: bool in [false, true]:
		_hands.clear()
		_plays = 0
		_forced = 0
		for seed_value: int in range(asked.start, asked.start + asked.count):
			if not _play_match(seed_value, random_learner):
				printerr("sample-standout: seed %d did not play" % seed_value)
				quit(1)
				return
		_print_table("random legal" if random_learner else "casual", asked)
	quit(0)


func _play_match(seed_value: int, random_learner: bool) -> bool:
	var setup: HandSetup = HandSetup.seeded(
		HeartsSettings.default_ruleset(),
		seed_value,
		Hearts.Visibility.OPEN,
		MatchLength.fixed_hands(HANDS)
	)
	setup.profiles = ProfileAssignment.teaching()
	var game: HeartsGame = HeartsGame.new()
	if not game.prepare(setup).is_ok():
		return false
	var random: DealRandom = DealRandom.from_seed(seed_value * 31 + 7)
	game.begin_hand()
	while true:
		_play_hand(game, random if random_learner else null)
		if game.is_match_over():
			return true
		game.advance()
	return false


func _play_hand(game: HeartsGame, random: DealRandom) -> void:
	var hand: HeartsRound = game.current_round
	var found: Array[Array] = []
	if hand.phase == HeartsRound.Phase.PASSING:
		game.submit_bot_passes(BOTS)
		hand.submit_pass(LEARNER, game.bot_pass(LEARNER).cards)
		hand.exchange()
	while hand.phase == HeartsRound.Phase.PLAYING:
		var seat: Hearts.Seat = hand.turn
		var decision: PlayDecision = game.bot_play(seat)
		var card: PlayingCard = decision.card
		if seat == LEARNER:
			var seen: SeatObservation = hand.observation(seat)
			if random != null:
				var legal: Array[PlayingCard] = seen.allowed_cards()
				card = legal[random.next_below(legal.size())]
				decision = null
			var verdict: StandoutVerdict = StandoutJudge.judge(seen, card, game.rules.snapshot, 1)
			_plays += 1
			if verdict.declined == StandoutVerdict.Declined.FORCED:
				_forced += 1
			if verdict.objective != StandoutVerdict.Objective.NONE:
				var by_threshold: Array[StandoutVerdict] = []
				for least: int in THRESHOLDS:
					by_threshold.append(StandoutJudge.judge(seen, card, game.rules.snapshot, least))
				found.append(by_threshold)
		game.play(seat, card, decision)
		if hand.is_trick_complete():
			game.settle_trick()
	_hands.append(found)


func _print_table(learner: String, asked: RandomRunRange) -> void:
	print(
		(
			"\nlearner stand-in: %s. %d hands, seeds %d to %d, %d learner plays, %d forced"
			% [
				learner,
				_hands.size(),
				asked.start,
				asked.start + asked.count - 1,
				_plays,
				_forced,
			]
		)
	)
	print(
		(
			"| At least | Standouts | Per hand | Hands with at least one | Hands with two or more"
			+ " | Most in a hand | Duck under | Discard | Under higher | Held back by the moon |"
		)
	)
	print("|---|---|---|---|---|---|---|---|---|---|")
	for row: int in range(THRESHOLDS.size()):
		var least: int = THRESHOLDS[row]
		var total: int = 0
		var with_one: int = 0
		var with_more: int = 0
		var most: int = 0
		var moon: int = 0
		var cases: Array[int] = [0, 0, 0, 0]
		for hand: Array in _hands:
			var in_hand: int = 0
			for entry: Array in hand:
				var verdict: StandoutVerdict = entry[row]
				if verdict.declined == StandoutVerdict.Declined.MOON_OPEN:
					moon += 1
				elif verdict.is_standout:
					in_hand += 1
					cases[verdict.case] += 1
			total += in_hand
			most = maxi(most, in_hand)
			if in_hand >= 1:
				with_one += 1
			if in_hand >= 2:
				with_more += 1
		print(
			(
				"| %d | %d | %.2f | %d (%.0f%%) | %d (%.0f%%) | %d | %d | %d | %d | %d |"
				% [
					least,
					total,
					float(total) / float(_hands.size()),
					with_one,
					100.0 * with_one / _hands.size(),
					with_more,
					100.0 * with_more / _hands.size(),
					most,
					cases[StandoutVerdict.Case.DUCK_UNDER],
					cases[StandoutVerdict.Case.DISCARD_PENALTY],
					cases[StandoutVerdict.Case.UNDER_HIGHER],
					moon,
				]
			)
		)
