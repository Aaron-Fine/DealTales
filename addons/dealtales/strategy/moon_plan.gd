# SPDX-License-Identifier: MPL-2.0
class_name MoonPlan
extends RefCounted
## Judge the original holding. Only settled penalties can cancel the plan.

const PASS_CONTROLS: int = 6
const PASS_MARGIN: int = 1
const LONG_PAIR: int = 6
const LONG_GAP: int = 7
const GUARDS: int = 3
const HEART_LIMIT: int = 1
const SIDE_LIMIT: int = 1
const BEHIND: int = 20
# Bit zero is the ace, followed by king, queen and jack.
const ACE: int = 1
const KING: int = 2
const QUEEN: int = 4
const JACK: int = 8
const PAIR: int = ACE | KING
const GAP: int = ACE | QUEEN | JACK
const HEARTS: PlayingCard.Suit = PlayingCard.Suit.HEARTS

var losers: Array[int] = [0, 0, 0, 0]
var refusal: String = ""
var abandoned_now: bool = false
var trying: bool:
	get:
		return refusal.is_empty()
var long_suit: int = -1
var _side: int = 0
var _limit: int = SIDE_LIMIT


static func evaluate(seen: SeatObservation) -> MoonPlan:
	var plan: MoonPlan = MoonPlan.new()
	var original: Array[PlayingCard] = seen.hand
	var lost: bool = false
	if seen.knowledge != null and not seen.knowledge.is_passing:
		for trick: TrickResult in seen.knowledge.tricks:
			for play: TrickPlay in trick.plays:
				if play.seat == seen.seat:
					original.append(play.card)
			plan.abandoned_now = (
				not lost and trick.winner != seen.seat and not trick.penalty_cards.is_empty()
			)
			lost = lost or plan.abandoned_now
	plan._judge(original, seen)
	plan.abandoned_now = plan.abandoned_now and plan.trying
	if lost:
		plan.refusal = "captured"
	return plan


func _judge(cards: Array[PlayingCard], seen: SeatObservation) -> void:
	var lengths: Array[int] = [0, 0, 0, 0]
	var tops: Array[int] = [0, 0, 0, 0]
	for card: PlayingCard in cards:
		lengths[card.suit] += 1
		tops[card.suit] |= 1 << (PlayingCard.Rank.ACE - card.rank)
	for suit: PlayingCard.Suit in PlayingCard.all_suits():
		var run: int = 0
		while run < 3 and tops[suit] & (1 << run):
			run += 1
		losers[suit] = mini(3, lengths[suit]) - run
		if suit != HEARTS:
			_side += losers[suit]
		if (
			(lengths[suit] >= LONG_PAIR and run >= 2)
			or (lengths[suit] >= LONG_GAP and (tops[suit] & GAP) == GAP)
		):
			long_suit = suit
	var spades: int = tops[PlayingCard.Suit.SPADES]
	var covered: bool = (
		(spades & PAIR) == PAIR
		or (spades & QUEEN and (spades & PAIR or lengths[PlayingCard.Suit.SPADES] > GUARDS))
	)
	var scores: Array[int] = seen.totals
	var low: int = scores[seen.seat]
	for score: int in scores:
		low = mini(score, low)
	if scores[seen.seat] - low >= BEHIND:
		_limit += 1
	if (
		cards.size() != HeartsDeal.HAND_SIZE
		or (seen.knowledge != null and not seen.knowledge.is_complete_history)
	):
		refusal = "incomplete"
	elif not _worthwhile(seen, scores):
		refusal = "score"
	elif long_suit < 0:
		refusal = "length"
	elif (tops[HEARTS] & ACE) == 0:
		refusal = "ace"
	elif not covered:
		refusal = "queen"
	elif losers[HEARTS] > HEART_LIMIT:
		refusal = "hearts"
	elif _side > _limit:
		refusal = "side"


func _worthwhile(seen: SeatObservation, scores: Array[int]) -> bool:
	if seen.rule_snapshot == null:
		return false
	var value: int = seen.rule_snapshot.hand_total()
	var moon: HeartsPolicies.Moon = seen.rule_snapshot.policies.moon
	if value <= 0 or moon == HeartsPolicies.Moon.UNSET:
		return false
	if moon == HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER:
		scores[seen.seat] -= value
	else:
		for seat: Hearts.Seat in Hearts.seats():
			if seat != seen.seat:
				scores[seat] += value
	var ends: bool = seen.hands_remaining == 1 or (seen.target > 0 and scores.max() >= seen.target)
	return not ends or scores[seen.seat] == scores.min()


## Keep the long suit intact when possible. Allow one extra loser only
## if a possible incoming set actually repairs the proposed pass.
func exchange(seen: SeatObservation, count: int) -> PassDecision:
	if refusal not in ["", "side", "hearts"] or count <= 0:
		return null
	if maxi(0, _side - _limit) + maxi(0, losers[HEARTS] - HEART_LIMIT) > PASS_MARGIN:
		return null
	var held: Array[PlayingCard] = seen.hand
	var controls: int = 0
	var give: Array[PlayingCard] = []
	for card: PlayingCard in held:
		controls += int(card.rank >= PlayingCard.Rank.KING)
		if card.rank < PlayingCard.Rank.JACK:
			give.append(card)
	if controls < PASS_CONTROLS or give.size() < count:
		return null
	give.sort_custom(_pass_before)
	give.resize(count)
	var kept: Array[PlayingCard] = held.duplicate()
	for card: PlayingCard in give:
		kept.erase(card)
	if _reachable(held, kept, count, 0, seen):
		return PassDecision.new(seen.seat, give, Hearts.StrategyReason.TRY_MOON)
	return null


func _pass_before(a: PlayingCard, b: PlayingCard) -> bool:
	if (a.suit == long_suit) != (b.suit == long_suit):
		return b.suit == long_suit
	if (losers[a.suit] == 0) != (losers[b.suit] == 0):
		return losers[b.suit] == 0
	return PlayingCard.sorts_before(a, b)


# Only the suit counts of incoming cards matter for feasibility. For each
# distribution, the highest missing ranks give its best possible controls.
func _reachable(
	held: Array[PlayingCard], kept: Array[PlayingCard], left: int, first: int, seen: SeatObservation
) -> bool:
	if left == 0:
		var plan: MoonPlan = MoonPlan.new()
		plan._judge(kept, seen)
		return plan.trying
	for suit: PlayingCard.Suit in PlayingCard.all_suits():
		if suit < first:
			continue
		for rank: int in range(PlayingCard.Rank.ACE, PlayingCard.Rank.TWO - 1, -1):
			var card: PlayingCard = PlayingCard.of(suit, rank as PlayingCard.Rank)
			if card not in held and card not in kept:
				kept.append(card)
				if _reachable(held, kept, left - 1, suit, seen):
					return true
				kept.pop_back()
				break
	return false
