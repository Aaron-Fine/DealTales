# SPDX-License-Identifier: MPL-2.0
extends SceneTree
## One row per deal. The all-B game supplies all four counterfactuals.

enum Tactic {
	NONE,
	LOW_HEARTS,
	GUARDS,
	OPENING_CLUB,
	COSTLY_WIN,
	SINGLETON,
	HIGH_DISCARD,
	LATE_EXIT,
	PASS_MEMORY
}

const PROFILES: Dictionary[String, StrategyProfile.Kind] = {
	"casual": StrategyProfile.Kind.CASUAL,
	"positional": StrategyProfile.Kind.POSITIONAL,
	"card_tracking": StrategyProfile.Kind.CARD_TRACKING,
	"strategist": StrategyProfile.Kind.STRATEGIST,
	"old_positional": StrategyProfile.Kind.POSITIONAL,
	"old_card_tracking": StrategyProfile.Kind.CARD_TRACKING,
}

var _omitted: Tactic = Tactic.NONE
var _rules: HeartsRules = HeartsRules.new(HeartsSetup.snapshot_of(HeartsSettings.default_ruleset()))
var _players: Array[HeartsStrategy] = []
# A deterministic challenger that agrees with every baseline action
# produces exactly the baseline score. Replay only seats that diverge.
var _changed: Array[Hearts.Seat] = []
var _trace_plays: bool = false
var _names: PackedStringArray = []


# SplitMix64 with logical shifts expressed using signed 64-bit integers.
static func _seed(index: int) -> int:
	var z: int = index - 7046029254386353131
	z = (z ^ ((z >> 30) & 0x3ffffffff)) * -4658895280553007687
	z = (z ^ ((z >> 27) & 0x1fffffffff)) * -7723592293110705685
	z ^= (z >> 31) & 0x1ffffffff
	return clampi(z & 0x7fffffff, 1, DealRandom.MODULUS - 1)


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args == PackedStringArray(["check-deals"]):
		quit(0 if _check_deals() else 1)
		return
	_trace_plays = args.has("trace")
	_names = args.slice(0, 2)
	var key: String = args[2].to_upper()
	if not Tactic.has(key) or (key != "NONE" and _names[0] not in ["positional", "card_tracking"]):
		printerr("Invalid omission for A: ", key)
		quit(1)
		return
	_omitted = Tactic.keys().find(key) as Tactic
	for name: String in _names:
		if not PROFILES.has(name):
			printerr("Unknown strategy ", name)
			quit(1)
			return
		var kind: StrategyProfile.Kind = PROFILES[name]
		var omitted: Tactic = _omission(_players.size())
		if name.begins_with("old_") or omitted != Tactic.NONE:
			_players.append(
				HeartsStrategy.new(
					_variant_rules(
						kind == StrategyProfile.Kind.CARD_TRACKING,
						omitted,
						name.begins_with("old_")
					)
				)
			)
		else:
			_players.append(StrategyProfile.strategy(kind))
	for index: int in range(args[3].to_int(), args[4].to_int()):
		var deal: HeartsDeal = _deal(index)
		_changed.clear()
		var baseline: HandScore = _play(deal, -1)
		# Paired columns for points, declared attempts (no shooter profile yet),
		# successful moons and moons by an opponent.
		var row: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
		for seat: Hearts.Seat in Hearts.seats():
			_record(row, 0, seat, _play(deal, seat) if seat in _changed else baseline)
			_record(row, 1, seat, baseline)
		print("DEAL ", JSON.stringify(row))
	quit()


func _record(row: Array[int], side: int, seat: Hearts.Seat, score: HandScore) -> void:
	row[side] += score.points_for(seat)
	if score.has_shooter:
		row[side + (4 if score.shooter == seat else 6)] += 1


func _omission(side: int) -> Tactic:
	return _omitted if side == 0 else Tactic.NONE


