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
## the judge declines. A moon is out of reach when the rules have none, when
## two seats have already taken penalty cards, or when one other seat has
## and this trick's penalty cards certainly go to a third. That needs the
## whole public history, so a hand begun mid-way is declined under any
## rules that score a moon.


## [param seen] is the seat's observation before the play and
## [param chosen] the card it then played. [param least] is the smallest
## difference in points that counts. Zero switches the judge off.
static func judge(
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
	var unsure: bool = _compare(verdict, seen, legal, rules)
	if verdict.objective == StandoutVerdict.Objective.NONE:
		verdict.declined = (
			StandoutVerdict.Declined.UNCERTAIN
			if unsure
			else StandoutVerdict.Declined.NO_WORSE_CHOICE
		)
	elif verdict.points < least:
		verdict.declined = StandoutVerdict.Declined.BELOW_THRESHOLD
	elif not _moon_is_out(seen, rules, top.seat, verdict.last_to_play and penalty_card_played):
		verdict.declined = StandoutVerdict.Declined.MOON_OPEN
	else:
		verdict.declined = StandoutVerdict.Declined.NONE
	return verdict


## Fills the verdict with the objective on which the chosen card does
## most. Returns true when some alternative was left out because its
## outcome depends on the seats still to play.
static func _compare(
	verdict: StandoutVerdict,
	seen: SeatObservation,
	legal: Array[PlayingCard],
	rules: HeartsRulesSnapshot
) -> bool:
	var chosen: PlayingCard = verdict.chosen
	var memory: CardMemory = CardMemory.from_observation(seen)
	var avoided: Array[PlayingCard] = []
	var avoided_gaps: Array[int] = []
	var shed: Array[PlayingCard] = []
	var shed_gaps: Array[int] = []
	var sheds_most: bool = verdict.chosen_points > 0
	var unsure: bool = false
	for card: PlayingCard in legal:
		if card == chosen:
			continue
		var worth: int = rules.penalty_for(card)
		sheds_most = sheds_most and worth <= verdict.chosen_points
		var may_win: bool = _beats(card, verdict.winning)
		var wins: bool = may_win and (verdict.last_to_play or _is_top(card, memory))
		if wins:
			avoided.append(card)
			avoided_gaps.append(verdict.table_points)
		elif may_win:
			unsure = true
		# What the card would certainly shed: nothing when it is worth
		# nothing or takes the trick itself, its own worth when it cannot
		# win. A card worth points that may or may not win is left out.
		if worth == 0 or wins:
			shed.append(card)
			shed_gaps.append(verdict.chosen_points)
		elif not may_win and worth < verdict.chosen_points:
			shed.append(card)
			shed_gaps.append(verdict.chosen_points - worth)
	if not sheds_most:
		shed.clear()
		shed_gaps.clear()
	var best_avoided: int = _largest(avoided_gaps)
	var best_shed: int = _largest(shed_gaps)
	if best_avoided < 0 and best_shed < 0:
		return unsure
	if best_shed < 0 or (best_avoided >= 0 and avoided_gaps[best_avoided] >= shed_gaps[best_shed]):
		verdict.objective = StandoutVerdict.Objective.TRICK_POINTS_AVOIDED
		verdict.case = StandoutVerdict.Case.DUCK_UNDER
		verdict.points = avoided_gaps[best_avoided]
		verdict.alternative = avoided[best_avoided]
		verdict.alternatives = avoided
	else:
		verdict.objective = StandoutVerdict.Objective.PENALTY_POINTS_SHED
		verdict.case = (
			StandoutVerdict.Case.UNDER_HIGHER
			if chosen.suit == verdict.winning.suit
			else StandoutVerdict.Case.DISCARD_PENALTY
		)
		verdict.points = shed_gaps[best_shed]
		verdict.alternative = shed[best_shed]
		verdict.alternatives = shed
	return unsure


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


## True when no seat can take every penalty card any more, whichever of
## the compared cards is played. [param settles] is true when the seat
## plays last and the trick holds a penalty card, so that
## [param winner] certainly takes one.
static func _moon_is_out(
	seen: SeatObservation, rules: HeartsRulesSnapshot, winner: Hearts.Seat, settles: bool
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
	if holders.size() >= 2:
		return true
	if holders.size() == 1 and holders[0] != seen.seat:
		return settles and winner != holders[0]
	return false
