# SPDX-License-Identifier: MPL-2.0
class_name HeartsRules
extends RefCounted
## Legality, commit validation and trick settlement for one session.
##
## [method evaluate] is the single evaluation. Strategies, the table and the
## commit check all read its results. It changes nothing. Only
## [method commit_play] and [method capture_trick] change a state.

var snapshot: HeartsRulesSnapshot:
	get:
		return _snapshot

var _snapshot: HeartsRulesSnapshot


func _init(rules_snapshot: HeartsRulesSnapshot) -> void:
	_snapshot = rules_snapshot


## One result per card the seat holds, in hand order.
##
## The order is the one docs/rules.md gives: the opening lead, then
## following suit, then the first-trick policy, then unbroken hearts. Each
## step works on the candidates the step before left, and the last two never
## remove the final candidate.
func evaluate(state: HeartsState, seat: Hearts.Seat) -> Array[RuleResult]:
	var held: Array[PlayingCard] = state.hand(seat)
	var has_lead: bool = state.has_lead()
	var led: PlayingCard.Suit = state.led_suit()
	var candidates: Array[PlayingCard] = _obliged_cards(state, held)
	var is_void: bool = has_lead and candidates.size() == held.size() and not _holds(held, led)
	var spared: Array[PlayingCard] = _restricted_cards(state, candidates, is_void)
	var legal: Array[PlayingCard] = []
	for card: PlayingCard in candidates:
		if not spared.has(card):
			legal.append(card)
	var no_evidence: Array[PlayingCard] = []
	var results: Array[RuleResult] = []
	for card: PlayingCard in held:
		var allowed: bool = legal.has(card)
		var reason: Hearts.RuleReason = Hearts.RuleReason.MUST_FOLLOW
		if allowed:
			# From the card and the public state alone. A heart that may
			# lead while hearts are shut, or a penalty card a void seat may
			# play to a barred first trick, is allowed only when the
			# restriction would have barred every candidate.
			reason = played_reason(card, has_lead, led, state.opening_trick, state.hearts_broken)
		elif candidates.has(card):
			reason = (
				Hearts.RuleReason.NO_PENALTY_ON_FIRST_TRICK if has_lead else _unbroken_reason()
			)
		else:
			reason = (
				Hearts.RuleReason.MUST_FOLLOW
				if has_lead
				else Hearts.RuleReason.MUST_LEAD_TWO_OF_CLUBS
			)
		results.append(
			RuleResult.new(
				card,
				seat,
				allowed,
				Hearts.rule_for_reason(reason),
				reason,
				no_evidence if allowed else legal,
				has_lead,
				led
			)
		)
	return results


## Why a card that may be played may be played, from the card and from
## what the whole table can see: whether a card is led and its suit,
## whether this is the hand's first trick and whether hearts are open. No
## hand is read, so the answer tells nothing of the cards a seat keeps.
## [method evaluate] gives every allowed card this reason.
##
## The two forced exceptions are public too. A heart led while hearts may
## not lead shows a hand of nothing but hearts (or hearts and the queen of
## spades, where the rules spare her), and a heart or the queen
## of spades discarded on a first trick that bars them shows a hand of
## nothing else.
func played_reason(
	card: PlayingCard,
	has_lead: bool,
	led: PlayingCard.Suit,
	opening_trick: bool,
	hearts_broken: bool
) -> Hearts.RuleReason:
	if has_lead:
		return _followed_reason(card, led, opening_trick)
	return _led_reason(card, opening_trick, hearts_broken)


## True on a first trick to which nobody may play a heart or the queen of
## spades, short of holding nothing else.
func bars_penalties(state: HeartsState) -> bool:
	return (
		state.opening_trick
		and _snapshot.policies.first_trick == HeartsPolicies.FirstTrick.NO_PENALTY_CARDS
	)


func _followed_reason(
	card: PlayingCard, led: PlayingCard.Suit, opening_trick: bool
) -> Hearts.RuleReason:
	if card.suit == led:
		return Hearts.RuleReason.FOLLOWS_SUIT
	var barred: bool = (
		opening_trick
		and _snapshot.policies.first_trick == HeartsPolicies.FirstTrick.NO_PENALTY_CARDS
	)
	if barred and card.is_penalty_card():
		return Hearts.RuleReason.ONLY_PENALTY_CARDS
	return Hearts.RuleReason.VOID_IN_LED_SUIT


func _led_reason(card: PlayingCard, opening_trick: bool, hearts_broken: bool) -> Hearts.RuleReason:
	var policies: HeartsPolicies = _snapshot.policies
	var opens: bool = (
		opening_trick and policies.opening_lead == HeartsPolicies.OpeningLead.TWO_OF_CLUBS
	)
	if opens and card.is_two_of_clubs():
		return Hearts.RuleReason.LEADS_TWO_OF_CLUBS
	var hearts_may_lead: bool = (
		hearts_broken
		or policies.hearts_breaking == HeartsPolicies.HeartsBreaking.UNSET
		or policies.hearts_breaking == HeartsPolicies.HeartsBreaking.ANY_TIME
	)
	if hearts_may_lead:
		return Hearts.RuleReason.OPEN_LEAD
	var spares_queen: bool = policies.hearts_breaking == HeartsPolicies.HeartsBreaking.QUEEN_SPARED
	if card.is_heart():
		return (
			Hearts.RuleReason.ONLY_HEARTS_OR_QUEEN_TO_LEAD
			if spares_queen
			else Hearts.RuleReason.ONLY_HEARTS_TO_LEAD
		)
	if spares_queen and card.is_queen_of_spades():
		return Hearts.RuleReason.QUEEN_MAY_LEAD
	return Hearts.RuleReason.OPEN_LEAD_NOT_HEARTS