func _pass(side: int, seen: SeatObservation) -> PassDecision:
	var count: int = _rules.snapshot.policies.pass_count
	var old: bool = _names[side].begins_with("old_")
	var omitted: Tactic = _omission(side)
	if omitted == Tactic.GUARDS:
		if PROFILES[_names[side]] == StrategyProfile.Kind.POSITIONAL:
			return PositionalPass.choose(seen, count)
		return PositionalPass.choose_by_length(seen, count)
	if old or omitted == Tactic.LOW_HEARTS:
		return _old_hearts_pass(
			seen, count, old or PROFILES[_names[side]] == StrategyProfile.Kind.POSITIONAL
		)
	return StrategyProfile.choose_pass(PROFILES[_names[side]], seen, count)


func _play(deal: HeartsDeal, challenger: int) -> HandScore:
	var hand: HeartsRound = HeartsRound.from_deal(_rules, deal)
	if hand.phase == HeartsRound.Phase.PASSING:
		for seat: Hearts.Seat in Hearts.seats():
			var side: int = 0 if seat == challenger else 1
			var passing: SeatObservation = hand.observation(seat)
			var choice: PassDecision = _pass(side, passing)
			if challenger == -1 and choice.cards != _pass(0, passing).cards:
				_changed.append(seat)
			if not hand.submit_pass(seat, choice.cards).allowed:
				push_error("Illegal pass")
				return null
		hand.exchange()
	while hand.phase == HeartsRound.Phase.PLAYING:
		var seat: Hearts.Seat = hand.turn
		var side: int = 0 if seat == challenger else 1
		var seen: SeatObservation = hand.observation(seat)

		var chosen: PlayingCard = _choose(side, seen)
		if _trace_plays:
			print(seat, chosen.id)
		if challenger == -1 and seat not in _changed and chosen != _choose(0, seen):
			_changed.append(seat)
		if not hand.play(seat, chosen).allowed:
			push_error("Illegal play")
			return null
		if hand.is_trick_complete():
			hand.capture()
	return hand.score


# Only the arena can restore pre-correction behavior.
class OldSafeWin:
	extends LastSeatSafeRule

	func _has_exit(_seen: SeatObservation, _spent: PlayingCard) -> bool:
		return true


class OldDiscard:
	extends VoidByDiscardRule

	func _eligible(card: PlayingCard) -> bool:
		return not card.is_penalty_card()


static func _variant_rules(tracking: bool, omitted: Tactic, old: bool) -> Array[StrategyRule]:
	var ordered: Array[StrategyRule] = [ForcedPlayRule.new(), DiscardQueenRule.new()]
	if tracking:
		ordered.append(ShedHighSpadeRule.new())
	ordered.append(
		OldDiscard.new() if old or omitted == Tactic.HIGH_DISCARD else VoidByDiscardRule.new()
	)
	ordered.append_array([DiscardHeartRule.new(), DiscardHighRule.new(), UnloadQueenRule.new()])
	if not old and omitted != Tactic.OPENING_CLUB:
		ordered.append(StrategyProfile.OpeningClub.new())
	if not old and omitted != Tactic.COSTLY_WIN:
		ordered.append(StrategyProfile.CostlyWin.new())
	ordered.append(
		OldSafeWin.new() if old or omitted == Tactic.LATE_EXIT else LastSeatSafeRule.new()
	)
	ordered.append_array([PreserveLowRule.new(), DuckRule.new()])
	var leads: Array[StrategyRule] = StrategyProfile.lead_rules(tracking)
	if old or omitted == Tactic.SINGLETON:
		ordered.append_array(leads)
	else:
		ordered.append(StrategyProfile.AvoidHighSpade.new(HeartsStrategy.new(leads)))
	return ordered


