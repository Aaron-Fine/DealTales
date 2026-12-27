# SPDX-License-Identifier: MPL-2.0
class_name HeartsRuleText
extends RefCounted
## Factual card names and rule text built from rule results.
##
## Adapters and tests share these strings, so focus text, restriction text
## and scoring text cannot drift from the evaluation. Point values come from
## the results, never from constants. Character dialogue is not here. A line
## presenter resolves that from line keys.

const RANK_NAMES: Dictionary[PlayingCard.Rank, String] = {
	PlayingCard.Rank.TWO: "two",
	PlayingCard.Rank.THREE: "three",
	PlayingCard.Rank.FOUR: "four",
	PlayingCard.Rank.FIVE: "five",
	PlayingCard.Rank.SIX: "six",
	PlayingCard.Rank.SEVEN: "seven",
	PlayingCard.Rank.EIGHT: "eight",
	PlayingCard.Rank.NINE: "nine",
	PlayingCard.Rank.TEN: "ten",
	PlayingCard.Rank.JACK: "jack",
	PlayingCard.Rank.QUEEN: "queen",
	PlayingCard.Rank.KING: "king",
	PlayingCard.Rank.ACE: "ace",
}

const SUIT_NAMES: Dictionary[PlayingCard.Suit, String] = {
	PlayingCard.Suit.CLUBS: "clubs",
	PlayingCard.Suit.DIAMONDS: "diamonds",
	PlayingCard.Suit.SPADES: "spades",
	PlayingCard.Suit.HEARTS: "hearts",
}

const SUIT_SINGULAR: Dictionary[PlayingCard.Suit, String] = {
	PlayingCard.Suit.CLUBS: "club",
	PlayingCard.Suit.DIAMONDS: "diamond",
	PlayingCard.Suit.SPADES: "spade",
	PlayingCard.Suit.HEARTS: "heart",
}

const SUIT_SYMBOLS: Dictionary[PlayingCard.Suit, String] = {
	PlayingCard.Suit.CLUBS: "♣",
	PlayingCard.Suit.DIAMONDS: "♦",
	PlayingCard.Suit.SPADES: "♠",
	PlayingCard.Suit.HEARTS: "♥",
}

## Reasons whose short text needs no suit.
const REASON_TEXTS: Dictionary[Hearts.RuleReason, String] = {
	Hearts.RuleReason.OPEN_LEAD: "Any card may lead.",
	Hearts.RuleReason.NOT_YOUR_TURN: "Not this seat's turn.",
	Hearts.RuleReason.MUST_LEAD_TWO_OF_CLUBS: "The two of clubs leads first.",
	Hearts.RuleReason.LEADS_TWO_OF_CLUBS: "Leads the first trick.",
	Hearts.RuleReason.ONLY_PENALTY_CARDS: "Nothing but hearts or the queen of spades in hand.",
	Hearts.RuleReason.HEARTS_NOT_BROKEN: "No heart has been played yet.",
	Hearts.RuleReason.HEARTS_OR_QUEEN_NOT_PLAYED:
	"No heart or queen of spades has been played yet.",
	Hearts.RuleReason.ONLY_HEARTS_TO_LEAD: "Only hearts in hand.",
	Hearts.RuleReason.ONLY_HEARTS_OR_QUEEN_TO_LEAD:
	"Only hearts, or hearts and the queen of spades, in hand.",
	Hearts.RuleReason.QUEEN_MAY_LEAD: "May lead.",
	Hearts.RuleReason.OPEN_LEAD_NOT_HEARTS: "May lead. Hearts may not lead yet.",
}

## What to do instead, for refusals that need no suit.
const RESTRICTION_TEXTS: Dictionary[Hearts.RuleReason, String] = {
	Hearts.RuleReason.MUST_LEAD_TWO_OF_CLUBS: "The two of clubs starts the hand. Play it.",
	Hearts.RuleReason.NO_PENALTY_ON_FIRST_TRICK:
	"Hearts and the queen of spades stay out of the first trick. Play another card.",
	Hearts.RuleReason.HEARTS_NOT_BROKEN:
	"A heart may not lead until a heart has been played. Lead another suit.",
	Hearts.RuleReason.HEARTS_OR_QUEEN_NOT_PLAYED:
	(
		"A heart may not lead until a heart or the queen of spades has been played."
		+ " Lead another suit."
	),
}

const POINTS_COUNT_AGAINST: String = "Points count against whoever takes them."


static func rank_name(rank: PlayingCard.Rank) -> String:
	return RANK_NAMES[rank]


static func suit_name(suit: PlayingCard.Suit) -> String:
	return SUIT_NAMES[suit]


