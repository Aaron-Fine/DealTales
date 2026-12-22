# SPDX-License-Identifier: MPL-2.0
extends "res://tools/strategy_arena.gd"
## -- hands|matches|shooter start end [comma-separated omissions]
## One strategist against trackers. In shooter trials the next seat attacks.

var _tracker: HeartsStrategy = StrategyProfile.strategy(StrategyProfile.Kind.CARD_TRACKING)
var _candidate: HeartsStrategy
var _mode: String
var _scores: Array[int] = [0, 0, 0, 0]
var _attempt: int = -1
var _different: Array[int] = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if (
		args.size() < 3
		or args[0] not in ["hands", "matches", "shooter"]
		or args[2].to_int() <= args[1].to_int()
	):
		printerr("Expected hands|matches|shooter start end [omissions]")
		quit(1)
		return
	_mode = args[0]
	var rules: Array[StrategyRule] = StrategyProfile.strategist_rules()
	if args.size() > 3 and args[3] != "shipped":
		for name: String in args[3].split(",", false):
			var removed: bool = false
			for rule: StrategyRule in rules:
				var script: Script = rule.get_script()
				if script.resource_path.ends_with("/" + name + "_rule.gd"):
					rules.erase(rule)
					removed = true
					break
			if not removed:
				printerr("Unknown omission ", name)
				quit(1)
				return
	_candidate = HeartsStrategy.new(rules)
	for index: int in range(args[1].to_int(), args[2].to_int()):
		var result: float = 0
		var baseline: float = 0
		if _mode == "hands":
			var deal: HeartsDeal = _deal(index)
			_different.clear()
			var reference: HandScore = _run_hand(deal, -1)
			for seat: Hearts.Seat in Hearts.seats():
				baseline += reference.points_for(seat)
				result += (_run_hand(deal, seat) if seat in _different else reference).points_for(
					seat
				)
		elif _mode == "matches":
			# Rotate across independent starts. Use the same seat in both arms.
			result = _match_share(index, index % 4 as Hearts.Seat)
		else:
			var seat: Hearts.Seat = index % 4 as Hearts.Seat
			_attempt = Hearts.next_seat(seat)
			var score: HandScore = _run_hand(_attack_deal(index), seat)
			result = int(score.has_shooter and score.shooter == _attempt)
		print("ROW ", index, " ", result, " ", baseline)
	quit()


func _match_share(index: int, challenger: Hearts.Seat) -> float:
	_scores.fill(0)
	var state: int = DealRandom.from_seed(_seed(index)).state
	var number: int = 1
	while _scores.max() < _rules.snapshot.policies.target_score:
		var deal: HeartsDeal = HeartsDeal.from_random(&"arena", number, state)
		var score: HandScore = _run_hand(deal, challenger)
		for seat: Hearts.Seat in Hearts.seats():
			_scores[seat] += score.points_for(seat)
		state = deal.random_after
		number += 1
	return 1.0 / _scores.count(_scores.min()) if _scores[challenger] == _scores.min() else 0.0


func _run_hand(deal: HeartsDeal, challenger: int) -> HandScore:
	var hand: HeartsRound = HeartsRound.from_deal(_rules, deal)
	if _mode == "matches":
		hand.set_match(_scores, MatchLength.to_target(), deal.hand_number - 1)
	if hand.phase == HeartsRound.Phase.PASSING:
		for seat: Hearts.Seat in Hearts.seats():
			var cards: Array[PlayingCard] = (
				PositionalPass
				. choose(hand.observation(seat), _rules.snapshot.policies.pass_count)
				. cards
			)
			var accepted: bool = hand.submit_pass(seat, cards).allowed
			assert(accepted)
		hand.exchange()
	while hand.phase == HeartsRound.Phase.PLAYING:
		var seat: Hearts.Seat = hand.turn
		var seen: SeatObservation = hand.observation(seat)
		var card: PlayingCard
		if seat == _attempt:
			card = _shoot(seen)
		elif seat == challenger:
			card = _candidate.choose(seen).card
		else:
			card = _tracker.choose(seen).card
			if challenger == -1 and seat not in _different and card != _candidate.choose(seen).card:
				_different.append(seat)
		var accepted: bool = hand.play(seat, card).allowed
		assert(accepted)
		if hand.is_trick_complete():
			hand.capture()
	return hand.score


func _attack_deal(index: int) -> HeartsDeal:
	var piles: Array[PackedStringArray] = [[], [], [], []]
	piles[_attempt] = PackedStringArray(["AH", "KH", "QH", "AS", "KS", "AC", "AD"])
	var next: int = 0
	for card: PlayingCard in DealRandom.from_seed(_seed(index)).shuffled_deck():
		if card.id in piles[_attempt]:
			continue
		while piles[next].size() == HeartsDeal.HAND_SIZE:
			next = (next + 1) % 4
		piles[next].append(card.id)
		next = (next + 1) % 4
	return HeartsDeal.from_ids(&"attempt", 4, piles)


func _shoot(seen: SeatObservation) -> PlayingCard:
	var legal: Array[PlayingCard] = seen.allowed_cards()
	if seen.is_void_in_led_suit():
		return StrategyRule.lowest(legal)
	if not seen.has_lead():
		for card: PlayingCard in legal:
			if card.is_heart():
				var high: PlayingCard = card
				for heart: PlayingCard in legal:
					if heart.is_heart() and heart.rank > high.rank:
						high = heart
				return high
	return StrategyRule.highest(legal)
