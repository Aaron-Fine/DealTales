# SPDX-License-Identifier: MPL-2.0
class_name HeartsReasonText
extends RefCounted
## Factual wording for every strategy reason and every table explanation,
## built from typed evidence. It sits beside [HeartsRuleText] and
## [HandText] and, like them, holds no character dialogue. A presenter
## shows it when no line is authored for a key, so a table teaches with no
## authored line at all.
##
## Every sentence is one of four things and says no more than its evidence:
## a rule in play, something the seat can see, something that follows from
## cards played in the open, or what the seat prefers. A preference is
## worded as a choice, never as the best play.

## Why a seat chose its card. [param seen] is the observation the choice
## was made from.
const PASS_VERBS: Dictionary[Hearts.PassDirection, String] = {
	Hearts.PassDirection.LEFT: "passes to the left",
	Hearts.PassDirection.RIGHT: "passes to the right",
	Hearts.PassDirection.ACROSS: "passes across the table",
	Hearts.PassDirection.HOLD: "has no pass",
}


static func play_text(decision: PlayDecision, seen: SeatObservation) -> String:
	var seat: Hearts.Seat = decision.seat
	var card: String = HeartsRuleText.card_phrase(decision.card)
	var suit: String = HeartsRuleText.suit_name(decision.card.suit)
	var one: String = HeartsRuleText.SUIT_SINGULAR[decision.card.suit]
	var led: String = HeartsRuleText.suit_name(seen.led_suit())
	var support: Array[PlayingCard] = decision.supporting_cards
	var text: String = ""
	match decision.reason:
		Hearts.StrategyReason.KEEP_CONTROL:
			text = (
				"%s %s in a bid to take every heart and the queen of spades."
				% [_does(seat, "plays"), card]
			)
		Hearts.StrategyReason.ABANDON_MOON:
			text = (
				"Another seat took a penalty card. %s %s with the moon out of reach."
				% [_does(seat, "plays"), card]
			)
		Hearts.StrategyReason.BLOCK_MOON:
			text = (
				"%s %s to keep the last penalty card from the only seat that has taken any."
				% [_does(seat, "plays"), card]
			)
		Hearts.StrategyReason.PAY_TO_STOP:
			text = (
				"%s %s to try to take points and break up a possible moon."
				% [_does(seat, "plays"), card]
			)
		Hearts.StrategyReason.KEEP_STOPPER:
			text = (
				"%s %s to save a heart that could interrupt a moon." % [_does(seat, "plays"), card]
			)
		Hearts.StrategyReason.FORCED_PLAY:
			text = "%s only one card that may be played: %s." % [_does(seat, "has"), card]
		Hearts.StrategyReason.CREATE_VOID:
			text = (
				"%s %s, the only %s in that hand. With none left, %s may discard when %s are led."
				% [_does(seat, "plays"), card, one, _mid(seat), suit]
			)
		Hearts.StrategyReason.SHORTEN_SUIT:
			text = (
				(
					"%s %s from a short suit, one of %d %s held. An empty"
					+ " suit lets a seat discard when it is led."
				)
				% [_does(seat, "leads"), card, support.size(), suit]
			)
		Hearts.StrategyReason.PRESERVE_LOW:
			text = (
				"%s %s, the highest card held that loses to %s, and %s the lower %s."
				% [
					_does(seat, "plays"),
					card,
					HeartsRuleText.card_phrase(support[0]),
					_verb(seat, "keeps"),
					one if support.size() == 3 else suit,
				]
			)
		Hearts.StrategyReason.DUCK_UNDER:
			text = (
				"%s %s under %s. A lower card of the suit led cannot win the trick."
				% [_does(seat, "plays"), card, HeartsRuleText.card_phrase(support[0])]
			)
		Hearts.StrategyReason.LOWEST_LEGAL:
			text = "%s %s, the lowest card that may be played." % [_does(seat, "plays"), card]
		Hearts.StrategyReason.DISCARD_QUEEN:
			text = (
				(
					"%s no %s and may discard. %s the queen of spades,"
					+ " which cannot win a trick in another suit."
				)
				% [_does(seat, "has"), led, _does(seat, "discards")]
			)
		Hearts.StrategyReason.DISCARD_HEART:
			text = (
				(
					"%s no %s and %s %s, the highest heart in that"
					+ " hand. A discard cannot win the trick."
				)
				% [_does(seat, "has"), led, _verb(seat, "discards"), card]
			)
		Hearts.StrategyReason.DISCARD_HIGH:
			text = (
				(
					"%s no %s and %s %s, the highest card that may be"
					+ " played. A discard cannot win the trick."
				)
				% [_does(seat, "has"), led, _verb(seat, "discards"), card]
			)
		Hearts.StrategyReason.OPENING_CLUB:
			text = (
				"On the first trick, %s %s, the highest club in hand."
				% [_mid_does(seat, "plays"), card]
			)
		Hearts.StrategyReason.COSTLY_WIN:
			text = (
				"With one play left, every legal card takes the points on the table. %s %s."
				% [_does(seat, "plays"), card]
			)
		Hearts.StrategyReason.AVOID_HIGH_SPADE:
			text = (
				"The queen of spades is still out. %s %s to avoid leading a lone high spade."
				% [_does(seat, "plays"), card]
			)
		Hearts.StrategyReason.TAKE_SAFE_TRICK:
			text = (
				(
					"%s last and no heart or queen of spades is in the"
					+ " trick, so %s it with %s at no cost."
				)
				% [_does(seat, "plays"), _mid_does(seat, "takes"), card]
			)
		Hearts.StrategyReason.KEEP_QUEEN:
			text = (
				"%s the queen of spades and %s %s instead."
				% [_does(seat, "holds"), _verb(seat, "plays"), card]
			)
		Hearts.StrategyReason.UNLOAD_QUEEN:
			text = (
				(
					"%s the queen of spades under %s. The higher spade is"
					+ " winning, so the queen cannot take this trick."
				)
				% [_does(seat, "plays"), HeartsRuleText.card_phrase(support[0])]
			)
		Hearts.StrategyReason.FLUSH_QUEEN:
			text = (
				(
					"The queen of spades has not been played. %s %s, a spade below"
					+ " her, which cannot win a trick she is played to."
				)
				% [_does(seat, "leads"), card]
			)
		Hearts.StrategyReason.SHED_HIGH_SPADE:
			text = (
				(
					"The queen of spades has not been played. %s no %s and %s"
					+ " %s, a spade she could be played under."
				)
				% [_does(seat, "has"), led, _verb(seat, "discards"), card]
			)
		Hearts.StrategyReason.AVOID_SHOWN_VOID:
			text = _avoid_text(decision)
		Hearts.StrategyReason.SAFE_LOW_LEAD:
			text = (
				(
					"%s %s. No lower %s is in another hand and a higher one is,"
					+ " so it cannot win the trick."
				)
				% [_does(seat, "leads"), card, one]
			)
	return text