## The cards [method evaluate] allows, in hand order.
func legal_cards(state: HeartsState, seat: Hearts.Seat) -> Array[PlayingCard]:
	var legal: Array[PlayingCard] = []
	for result: RuleResult in evaluate(state, seat):
		if result.allowed:
			legal.append(result.card)
	return legal


## Checks turn, ownership and legality without changing the state.
## [param card] may be null when an adapter sent an unknown ID.
func validate_play(state: HeartsState, seat: Hearts.Seat, card: PlayingCard) -> RuleResult:
	var no_evidence: Array[PlayingCard] = []
	if state.is_trick_complete() or seat != state.turn:
		return RuleResult.new(
			card,
			seat,
			false,
			Hearts.RuleId.TURN_ORDER,
			Hearts.RuleReason.NOT_YOUR_TURN,
			no_evidence
		)
	if card != null:
		for result: RuleResult in evaluate(state, seat):
			if result.card == card:
				return result
	return RuleResult.new(
		card, seat, false, Hearts.RuleId.TURN_ORDER, Hearts.RuleReason.NOT_IN_HAND, no_evidence
	)


## Validates, then plays the card when it is allowed. A rejected play
## leaves the state exactly as it was.
func commit_play(state: HeartsState, seat: Hearts.Seat, card: PlayingCard) -> RuleResult:
	var result: RuleResult = validate_play(state, seat, card)
	if result.allowed:
		state.place(seat, card, _breaks_hearts(card))
	return result


## Settles four plays. Ranks compare only inside the led suit. Returns null
## unless exactly one play per seat is given.
func settle_trick(plays: Array[TrickPlay]) -> TrickResult:
	if plays.size() != Hearts.SEAT_COUNT:
		return null
	var winning: TrickPlay = plays[0]
	var penalty_cards: Array[PlayingCard] = []
	var penalty_values: Array[int] = []
	for play: TrickPlay in plays:
		if play.card.suit == winning.card.suit and play.card.rank > winning.card.rank:
			winning = play
		var value: int = _snapshot.penalty_for(play.card)
		if play.card.is_penalty_card():
			penalty_cards.append(play.card)
			penalty_values.append(value)
	return TrickResult.new(winning.seat, winning.card, plays, penalty_cards, penalty_values)


## Settles the complete trick on the table and gives it to the winner.
## Returns null and changes nothing while the trick is incomplete.
func capture_trick(state: HeartsState) -> TrickResult:
	if not state.is_trick_complete():
		return null
	var result: TrickResult = settle_trick(state.trick())
	state.capture(result)
	return result


## The direction of the pass before the given hand, counted from 1. HOLD
## when nobody passes.
func pass_direction(hand_number: int) -> Hearts.PassDirection:
	match _snapshot.policies.pass_cycle:
		HeartsPolicies.PassCycle.ALWAYS_LEFT:
			return Hearts.PassDirection.LEFT
		HeartsPolicies.PassCycle.LEFT_RIGHT_ACROSS_HOLD:
			var cycle: Array[Hearts.PassDirection] = [
				Hearts.PassDirection.LEFT,
				Hearts.PassDirection.RIGHT,
				Hearts.PassDirection.ACROSS,
				Hearts.PassDirection.HOLD,
			]
			return cycle[posmod(hand_number - 1, cycle.size())]
		HeartsPolicies.PassCycle.LEFT_RIGHT_ACROSS:
			var round_of_three: Array[Hearts.PassDirection] = [
				Hearts.PassDirection.LEFT,
				Hearts.PassDirection.RIGHT,
				Hearts.PassDirection.ACROSS,
			]
			return round_of_three[posmod(hand_number - 1, round_of_three.size())]
	return Hearts.PassDirection.HOLD


## Judges one seat's pass against the hand it holds. Changes nothing.
## [param is_open] is false when the seat may not pass now.
func validate_pass(
	held: Array[PlayingCard], seat: Hearts.Seat, cards: Array[PlayingCard], is_open: bool
) -> PassResult:
	var reason: Hearts.RuleReason = Hearts.RuleReason.PASS_ACCEPTED
	var seen: Array[PlayingCard] = []
	if not is_open:
		reason = Hearts.RuleReason.PASS_NOT_OPEN
	elif cards.size() != _snapshot.policies.pass_count:
		reason = Hearts.RuleReason.PASS_WRONG_COUNT
	else:
		for card: PlayingCard in cards:
			if card == null or not held.has(card):
				reason = Hearts.RuleReason.NOT_IN_HAND
				break
			if seen.has(card):
				reason = Hearts.RuleReason.PASS_REPEATS_CARD
				break
			seen.append(card)
	return PassResult.new(seat, reason, cards, _snapshot.policies.pass_count)


