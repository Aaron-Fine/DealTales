# SPDX-License-Identifier: MPL-2.0
class_name HeartsRulesReference
extends RefCounted
## The rules of one match as a list a rules page can show: each rule in
## words that read the values in play, with a small worked example.
##
## The wording is this project's own, like [HeartsRuleText] and
## [HeartsSettingsText] beside it. The examples are worked out by
## [HeartsRules] under the same snapshot the match plays under, so an
## example can never disagree with the game. Side-effect free.

const DIRECTIONS: Dictionary[Hearts.PassDirection, String] = {
	Hearts.PassDirection.LEFT: "to the left",
	Hearts.PassDirection.RIGHT: "to the right",
	Hearts.PassDirection.ACROSS: "across the table",
	Hearts.PassDirection.HOLD: "to nobody",
}

const EVERY_SEAT_FIRST: String = "Every seat chooses before any passed card arrives."

const PASSING_TEXTS: Dictionary[HeartsPolicies.PassCycle, String] = {
	HeartsPolicies.PassCycle.LEFT_RIGHT_ACROSS_HOLD:
	(
		"Before play each seat gives away %d cards. The direction changes with each hand,"
		+ " in a round of four: to the left, to the right, across the table, and then a"
		+ " hand with no pass. The number of the hand decides which. "
		+ EVERY_SEAT_FIRST
	),
	HeartsPolicies.PassCycle.LEFT_RIGHT_ACROSS:
	(
		"Before every hand each seat gives away %d cards. The direction changes with each"
		+ " hand, in a round of three: to the left, to the right, across the table. "
		+ EVERY_SEAT_FIRST
	),
	HeartsPolicies.PassCycle.ALWAYS_LEFT:
	"Before every hand each seat gives %d cards to the seat on its left. " + EVERY_SEAT_FIRST,
	HeartsPolicies.PassCycle.NONE: "Nobody passes cards in this match.",
}

const FIRST_TRICK_TEXTS: Dictionary[HeartsPolicies.FirstTrick, String] = {
	HeartsPolicies.FirstTrick.NO_PENALTY_CARDS:
	(
		"No heart and no queen of spades may be played to the first trick."
		+ " A seat that holds nothing else may play one."
	),
	HeartsPolicies.FirstTrick.ANY_CARD:
	(
		"A seat with no club may play any card to the first trick,"
		+ " also a heart or the queen of spades."
	),
}

const BREAKING_TEXTS: Dictionary[HeartsPolicies.HeartsBreaking, String] = {
	HeartsPolicies.HeartsBreaking.HEART_PLAYED:
	(
		"A heart may not be led until a heart has been played to an earlier trick."
		+ " A seat that holds only hearts may lead one."
	),
	HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED:
	(
		"A heart may not be led until a heart or the queen of spades has been played"
		+ " to an earlier trick. A seat that holds only hearts may lead one."
	),
	HeartsPolicies.HeartsBreaking.QUEEN_SPARED:
	(
		"A heart may not be led until a heart has been played to an earlier trick."
		+ " A seat that holds only hearts, or only hearts and the queen of spades, may lead"
		+ " one."
	),
	HeartsPolicies.HeartsBreaking.ANY_TIME: "A heart may be led at any time.",
}

## What the hearts example says has not happened yet, for each policy
## that bars a heart lead until something has.
const UNBROKEN_TEXTS: Dictionary[HeartsPolicies.HeartsBreaking, String] = {
	HeartsPolicies.HeartsBreaking.HEART_PLAYED: ". No heart has been played",
	HeartsPolicies.HeartsBreaking.QUEEN_SPARED: ". No heart has been played",
	HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED:
	". Neither a heart nor the queen of spades has been played",
}

const VOID_ANY: String = "A seat with no card of the suit led may play any card."
const VOID_LIMITED: String = (
	"A seat with no card of the suit led may play a card of any other suit."
	+ " The first trick limits this, as described below."
)

const MOON_TEXTS: Dictionary[HeartsPolicies.Moon, String] = {
	HeartsPolicies.Moon.ADD_TO_OTHERS:
	(
		"A seat that takes all thirteen hearts and the queen of spades in one hand"
		+ " scores nothing for it, and every other seat scores %s."
	),
	HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER:
	(
		"A seat that takes all thirteen hearts and the queen of spades in one hand"
		+ " has %s taken off its score, and the other seats score nothing for it."
	),
}