## Why a seat chose its pass. [param target] is the seat that receives it.
static func pass_text(decision: PassDecision, target: Hearts.Seat) -> String:
	var seat: Hearts.Seat = decision.seat
	var given: String = (
		"%s %s to %s." % [_does(seat, "passed"), card_list(decision.cards), _object(target)]
	)
	match decision.reason:
		Hearts.StrategyReason.TRY_MOON:
			return "%s The ace of hearts stayed home for a possible moon." % given
		Hearts.StrategyReason.PASS_SHORT_SUIT:
			var suit: PlayingCard.Suit = decision.subject_suit
			return (
				"%s That is every %s %s held: the plan is a void in %s."
				% [
					given,
					HeartsRuleText.SUIT_SINGULAR[suit],
					_mid(seat),
					HeartsRuleText.suit_name(suit),
				]
			)
		Hearts.StrategyReason.PASS_DANGER:
			return "%s Lower cards in the same suit are easier to play under a winner." % given
	return given


## What is said of the pass the first time a hand has one. [param later]
## holds the directions of the hands that follow, when they differ from
## this one: then the line names this hand's direction and the round.
## With [param later] empty the direction never changes.
static func passing_text(
	direction: Hearts.PassDirection, count: int, later: Array[Hearts.PassDirection]
) -> String:
	var text: String = (
		"Before play, each seat passes %d cards %s" % [count, HandText.DIRECTION_TEXTS[direction]]
	)
	if not later.is_empty():
		var rotation: PackedStringArray = []
		for step: Hearts.PassDirection in later:
			var word: String = String(Hearts.pass_direction_key(step))
			if step == Hearts.PassDirection.HOLD:
				word = "no pass" if rotation.is_empty() else "then no pass"
			rotation.append(word)
		text += ", then " + ", ".join(rotation)
	return text + ". Every seat chooses before any passed card arrives."


## Said at the start of a hand with no pass. [param next] is the direction
## of the hand after it.
static func no_pass_text(next: Hearts.PassDirection) -> String:
	return "Nobody passes cards this hand. The next hand %s." % PASS_VERBS[next]


static func opening_lead_text(seat: Hearts.Seat) -> String:
	return "The two of clubs starts every hand. %s it and led." % [_does(seat, "held")]


