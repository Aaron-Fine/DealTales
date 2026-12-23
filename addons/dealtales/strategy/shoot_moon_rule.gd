# SPDX-License-Identifier: MPL-2.0
class_name ShootMoonRule
extends StrategyRule

enum Lead { PENALTY, PLAIN, TOP_HEART, SIDE_WINNER, LONG_WINNER }

var _normal: HeartsStrategy


func _init(normal: HeartsStrategy) -> void:
	_normal = normal


func decide(seen: SeatObservation) -> PlayDecision:
	var plan: MoonPlan = MoonPlan.evaluate(seen)
	if plan.abandoned_now:
		var fallback: PlayingCard = _normal.choose(seen).card
		return PlayDecision.new(seen.seat, fallback, Hearts.StrategyReason.ABANDON_MOON, [fallback])
	if not plan.trying:
		return null
	var card: PlayingCard = _control(seen, plan)
	return PlayDecision.new(seen.seat, card, Hearts.StrategyReason.KEEP_CONTROL, [card])


func _control(seen: SeatObservation, plan: MoonPlan) -> PlayingCard:
	var legal: Array[PlayingCard] = seen.allowed_cards()
	var safe: Array[PlayingCard] = []
	for card: PlayingCard in legal:
		if not card.is_penalty_card():
			safe.append(card)
	if seen.has_lead():
		var high: PlayingCard = highest(legal)
		if not seen.is_void_in_led_suit() and high.rank > seen.current_winner().card.rank:
			return high
		return lowest(safe if not safe.is_empty() else legal)
	var memory: CardMemory = CardMemory.from_observation(seen)
	var best: PlayingCard = legal[0]
	var priority: Lead = _lead(best, memory, plan)
	for card: PlayingCard in legal:
		var option: Lead = _lead(card, memory, plan)
		if option > priority or (option == priority and card.rank > best.rank):
			best = card
			priority = option
	return best


func _lead(card: PlayingCard, memory: CardMemory, plan: MoonPlan) -> Lead:
	for other: PlayingCard in memory.outstanding(card.suit):
		if other.rank > card.rank:
			return Lead.PENALTY if card.is_penalty_card() else Lead.PLAIN
	if card.is_heart():
		return Lead.TOP_HEART
	return Lead.LONG_WINNER if card.suit == plan.long_suit else Lead.SIDE_WINNER