## The rules in the order a hand meets them. A policy the snapshot leaves
## unset has no entry: a scenario states only the rules it plays under.
## [param whole_deck] is false for a scenario, whose hands are written out
## and need not hold thirteen cards.
static func entries(
	snapshot: HeartsRulesSnapshot, whole_deck: bool = true
) -> Array[RuleReferenceEntry]:
	var rules: HeartsRules = HeartsRules.new(snapshot)
	var policies: HeartsPolicies = snapshot.policies
	var listed: Array[RuleReferenceEntry] = []
	if whole_deck:
		(
			listed
			. append(
				(
					RuleReferenceEntry
					. of(
						&"deal",
						Hearts.RuleId.DEAL,
						"The deal",
						"Four seats play, each for itself. Every seat is dealt 13 cards from one deck of 52."
					)
				)
			)
		)
	listed.append_array(_before_play(rules, policies))
	listed.append_array(_play(rules, policies))
	listed.append_array(_scoring(rules, snapshot))
	return listed


static func _before_play(rules: HeartsRules, policies: HeartsPolicies) -> Array[RuleReferenceEntry]:
	var listed: Array[RuleReferenceEntry] = []
	var passing: String = PASSING_TEXTS.get(policies.pass_cycle, "")
	if passing.contains("%d"):
		passing = passing % policies.pass_count
	if passing != "":
		listed.append(
			RuleReferenceEntry.of(
				&"passing", Hearts.RuleId.PASSING, "Passing", passing, _passing_example(rules)
			)
		)
	if policies.opening_lead == HeartsPolicies.OpeningLead.TWO_OF_CLUBS:
		listed.append(
			RuleReferenceEntry.of(
				&"opening_lead",
				Hearts.RuleId.OPENING_LEAD,
				"The first card",
				"The seat that holds the two of clubs starts the hand by leading it.",
				_choice(rules, "2C 9C KD 4S 7H", "", true, false)
			)
		)
	return listed


static func _play(rules: HeartsRules, policies: HeartsPolicies) -> Array[RuleReferenceEntry]:
	var bars: bool = policies.first_trick == HeartsPolicies.FirstTrick.NO_PENALTY_CARDS
	var listed: Array[RuleReferenceEntry] = [
		RuleReferenceEntry.of(
			&"follow_suit",
			Hearts.RuleId.FOLLOW_SUIT,
			"Following suit",
			(
				"The first card of a trick sets its suit. Each other seat must play"
				+ " a card of that suit if it holds one."
			),
			_choice(rules, "3D JD 5C QS 8H", "9D", false, true)
		),
		RuleReferenceEntry.of(
			&"void_discard",
			Hearts.RuleId.FOLLOW_SUIT,
			"With none of the suit led",
			(VOID_LIMITED if bars else VOID_ANY) + " A card of another suit never wins the trick.",
			_choice(rules, "5C QS 8H 2S", "9D", false, true)
		),
	]
	var first_trick: String = FIRST_TRICK_TEXTS.get(policies.first_trick, "")
	if first_trick != "":
		listed.append(
			RuleReferenceEntry.of(
				&"first_trick",
				Hearts.RuleId.FIRST_TRICK,
				"The first trick",
				first_trick,
				_choice(rules, "QS 8H 4D KD", "2C", true, false)
			)
		)
	var breaking: String = BREAKING_TEXTS.get(policies.hearts_breaking, "")
	if breaking != "":
		listed.append(
			RuleReferenceEntry.of(
				&"breaking_hearts",
				Hearts.RuleId.BREAKING_HEARTS,
				"Leading hearts",
				breaking,
				_choice(rules, "7H 3H 6S JD", "", false, false)
			)
		)
	listed.append(
		RuleReferenceEntry.of(
			&"trick_winner",
			Hearts.RuleId.TRICK_WINNER,
			"Winning a trick",
			(
				"The highest card of the suit led wins the trick. The seat that"
				+ " played it takes the four cards and leads to the next trick."
			),
			_trick_example(rules, "9D KD AS 3D")
		)
	)
	return listed