## Said once a seat has played another suit in front of everyone.
static func void_discard_text(seat: Hearts.Seat, led_suit: PlayingCard.Suit) -> String:
	return (
		"%s no %s, so %s may play another suit. A card of another suit cannot win the trick."
		% [_does(seat, "has"), HeartsRuleText.suit_name(led_suit), _mid(seat)]
	)


## [param card] is the card that opened hearts: a heart, or the queen of
## spades under the policy that counts her.
static func hearts_broken_text(card: PlayingCard) -> String:
	var what: String = "The queen of spades" if card.is_queen_of_spades() else "A heart"
	return "%s has been played, so a heart may now be led." % what


## "the queen of spades, the ace of hearts and the jack of hearts"
## What a standout play did, from the judge's own evidence. It states
## the cards and the points and passes no judgment. The card the play was
## compared with is still in the learner's hand, so it is named only when
## [param names_held] is true, which is when every hand is face up. Empty
## for a verdict that found nothing to compare.
static func standout_text(verdict: StandoutVerdict, names_held: bool) -> String:
	if verdict.case == StandoutVerdict.Case.NONE:
		return ""
	var chosen: String = HeartsRuleText.card_phrase(verdict.chosen)
	var winning: String = HeartsRuleText.card_phrase(verdict.winning)
	var led: PlayingCard.Suit = verdict.winning.suit
	match verdict.case:
		StandoutVerdict.Case.DUCK_UNDER:
			var other: String = "a higher %s in your hand" % HeartsRuleText.SUIT_SINGULAR[led]
			if names_held:
				other = HeartsRuleText.card_phrase(verdict.alternative)
			return (
				"You played %s under %s. %s would have taken the trick and the %s already in it."
				% [
					chosen,
					winning,
					other.left(1).to_upper() + other.substr(1),
					HeartsRuleText.points_text(verdict.points),
				]
			)
		StandoutVerdict.Case.DISCARD_PENALTY:
			return (
				(
					"You had no %s and discarded %s. A discard cannot win the trick,"
					+ " so its %s went to another seat."
				)
				% [
					HeartsRuleText.suit_name(led),
					chosen,
					HeartsRuleText.points_text(verdict.chosen_points)
				]
			)
		StandoutVerdict.Case.UNDER_HIGHER:
			return (
				(
					"You played %s under %s. The higher %s was winning,"
					+ " so your card and its %s went to another seat."
				)
				% [
					chosen,
					winning,
					HeartsRuleText.SUIT_SINGULAR[led],
					HeartsRuleText.points_text(verdict.chosen_points),
				]
			)
	return ""


static func card_list(cards: Array[PlayingCard]) -> String:
	var phrases: PackedStringArray = PackedStringArray()
	for card: PlayingCard in cards:
		phrases.append(HeartsRuleText.card_phrase(card))
	if phrases.size() < 2:
		return "".join(phrases)
	var last: String = phrases[phrases.size() - 1]
	phrases.remove_at(phrases.size() - 1)
	return "%s and %s" % [", ".join(phrases), last]


static func _avoid_text(decision: PlayDecision) -> String:
	var support: Array[PlayingCard] = decision.supporting_cards
	var void_seat: Hearts.Seat = decision.subject_seat
	var suit: PlayingCard.Suit = decision.subject_suit
	return (
		"%s %s when %s were led, so %s no %s. %s %s instead of a %s."
		% [
			_does(void_seat, "played"),
			HeartsRuleText.card_phrase(support[0]),
			HeartsRuleText.suit_name(suit),
			_mid_does(void_seat, "has"),
			HeartsRuleText.suit_name(suit),
			_does(decision.seat, "leads"),
			HeartsRuleText.card_phrase(decision.card),
			HeartsRuleText.SUIT_SINGULAR[suit],
		]
	)


## "William plays" or "You play", to start a sentence.
static func _does(seat: Hearts.Seat, third_person: String) -> String:
	return "%s %s" % [HandText.seat_name(seat), _verb(seat, third_person)]


## "William takes" or "you take", inside a sentence.
static func _mid_does(seat: Hearts.Seat, third_person: String) -> String:
	return "%s %s" % [_mid(seat), _verb(seat, third_person)]


static func _mid(seat: Hearts.Seat) -> String:
	return "you" if Hearts.is_learner(seat) else HandText.seat_name(seat)


static func _object(seat: Hearts.Seat) -> String:
	return "you" if Hearts.is_learner(seat) else HandText.seat_name(seat)


## The verb as given for a bot. For the learner, "you", its plain form.
static func _verb(seat: Hearts.Seat, third_person: String) -> String:
	if not Hearts.is_learner(seat):
		return third_person
	match third_person:
		"has":
			return "have"
		"passes":
			return "pass"
		"held", "played":
			return third_person
	return third_person.trim_suffix("s")