static func _old_hearts_pass(
	observation: SeatObservation, count: int, old_guards: bool
) -> PassDecision:
	var hand: Array[PlayingCard] = observation.hand
	var spades: int = observation.count_in_suit(PlayingCard.Suit.SPADES)
	var high: Array[PlayingCard] = PositionalPass.high_spades(hand)
	var guarded: bool = spades - high.size() >= 3 if not old_guards else spades >= 4
	var chosen: Array[PlayingCard] = []
	if not guarded:
		high.reverse()
		chosen = high.slice(0, count)
	var short: Array[PlayingCard] = PositionalPass.short_suit(hand, count - chosen.size())
	short.reverse()
	chosen.append_array(short)
	var rest: Array[PlayingCard] = []
	for card: PlayingCard in hand:
		var kept_back: bool = (
			card.suit == PlayingCard.Suit.SPADES if not old_guards else guarded and high.has(card)
		)
		if not chosen.has(card) and not kept_back:
			rest.append(card)
	rest.sort_custom(_old_order)
	chosen.append_array(rest.slice(0, count - chosen.size()))
	# In a spade-heavy hand a legal pass can require some protected cards.
	if chosen.size() < count:
		for card: PlayingCard in high:
			if chosen.size() < count and not chosen.has(card) and not card.is_queen_of_spades():
				chosen.append(card)
		hand.reverse()
		for card: PlayingCard in hand:
			if chosen.size() < count and not chosen.has(card) and not card.is_queen_of_spades():
				chosen.append(card)
	return PassDecision.new(observation.seat, chosen, Hearts.StrategyReason.PASS_DANGER)


static func _old_order(left: PlayingCard, right: PlayingCard) -> bool:
	if PassStrategy.danger(left) != PassStrategy.danger(right):
		return PassStrategy.danger(left) > PassStrategy.danger(right)
	return left.suit < right.suit


# Trial only. Spend a high spade in third seat once the known queen
# holder has played. The fourth seat may still add a heart.
func _choose(side: int, seen: SeatObservation) -> PlayingCard:
	var plan: PlayingCard = _players[side].choose(seen).card
	if side != 0 or _omitted != Tactic.PASS_MEMORY:
		return plan
	if seen.led_suit() != PlayingCard.Suit.SPADES or seen.trick.size() != 2:
		return plan
	var queen: PlayingCard = PlayingCard.from_id(&"QS")
	if not seen.knowledge.passed.has(queen):
		return plan
	var memory: CardMemory = CardMemory.from_observation(seen)
	for play: TrickPlay in seen.trick:
		if play.card.is_penalty_card():
			return plan
	for play: TrickPlay in seen.trick:
		if (
			memory.queen_is_out()
			and play.seat == Hearts.pass_target(seen.seat, seen.knowledge.pass_direction)
		):
			for card: PlayingCard in seen.allowed_cards():
				if card.suit == queen.suit and card.rank > queen.rank:
					return card
	return plan


static func _deal(index: int) -> HeartsDeal:
	return HeartsDeal.from_random(&"arena", 1 + index % 4, DealRandom.from_seed(_seed(index)).state)


static func _check_deals() -> bool:
	const COUNT: int = 2000
	var shared: Dictionary[int, int] = {1: 0, 4: 0, 13: 0, 52: 0}
	var classes: PackedInt32Array = []
	classes.resize(16)
	var history: Array[PackedInt32Array] = []
	var deck: Array[PlayingCard] = PlayingCard.deck()
	for index: int in range(COUNT):
		var deal: HeartsDeal = _deal(index)
		var direction: int = deal.hand_number - 1
		if direction != index % 4:
			return false
		# The last shuffled card is the first Fisher-Yates draw.
		var last: PlayingCard = DealRandom.from_state(deal.random_before).shuffled_deck().back()
		classes[direction * 4 + deck.find(last) % 4] += 1
		var owners: PackedInt32Array = []
		owners.resize(deck.size())
		for seat: Hearts.Seat in Hearts.seats():
			for card: PlayingCard in deal.hand(seat):
				owners[deck.find(card)] = seat
		for lag: int in shared:
			if index >= lag:
				for card_index: int in range(deck.size()):
					if owners[card_index] == history[index - lag][card_index]:
						shared[lag] += 1
		history.append(owners)
	# Pearson independence statistic, nine degrees of freedom (p = .001).
	var chi: float = 0.0
	for column: int in range(4):
		var total: int = 0
		for row: int in range(4):
			total += classes[row * 4 + column]
		if total == 0:
			return false
		var expected: float = total / 4.0
		for row: int in range(4):
			chi += pow(classes[row * 4 + column] - expected, 2) / expected
	print("Last card by direction ", classes, " chi-square ", chi)
	var valid: bool = chi < 27.88
	for lag: int in shared:
		var mean: float = float(shared[lag]) / (COUNT - lag)
		print("Lag ", lag, " shared owners ", mean)
		valid = valid and absf(mean - 13.0) < 0.35
	return valid