static func _scoring(
	rules: HeartsRules, snapshot: HeartsRulesSnapshot
) -> Array[RuleReferenceEntry]:
	var policies: HeartsPolicies = snapshot.policies
	var heart: String = HeartsRuleText.points_text(snapshot.heart_points)
	var queen: String = HeartsRuleText.points_text(snapshot.queen_of_spades_points)
	var whole: String = HeartsRuleText.points_text(snapshot.hand_total())
	var listed: Array[RuleReferenceEntry] = [
		RuleReferenceEntry.of(
			&"penalties",
			Hearts.RuleId.PENALTIES,
			"Points",
			(
				(
					"Points count against the seat that takes them. Each heart costs %s"
					+ " and the queen of spades costs %s. One hand holds %s in all."
				)
				% [heart, queen, whole]
			),
			_trick_example(rules, "5C QS 8C 4H")
		),
	]
	var moon: String = MOON_TEXTS.get(policies.moon, "")
	if moon.contains("%s"):
		moon = moon % whole
	if moon != "":
		listed.append(
			RuleReferenceEntry.of(
				&"shooting_the_moon",
				Hearts.RuleId.SHOOTING_THE_MOON,
				"Shooting the moon",
				moon,
				_moon_example(rules)
			)
		)
	if policies.target_score > 0:
		listed.append(
			RuleReferenceEntry.of(
				&"match_end",
				Hearts.RuleId.MATCH_END,
				"The end of a match",
				(
					(
						"A match played to a target ends after the hand in which a seat"
						+ " reaches %s. The lowest total wins."
						+ (
							" While seats are tied on the lowest total another hand is played."
							if policies.ties == HeartsPolicies.Ties.PLAY_ON
							else " Seats tied on the lowest total share the win."
						)
					)
					% HeartsRuleText.points_text(policies.target_score)
				),
				_end_example(snapshot)
			)
		)
	return listed


static func seat_name(seat: Hearts.Seat) -> String:
	return "you" if Hearts.is_learner(seat) else CastNames.of(Hearts.seat_key(seat))


## "the two of clubs, the king of diamonds and the four of spades".
static func card_list(cards: Array[PlayingCard]) -> String:
	var names: PackedStringArray = PackedStringArray()
	for card: PlayingCard in cards:
		names.append(HeartsRuleText.card_phrase(card))
	if names.size() < 2:
		return ", ".join(names)
	var last: String = names[names.size() - 1]
	names.remove_at(names.size() - 1)
	return "%s and %s" % [", ".join(names), last]


## "You lead" or "William leads", to start a sentence.
static func _does(seat: Hearts.Seat, verb: String) -> String:
	return "%s %s%s" % [_start(seat_name(seat)), verb, "" if Hearts.is_learner(seat) else "s"]


