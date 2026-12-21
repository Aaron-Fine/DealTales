# SPDX-License-Identifier: MPL-2.0
class_name StandoutJudge
extends RefCounted
## Decides whether one play was particularly good, from exact evidence
## alone. Side-effect free and deterministic.
##
## The judge is given what the acting seat could know when it played: its
## own [SeatObservation], which holds its hand, the open trick, the legal
## cards of the shared rule evaluation and the public course of the hand.
## No other seat's hand is reachable from there, so two deals the seat
## cannot tell apart get the same verdict. Nothing is simulated, sampled or
## guessed, and what happened after the play is never read: a lucky result
## is judged exactly like an unlucky one.
##
## One objective is judged, penalty points in the current trick, in two
## forms. Both need a card that certainly cannot win the trick: an off-suit
## card, or a card of the suit led below the card now winning.
## [br]- Avoided. The trick already holds points and the chosen card takes
## none of them. A legal alternative certainly takes the trick and those
## points with it. Only the points already on the table are counted: what
## the alternative would add itself is left out, so keeping the queen of
## spades off a trick the seat would win is no standout. An alternative is
## a certain winner when the seat plays last, or when no card above it in
## the suit led is in another hand, which is counted from the cards played
## in the open.
## [br]- Shed. The chosen card costs points and lands on another seat. No
## legal card would shed more, and a legal alternative certainly sheds
## fewer: a card worth less that cannot win, a card worth nothing, or a
## certain winner, which keeps its own points.
##
## A verdict needs two legal cards and a certain difference of the
## threshold or more. Point values come from the rules in play, so a queen
## worth nothing is never shed for credit.
##
## The moon. While one seat could still take every penalty card, taking
## points is not plainly bad and giving them away is not plainly good, so
## the judge compares only where a moon is out of reach whichever of the
## two compared cards is played. It is out of reach when the rules have
## none, when two seats have already taken penalty cards, or when one seat
## has and, with the card in question played, this trick certainly holds a
## penalty card and certainly goes to another seat. The trick certainly
## holds one when one lies on the table or the card itself is one: the
## seats still to play are never counted on to add one. The holder
## certainly does not take it when it has played and its card is not the
## one winning, or when it is still to play and no card above the winning
## one is in another hand. Each alternative is tested on its own, so a
## verdict compares the chosen card only with cards that pass. That needs
## the whole public history, so a hand begun mid-way is declined under any
## rules that score a moon.
##
## The seats still to play are taken to be free to play a card that
## neither wins the trick nor costs anything. In a rare endgame they hold
## no such card, and the judge then declines a play it could have
## credited. It never credits one it should have declined.


## [param seen] is the seat's observation before the play and
## [param chosen] the card it then played. [param least] is the smallest
## difference in points that counts. Zero switches the judge off.
static func judge(
	seen: SeatObservation, chosen: PlayingCard, rules: HeartsRulesSnapshot, least: int
) -> StandoutVerdict:
	return _judge(seen, chosen, rules, least).close()


static func _judge(
	seen: SeatObservation, chosen: PlayingCard, rules: HeartsRulesSnapshot, least: int
) -> StandoutVerdict:
	var verdict: StandoutVerdict = StandoutVerdict.new(seen.seat, chosen, least)
	var legal: Array[PlayingCard] = seen.allowed_cards()
	verdict.legal_count = legal.size()
	if least <= 0:
		verdict.declined = StandoutVerdict.Declined.OFF
		return verdict
	if legal.size() < 2 or not legal.has(chosen):
		verdict.declined = StandoutVerdict.Declined.FORCED
		return verdict
	if not seen.has_lead():
		verdict.declined = StandoutVerdict.Declined.ON_LEAD
		return verdict
	var top: TrickPlay = seen.current_winner()
	var plays: Array[TrickPlay] = seen.trick
	verdict.winning = top.card
	verdict.last_to_play = plays.size() == Hearts.SEAT_COUNT - 1
	verdict.chosen_points = rules.penalty_for(chosen)
	var penalty_card_played: bool = chosen.is_penalty_card()
	for play: TrickPlay in plays:
		verdict.table_points += rules.penalty_for(play.card)
		penalty_card_played = penalty_card_played or play.card.is_penalty_card()
	if _beats(chosen, top.card):
		verdict.declined = StandoutVerdict.Declined.RISKS_TRICK
		return verdict
	var memory: CardMemory = CardMemory.from_observation(seen)
	var found: Comparison = _compare(verdict, legal, rules, memory)
	_settle(verdict, found)
	verdict.declined = StandoutVerdict.Declined.NO_WORSE_CHOICE
	if verdict.objective == StandoutVerdict.Objective.NONE:
		if found.unsure:
			verdict.declined = StandoutVerdict.Declined.UNCERTAIN
	elif verdict.points < least:
		verdict.declined = StandoutVerdict.Declined.BELOW_THRESHOLD
	else:
		verdict.declined = _guard_the_moon(verdict, found, seen, rules, memory)
	return verdict