## Scores a finished hand from the tricks each seat took. A seat that took
## all fourteen penalty cards shot the moon. The test is the cards, never a
## point count.
func score_hand(state: HeartsState) -> HandScore:
	var raw: Array[int] = state.scores()
	var adjusted: Array[int] = raw.duplicate()
	var has_shooter: bool = false
	var shooter: Hearts.Seat = Hearts.Seat.WILLIAM
	var moon: HeartsPolicies.Moon = _snapshot.policies.moon
	for seat: Hearts.Seat in Hearts.seats():
		if state.penalty_cards_taken(seat) == PlayingCard.PENALTY_CARD_COUNT:
			has_shooter = moon != HeartsPolicies.Moon.UNSET
			shooter = seat
	if has_shooter:
		for seat: Hearts.Seat in Hearts.seats():
			if moon == HeartsPolicies.Moon.ADD_TO_OTHERS:
				adjusted[seat] = 0 if seat == shooter else _snapshot.hand_total()
			else:
				adjusted[seat] = -_snapshot.hand_total() if seat == shooter else 0
	return HandScore.new(raw, adjusted, has_shooter, shooter)


## Step 1 and 2: the cards an obligation leaves. The whole hand when none
## applies.
func _obliged_cards(state: HeartsState, held: Array[PlayingCard]) -> Array[PlayingCard]:
	var obliged: Array[PlayingCard] = []
	if state.has_lead():
		for card: PlayingCard in held:
			if card.suit == state.led_suit():
				obliged.append(card)
	elif _opens_with_two_of_clubs(state):
		for card: PlayingCard in held:
			if card.is_two_of_clubs():
				obliged.append(card)
	return held if obliged.is_empty() else obliged


## Step 3 and 4: the candidates a restriction removes. Empty when no
## restriction applies or when it would remove every candidate.
func _restricted_cards(
	state: HeartsState, candidates: Array[PlayingCard], is_void: bool
) -> Array[PlayingCard]:
	var restricted: Array[PlayingCard] = []
	if not _restriction_applies(state, is_void):
		return restricted
	for card: PlayingCard in candidates:
		if card.is_heart() or (state.has_lead() and card.is_queen_of_spades()):
			restricted.append(card)
	if restricted.size() == candidates.size():
		restricted.clear()
	elif not state.has_lead() and _only_the_queen_is_left(candidates, restricted):
		restricted.clear()
	return restricted


## True when the rules spare a leader the queen of spades and she is all
## that is left beside the hearts.
func _only_the_queen_is_left(candidates: Array[PlayingCard], hearts: Array[PlayingCard]) -> bool:
	if _snapshot.policies.hearts_breaking != HeartsPolicies.HeartsBreaking.QUEEN_SPARED:
		return false
	for card: PlayingCard in candidates:
		if not hearts.has(card) and not card.is_queen_of_spades():
			return false
	return true


## True for a void seat on a first trick that bars penalty cards, and for a
## leader after the opening while hearts are unbroken.
func _restriction_applies(state: HeartsState, is_void: bool) -> bool:
	var policies: HeartsPolicies = _snapshot.policies
	if state.has_lead():
		return (
			is_void
			and state.opening_trick
			and policies.first_trick == HeartsPolicies.FirstTrick.NO_PENALTY_CARDS
		)
	return (
		not state.hearts_broken
		and policies.hearts_breaking != HeartsPolicies.HeartsBreaking.UNSET
		and policies.hearts_breaking != HeartsPolicies.HeartsBreaking.ANY_TIME
		and not _two_of_clubs_is_due(state)
	)


func _opens_with_two_of_clubs(state: HeartsState) -> bool:
	return (
		state.opening_trick
		and _snapshot.policies.opening_lead == HeartsPolicies.OpeningLead.TWO_OF_CLUBS
	)


## True when the seat to lead holds the card the opening lead demands.
func _two_of_clubs_is_due(state: HeartsState) -> bool:
	if not _opens_with_two_of_clubs(state):
		return false
	for card: PlayingCard in state.hand(state.turn):
		if card.is_two_of_clubs():
			return true
	return false


## Why a heart may not lead yet, worded for the policy in force.
func _unbroken_reason() -> Hearts.RuleReason:
	if _snapshot.policies.hearts_breaking == HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED:
		return Hearts.RuleReason.HEARTS_OR_QUEEN_NOT_PLAYED
	return Hearts.RuleReason.HEARTS_NOT_BROKEN


func _breaks_hearts(card: PlayingCard) -> bool:
	if card.is_heart():
		return true
	return (
		card.is_queen_of_spades()
		and (
			_snapshot.policies.hearts_breaking
			== HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED
		)
	)


func _holds(held: Array[PlayingCard], suit: PlayingCard.Suit) -> bool:
	for card: PlayingCard in held:
		if card.suit == suit:
			return true
	return false