## The text with its first letter in upper case.
static func _start(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


static func _cards(card_ids: String) -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	for card_id: String in card_ids.split(" ", false):
		cards.append(PlayingCard.from_id(StringName(card_id)))
	return cards


## William leads, the others follow in table order.
static func _plays(card_ids: String) -> Array[TrickPlay]:
	var plays: Array[TrickPlay] = []
	var seat: Hearts.Seat = Hearts.Seat.WILLIAM
	for card: PlayingCard in _cards(card_ids):
		plays.append(TrickPlay.new(seat, card))
		seat = Hearts.next_seat(seat)
	return plays


static func _passing_example(rules: HeartsRules) -> RuleExample:
	var example: RuleExample = RuleExample.new()
	example.caption = "The pass before each of the first four hands."
	var parts: PackedStringArray = PackedStringArray()
	for hand_number: int in range(1, 5):
		var direction: Hearts.PassDirection = rules.pass_direction(hand_number)
		example.directions.append(direction)
		parts.append("hand %d passes %s" % [hand_number, DIRECTIONS[direction]])
	example.outcome = "%s." % _start(", ".join(parts))
	return example


## Emily must choose from [param held]. With [param led] William has led
## that card. Otherwise Emily leads. The real rules say what is legal.
static func _choice(
	rules: HeartsRules, held: String, led: String, opening: bool, broken: bool
) -> RuleExample:
	var emily: Hearts.Seat = Hearts.Seat.EMILY
	var example: RuleExample = RuleExample.new()
	example.seat = emily
	example.has_seat = true
	example.hand = _cards(held)
	var leader: Hearts.Seat = emily if led == "" else Hearts.Seat.WILLIAM
	var piles: Array[CardList] = [
		CardList.new(_cards(led)),
		CardList.new(example.hand),
		CardList.new(_cards("2D")),
		CardList.new(_cards("3C")),
	]
	var state: HeartsState = HeartsState.new(&"rules.example", piles, leader, broken, opening)
	if led != "":
		rules.commit_play(state, leader, PlayingCard.from_id(StringName(led)))
	example.trick = state.trick()
	for option: RuleResult in rules.evaluate(state, emily):
		if option.allowed:
			example.legal.append(option.card)
		else:
			example.illegal.append(option.card)
	var first: String = " on the first trick" if opening else ""
	if led == "":
		var unbroken: String = ""
		if not broken and not opening:
			unbroken = UNBROKEN_TEXTS.get(rules.snapshot.policies.hearts_breaking, "")
		example.caption = (
			"Emily holds %s and leads%s%s." % [card_list(example.hand), first, unbroken]
		)
	else:
		example.caption = (
			"William leads %s%s. Emily holds %s."
			% [HeartsRuleText.card_phrase(example.trick[0].card), first, card_list(example.hand)]
		)
	if example.illegal.is_empty():
		example.outcome = "Emily may play any of them."
	else:
		example.outcome = "Emily may play %s and nothing else." % card_list(example.legal)
	return example


static func _trick_example(rules: HeartsRules, card_ids: String) -> RuleExample:
	var example: RuleExample = RuleExample.new()
	example.trick = _plays(card_ids)
	var result: TrickResult = rules.settle_trick(example.trick)
	example.winner = result.winner
	example.has_winner = true
	example.points = result.points
	var played: PackedStringArray = PackedStringArray()
	for play: TrickPlay in example.trick:
		played.append("%s %s" % [seat_name(play.seat), HeartsRuleText.card_phrase(play.card)])
	example.caption = "%s. The cards are: %s." % [_does(result.plays[0].seat, "lead"), played]
	example.caption = example.caption.replace("[", "").replace("]", "").replace('"', "")
	example.outcome = (
		"%s with %s and %s %s."
		% [
			_does(result.winner, "win"),
			HeartsRuleText.card_phrase(result.winning_card),
			"take" if Hearts.is_learner(result.winner) else "takes",
			HeartsRuleText.points_text(result.points),
		]
	)
	return example


## William takes four tricks that hold every heart and the queen of
## spades. The real rules play and score them.
static func _moon_example(rules: HeartsRules) -> RuleExample:
	var hands: Array[String] = ["AH KH QH AS", "2H 5H 8H JH", "3H 6H 9H QS", "4H 7H TH 2S"]
	var piles: Array[CardList] = []
	for held: String in hands:
		piles.append(CardList.new(_cards(held)))
	var william: Hearts.Seat = Hearts.Seat.WILLIAM
	var state: HeartsState = HeartsState.new(&"rules.example", piles, william, true, false)
	for trick: int in range(4):
		for index: int in range(Hearts.SEAT_COUNT):
			var seat: Hearts.Seat = state.turn
			rules.commit_play(state, seat, state.hand(seat)[0])
		rules.capture_trick(state)
	var score: HandScore = rules.score_hand(state)
	var example: RuleExample = RuleExample.new()
	example.seat = william
	example.has_seat = true
	example.taken = score.raw
	example.charged = score.points
	example.caption = (
		"William takes every heart and the queen of spades: %s."
		% HeartsRuleText.points_text(score.raw[william])
	)
	example.outcome = (
		"William scores %d for the hand and each other seat scores %d."
		% [score.points[william], score.points[Hearts.Seat.EMILY]]
	)
	return example


## Totals a match can really reach. In every hand William takes the
## queen of spades and seven hearts and the learner the other six, until
## William is at the target. No hand is a moon, so the totals are whole
## hands under any moon rule. Null when such a hand costs William nothing.
static func _end_example(snapshot: HeartsRulesSnapshot) -> RuleExample:
	var target: int = snapshot.policies.target_score
	var william: int = snapshot.queen_of_spades_points + 7 * snapshot.heart_points
	if william <= 0:
		return null
	var hands: int = ceili(float(target) / float(william))
	var example: RuleExample = RuleExample.new()
	example.totals = [hands * william, 0, hands * 6 * snapshot.heart_points, 0]
	var lowest: int = example.totals.min()
	var names: PackedStringArray = PackedStringArray()
	for seat: Hearts.Seat in Hearts.seats():
		if example.totals[seat] == lowest:
			example.winners.append(seat)
			names.append(seat_name(seat))
	example.caption = (
		"After %d %s the totals are William %d, Emily %d, you %d and James %d."
		% [
			hands,
			"hand" if hands == 1 else "hands",
			example.totals[0],
			example.totals[1],
			example.totals[2],
			example.totals[3],
		]
	)
	if not snapshot.policies.ends_match(example.totals):
		example.winners.clear()
		example.outcome = (
			"William has reached %d, but %s are tied on %d, so another hand is played."
			% [target, " and ".join(names), lowest]
		)
		return example
	example.outcome = (
		"William has reached %d, so the match is over. %s share the win on %d."
		% [target, _start(" and ".join(names)), lowest]
	)
	return example