## "Four of spades". The readable name a focused card exposes.
static func card_name(card: PlayingCard) -> String:
	return "%s of %s" % [rank_name(card.rank).capitalize(), suit_name(card.suit)]


## "the four of spades", for use inside a sentence.
static func card_phrase(card: PlayingCard) -> String:
	return "the %s of %s" % [rank_name(card.rank), suit_name(card.suit)]


## "4♠". A compact index label.
static func card_label(card: PlayingCard) -> String:
	var rank_text: String = PlayingCard.RANK_CODES[card.rank - PlayingCard.Rank.TWO]
	if card.rank == PlayingCard.Rank.TEN:
		rank_text = "10"
	return rank_text + SUIT_SYMBOLS[card.suit]


## "Can play" or "Cannot play".
static func playability(result: RuleResult) -> String:
	return "Can play" if result.allowed else "Cannot play"


## The short reason attached to a card, for example "Follow clubs."
static func reason_text(result: RuleResult) -> String:
	if REASON_TEXTS.has(result.reason):
		return REASON_TEXTS[result.reason]
	match result.reason:
		Hearts.RuleReason.FOLLOWS_SUIT:
			return "Follows %s." % suit_name(result.led_suit)
		Hearts.RuleReason.MUST_FOLLOW:
			return "Follow %s." % suit_name(result.led_suit)
		Hearts.RuleReason.VOID_IN_LED_SUIT:
			return "No %s in hand." % suit_name(result.led_suit)
		Hearts.RuleReason.NO_PENALTY_ON_FIRST_TRICK:
			return _first_trick_text(result.card)
	return "Not in this hand."


## "Four of spades. Cannot play. Follow clubs." Name, playability and
## restriction in words, so nothing depends on color.
static func card_description(result: RuleResult) -> String:
	return "%s. %s. %s" % [card_name(result.card), playability(result), reason_text(result)]


## The explanation shown when a play is refused. Empty for an allowed play.
static func restriction_text(result: RuleResult) -> String:
	if result.allowed:
		return ""
	if result.reason == Hearts.RuleReason.MUST_FOLLOW:
		var suit: String = suit_name(result.led_suit)
		return "%s were led. Play one of your %s." % [suit.capitalize(), suit]
	if RESTRICTION_TEXTS.has(result.reason):
		return RESTRICTION_TEXTS[result.reason]
	return reason_text(result)


## "The king of clubs was the highest club."
static func winner_text(result: TrickResult) -> String:
	return (
		"%s was the highest %s."
		% [_sentence_start(card_phrase(result.winning_card)), SUIT_SINGULAR[result.led_suit]]
	)


## One sentence per penalty card, using the values the trick was scored with.
static func penalty_text(result: TrickResult) -> String:
	var cards: Array[PlayingCard] = result.penalty_cards
	var values: Array[int] = result.penalty_values
	if cards.is_empty():
		return "No penalty cards were played."
	var sentences: PackedStringArray = PackedStringArray()
	for index: int in range(cards.size()):
		sentences.append(
			"%s adds %s." % [_sentence_start(card_phrase(cards[index])), points_text(values[index])]
		)
	if cards.size() > 1:
		sentences.append("The trick costs %s." % points_text(result.points))
	return " ".join(sentences)


## Winner sentence followed by the penalty sentences. When the trick cost
## anything, a last sentence says who bears it. It states the scoring rule
## and does not judge the play.
static func trick_summary(result: TrickResult) -> String:
	var summary: String = "%s %s" % [winner_text(result), penalty_text(result)]
	if result.points > 0:
		summary += " " + POINTS_COUNT_AGAINST
	return summary


## The objective as plain facts. A presenter shows this when no line is
## authored for it.
static func objective_text(heart_points: int, queen_points: int) -> String:
	return (
		"Lowest score wins. Each heart costs %s. The queen of spades costs %s."
		% [points_text(heart_points), points_text(queen_points)]
	)


## One short line a table can keep in view while the learner decides.
static func goal_reminder(heart_points: int, queen_points: int) -> String:
	return (
		"Lowest score wins. Hearts cost %d, the queen of spades costs %d."
		% [heart_points, queen_points]
	)


## "1 point" or "13 points".
static func points_text(points: int) -> String:
	return "1 point" if points == 1 else "%d points" % points


## The bar is on the card itself, whatever it costs under the ruleset.
static func _first_trick_text(card: PlayingCard) -> String:
	var kept_out: String = (
		"The queen of spades stays" if card.is_queen_of_spades() else "Hearts stay"
	)
	return "%s out of the first trick." % kept_out


static func _sentence_start(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)