## The same comparison again, over the alternatives with which no moon is
## left. When they reach the threshold the verdict is filled from them
## alone. When they do not, the verdict keeps what was found and the moon
## is why it does not count.
static func _guard_the_moon(
	verdict: StandoutVerdict,
	found: Comparison,
	seen: SeatObservation,
	rules: HeartsRulesSnapshot,
	memory: CardMemory
) -> StandoutVerdict.Declined:
	var safe: Comparison = Comparison.new()
	if _moon_is_out(seen, rules, memory, verdict.chosen):
		safe = found.kept(
			func(card: PlayingCard) -> bool: return _moon_is_out(seen, rules, memory, card)
		)
	var guarded: StandoutVerdict = StandoutVerdict.new(seen.seat, verdict.chosen, verdict.threshold)
	guarded.winning = verdict.winning
	_settle(guarded, safe)
	if guarded.points < verdict.threshold:
		return StandoutVerdict.Declined.MOON_OPEN
	_settle(verdict, safe)
	return StandoutVerdict.Declined.NONE


## The legal cards whose certain outcome is worse than the chosen card's,
## by objective, each with its gap in points.
class Comparison:
	extends RefCounted
	var avoided: Array[PlayingCard] = []
	var avoided_gaps: Array[int] = []
	var shed: Array[PlayingCard] = []
	var shed_gaps: Array[int] = []
	## True when some card was left out because its outcome depends on the
	## seats still to play.
	var unsure: bool = false

	## The same comparison over the cards [param keep] accepts.
	func kept(keep: Callable) -> Comparison:
		var some: Comparison = Comparison.new()
		some.unsure = unsure
		for index: int in range(avoided.size()):
			if keep.call(avoided[index]):
				some.avoided.append(avoided[index])
				some.avoided_gaps.append(avoided_gaps[index])
		for index: int in range(shed.size()):
			if keep.call(shed[index]):
				some.shed.append(shed[index])
				some.shed_gaps.append(shed_gaps[index])
		return some


## Every legal card with a certain outcome worse than the chosen card's.
static func _compare(
	verdict: StandoutVerdict,
	legal: Array[PlayingCard],
	rules: HeartsRulesSnapshot,
	memory: CardMemory
) -> Comparison:
	var chosen: PlayingCard = verdict.chosen
	var found: Comparison = Comparison.new()
	var sheds_most: bool = verdict.chosen_points > 0
	for card: PlayingCard in legal:
		if card == chosen:
			continue
		var worth: int = rules.penalty_for(card)
		sheds_most = sheds_most and worth <= verdict.chosen_points
		var may_win: bool = _beats(card, verdict.winning)
		var wins: bool = may_win and (verdict.last_to_play or _is_top(card, memory))
		if wins:
			found.avoided.append(card)
			found.avoided_gaps.append(verdict.table_points)
		elif may_win:
			found.unsure = true
		# What the card would certainly shed: nothing when it is worth
		# nothing or takes the trick itself, its own worth when it cannot
		# win. A card worth points that may or may not win is left out.
		if worth == 0 or wins:
			found.shed.append(card)
			found.shed_gaps.append(verdict.chosen_points)
		elif not may_win and worth < verdict.chosen_points:
			found.shed.append(card)
			found.shed_gaps.append(verdict.chosen_points - worth)
	if not sheds_most:
		found.shed.clear()
		found.shed_gaps.clear()
	return found


