# SPDX-License-Identifier: MPL-2.0
extends "res://tools/strategy_arena.gd"
## -- hands|matches|shooter|passing|defenders|control|previous start end [comma-separated omissions]
## One strategist against trackers. In shooter trials the next seat attacks.

var _opponent: HeartsStrategy = StrategyProfile.strategy(StrategyProfile.Kind.CARD_TRACKING)
var _candidate: HeartsStrategy
var _mode: String
var _scores: Array[int] = [0, 0, 0, 0]
var _attempt: int = -1
var _only_attack_differs: bool = false
var _play_attack: bool = true
var _old: HeartsStrategy
var _pass_attack: bool = true
var _attempts: int = 0
var _wins: int = 0
var _passes: int = 0
var _different: Array[int] = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if (
		args.size() < 3
		or (
			args[0]
			not in ["hands", "matches", "shooter", "passing", "defenders", "control", "previous"]
		)
		or args[2].to_int() <= args[1].to_int()
	):
		printerr(
			"Expected hands|matches|shooter|passing|defenders|control|previous start end [omissions]"
		)
		quit(1)
		return
	_mode = args[0]
	var rules: Array[StrategyRule] = StrategyProfile.strategist_rules()
	var old: Array[StrategyRule] = StrategyProfile.strategist_rules()
	for rule: StrategyRule in old:
		if rule is ShootMoonRule:
			old.erase(rule)
			break
	_old = HeartsStrategy.new(old)
	if _mode == "previous":
		_opponent = _old
		_only_attack_differs = true
	elif _mode in ["defenders", "passing"]:
		_opponent = StrategyProfile.strategy(StrategyProfile.Kind.STRATEGIST)
	if args.size() > 3 and args[3] != "shipped":
		for name: String in args[3].split(",", false):
			if name == "shoot_moon":
				_play_attack = false
			if name == "pass":
				_pass_attack = false
				continue
			if name != "shoot_moon":
				_only_attack_differs = false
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
	# An abandonment must use the same ablated defence as later decisions.
	if _play_attack:
		var fallback: Array[StrategyRule] = rules.duplicate()
		fallback.remove_at(1)
		rules[1] = ShootMoonRule.new(HeartsStrategy.new(fallback))
	_candidate = HeartsStrategy.new(rules)
	for index: int in range(args[1].to_int(), args[2].to_int()):
		_attempts = 0
		_wins = 0
		_passes = 0
		var result: float = 0
		var baseline: float = 0
		if _mode in ["hands", "previous"]:
			var deal: HeartsDeal = _deal(index)
			_different.clear()
			var reference: HandScore = _run_hand(deal, -1)
			for seat: Hearts.Seat in Hearts.seats():
				if reference == null:
					break
				baseline += reference.points_for(seat)
				result += (_run_hand(deal, seat) if seat in _different else reference).points_for(
					seat
				)
		elif _mode in ["passing", "defenders", "control"]:
			var seat: Hearts.Seat = index % 4 as Hearts.Seat
			var deal: HeartsDeal = _strong(index, seat)
			result = _run_hand(deal, seat).points_for(seat)
			baseline = _run_hand(deal, seat, true).points_for(seat)
		elif _mode == "matches":
			# Rotate across independent starts. Use the same seat in both arms.
			result = _match_share(index, index % 4 as Hearts.Seat)
		else:
			var seat: Hearts.Seat = index % 4 as Hearts.Seat
			_attempt = Hearts.next_seat(seat)
			var score: HandScore = _run_hand(_attack_deal(index), seat)
			result = int(score.has_shooter and score.shooter == _attempt)
		if _mode == "previous":
			result -= baseline
			baseline = 0
		print("ROW ", index, " ", result, " ", baseline, " ", _attempts, " ", _wins, " ", _passes)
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


func _run_hand(deal: HeartsDeal, challenger: int, reference: bool = false) -> HandScore:
	var hand: HeartsRound = HeartsRound.from_deal(_rules, deal)
	if _mode == "matches":
		hand.set_match(_scores, MatchLength.to_target(), deal.hand_number - 1)
	if hand.phase == HeartsRound.Phase.PASSING:
		for seat: Hearts.Seat in Hearts.seats():
			var seen: SeatObservation = hand.observation(seat)
			var count: int = _rules.snapshot.policies.pass_count
			var cards: Array[PlayingCard] = PositionalPass.choose(seen, count).cards
			if challenger != seat and _mode in ["defenders", "passing"]:
				cards = (
					StrategyProfile.choose_pass(StrategyProfile.Kind.STRATEGIST, seen, count).cards
				)
			elif not reference and _pass_attack and (challenger == -1 or challenger == seat):
				var give: PassDecision = StrategyProfile.choose_pass(
					StrategyProfile.Kind.STRATEGIST, seen, count
				)
				if give.reason == Hearts.StrategyReason.TRY_MOON:
					if challenger == -1:
						_different.append(seat)
					else:
						_passes += 1
						cards = give.cards
			var accepted: bool = hand.submit_pass(seat, cards).allowed
			assert(accepted)
		hand.exchange()
	var trying: bool = false
	for seat: Hearts.Seat in Hearts.seats():
		if challenger == -1 and MoonPlan.evaluate(hand.observation(seat)).trying:
			_different.append(seat)
		if seat == challenger:
			trying = (
				not reference and _play_attack and MoonPlan.evaluate(hand.observation(seat)).trying
			)
			_attempts += int(trying)
	# Against Task 7, identical passes and no eligible shooter prove zero
	# difference for the entire deal, even before the opening lead.
	if _only_attack_differs and challenger == -1 and _different.is_empty():
		return null
	while hand.phase == HeartsRound.Phase.PLAYING:
		var seat: Hearts.Seat = hand.turn
		var seen: SeatObservation = hand.observation(seat)
		var card: PlayingCard
		if seat == _attempt:
			card = _shoot(seen)
		elif seat == challenger:
			card = (_old if reference else _candidate).choose(seen).card
		else:
			card = _opponent.choose(seen).card
			if (
				not _only_attack_differs
				and challenger == -1
				and seat not in _different
				and card != _candidate.choose(seen).card
			):
				_different.append(seat)
		var accepted: bool = hand.play(seat, card).allowed
		assert(accepted)
		if hand.is_trick_complete():
			hand.capture()
	if trying and hand.score.has_shooter and hand.score.shooter == challenger:
		_wins += 1
	return hand.score


func _strong(index: int, seat: Hearts.Seat) -> HeartsDeal:
	var piles: Array[PackedStringArray] = [[], [], [], []]
	var core: PackedStringArray = ["AC", "KC", "QC", "AH", "KH", "AS", "KS", "AD"]
	var deck: Array[PlayingCard] = DealRandom.from_seed(_seed(index)).shuffled_deck()
	for card: PlayingCard in deck:
		if card.id in core:
			continue
		if card.suit == PlayingCard.Suit.CLUBS and core.size() < 11:
			core.append(card.id)
	for card: PlayingCard in deck:
		if card.id not in core and card.suit in [PlayingCard.Suit.SPADES, PlayingCard.Suit.HEARTS]:
			core.append(card.id)
			if core.size() == HeartsDeal.HAND_SIZE:
				break
	piles[seat] = core
	var next: int = 0
	for card: PlayingCard in deck:
		if card.id in core:
			continue
		while piles[next].size() == HeartsDeal.HAND_SIZE:
			next += 1
		piles[next].append(card.id)
	return HeartsDeal.from_ids(&"control", 1 + index % 3 if _mode == "passing" else 4, piles)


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