## Fills the verdict with the objective on which the chosen card does
## most against the compared cards, or with no objective when none of
## them is certainly worse.
static func _settle(verdict: StandoutVerdict, found: Comparison) -> void:
	verdict.objective = StandoutVerdict.Objective.NONE
	verdict.case = StandoutVerdict.Case.NONE
	verdict.points = 0
	verdict.alternative = null
	verdict.alternatives = []
	var best_avoided: int = _largest(found.avoided_gaps)
	var best_shed: int = _largest(found.shed_gaps)
	if best_avoided < 0 and best_shed < 0:
		return
	var avoids: bool = (
		best_shed < 0
		or (best_avoided >= 0 and found.avoided_gaps[best_avoided] >= found.shed_gaps[best_shed])
	)
	if avoids:
		verdict.objective = StandoutVerdict.Objective.TRICK_POINTS_AVOIDED
		verdict.case = StandoutVerdict.Case.DUCK_UNDER
		verdict.points = found.avoided_gaps[best_avoided]
		verdict.alternative = found.avoided[best_avoided]
		verdict.alternatives = found.avoided.duplicate()
	else:
		verdict.objective = StandoutVerdict.Objective.PENALTY_POINTS_SHED
		verdict.case = (
			StandoutVerdict.Case.UNDER_HIGHER
			if verdict.chosen.suit == verdict.winning.suit
			else StandoutVerdict.Case.DISCARD_PENALTY
		)
		verdict.points = found.shed_gaps[best_shed]
		verdict.alternative = found.shed[best_shed]
		verdict.alternatives = found.shed.duplicate()


## The index of the largest positive gap, the first among equals, or -1.
static func _largest(gaps: Array[int]) -> int:
	var best: int = -1
	for index: int in range(gaps.size()):
		if gaps[index] > 0 and (best < 0 or gaps[index] > gaps[best]):
			best = index
	return best


## True when [param card] would take the lead of the trick from
## [param winning].
static func _beats(card: PlayingCard, winning: PlayingCard) -> bool:
	return card.suit == winning.suit and card.rank > winning.rank


## True when every card above [param card] in its suit has been played or
## is in the seat's own hand. Never true when cards cannot be counted.
static func _is_top(card: PlayingCard, memory: CardMemory) -> bool:
	if not memory.can_count:
		return false
	for other: PlayingCard in memory.outstanding(card.suit):
		if other.rank > card.rank:
			return false
	return true


## True when no seat can take every penalty card any more once this trick
## is settled with [param card] played by the seat, whatever the seats
## still to play do.
##
## With one seat holding penalty cards so far, that takes two certainties.
## The trick holds a penalty card: one on the table or [param card]
## itself. And its winner is not that holder. A holder that has played,
## the seat itself included, does not win unless its card is the one
## winning now. A holder still to play wins only with a card of the suit
## led above the one winning now, so it cannot when no such card is in
## another hand.
static func _moon_is_out(
	seen: SeatObservation, rules: HeartsRulesSnapshot, memory: CardMemory, card: PlayingCard
) -> bool:
	if rules.policies.moon == HeartsPolicies.Moon.UNSET:
		return true
	var knowledge: HandKnowledge = seen.knowledge
	if knowledge == null or not knowledge.is_complete_history:
		return false
	var holders: Array[Hearts.Seat] = []
	for trick: TrickResult in knowledge.tricks:
		if not trick.penalty_cards.is_empty() and not holders.has(trick.winner):
			holders.append(trick.winner)
	if holders.size() != 1:
		return holders.size() >= 2
	return _goes_to_another(seen, memory, card, holders[0])


## True when the trick, with [param card] played by the seat, certainly
## holds a penalty card and certainly is not taken by [param holder].
static func _goes_to_another(
	seen: SeatObservation, memory: CardMemory, card: PlayingCard, holder: Hearts.Seat
) -> bool:
	var top: TrickPlay = seen.current_winner()
	var best: PlayingCard = top.card
	var best_seat: Hearts.Seat = top.seat
	var holds_penalty: bool = card.is_penalty_card()
	var holder_played: bool = holder == seen.seat
	for play: TrickPlay in seen.trick:
		holds_penalty = holds_penalty or play.card.is_penalty_card()
		holder_played = holder_played or play.seat == holder
	if _beats(card, best):
		best = card
		best_seat = seen.seat
	if not holds_penalty:
		return false
	if holder_played:
		return best_seat != holder
	return _is_top(best, memory)
