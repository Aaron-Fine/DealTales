# SPDX-License-Identifier: MPL-2.0
class_name DuelLessons
extends RefCounted
## What the table explains the first time it matters, one idea at a time.
##
## A key is the game and the moment: [code]intro[/code] once the first
## cards lie, [code]turn_x[/code] before the learner's turn in phase x or
## when x is open, and [code]after_x[/code] when an event of kind x was
## shown. Numbers come from the rules in play.

const TEXTS: Dictionary[StringName, String] = {
	&"cribbage_intro":
	(
		"Cribbage is a race around a board to {target}. You score for cards that add up to "
		+ "fifteen (picture cards count ten, an ace one), for pairs, and for runs like 6-7-8."
	),
	&"cribbage_turn_lay_away":
	(
		"Six cards each. Keep the four that score best together. The two you lay away go to "
		+ "the crib, an extra hand for the dealer. In your own crib fives and pairs help you. "
		+ "In the other player’s crib they help the other player."
	),
	&"cribbage_after_cut":
	"The card turned up is the starter. It belongs to every hand when they are counted.",
	&"cribbage_turn_play":
	(
		"Now the play. Lay a card and add it to the count, which may not pass 31. Make the "
		+ "count 15, or a pair or a run with the cards just before yours, and you score at once."
	),
	&"cribbage_after_peg":
	(
		"Points are pegged as they fall. Fifteen or 31 is worth 2, a pair 2, three of a kind "
		+ "6, and a run a point for each card, in whatever order its cards came."
	),
	&"cribbage_after_says_go":
	(
		"“Go” means no card fits under 31. The other player goes on while they can and scores 1 "
		+ "for the last card before the count starts again."
	),
	&"cribbage_after_show":
	(
		"Hands are counted with the starter, the dealer’s last. Every group that adds to "
		+ "fifteen is 2, every pair 2 and every run its length. One card may serve in many of "
		+ "them."
	),
	&"cribbage_turn_show":
	(
		"You count first. Look for fifteens, then runs, then pairs. The table then counts "
		+ "with you, and what the hand is really worth is what you score."
	),
	&"gin_intro":
	(
		"Gather melds: three or four of a rank, or a run of three or more in one suit. The rest "
		+ "is deadwood: a picture card costs ten, an ace one. Get yours to {limit} or less and you "
		+ "may knock to end the deal. The lower deadwood scores. {first_to}"
	),
	&"gin_turn_upcard":
	(
		"The deal starts with one card turned up. Take it if it helps you, or pass. If both "
		+ "players pass, the first draw comes from the stock."
	),
	&"gin_turn_draw":
	(
		"A turn is a draw and a discard. The pile shows what you get and tells the other player "
		+ "what you want. The stock does neither."
	),
	&"gin_turn_discard":
	(
		"Eleven cards, so one must go. Your melds stand together on the left and the deadwood "
		+ "on the right with what it costs."
	),
	&"gin_turn_knock":
	(
		"Your loose cards could cost {limit} or less now, so you may knock: discard, lay your "
		+ "hand down and end the deal. The lower deadwood scores the difference. If the other "
		+ "player ends with as little or less, they score instead."
	),
	&"gin_after_knock":
	(
		"After a knock the other player may lay loose cards off on the knocker’s melds before "
		+ "they are counted. If they end with as little deadwood or less, that is an undercut "
		+ "and they score instead."
	),
	&"gin_after_gin":
	(
		"Gin is a hand with no deadwood at all. It earns {gin} more, and nothing may be laid "
		+ "off against it."
	),
	&"gin_after_void": "The stock is never played out. With two cards left the deal is given up.",
	&"cassino_intro":
	(
		"In Cassino you fish cards off the table. Taking the most cards is worth 3 points and "
		+ "the most spades 1. The ten of diamonds is worth 2, and the two of spades and each ace 1. "
		+ "{first_to}"
	),
	&"cassino_turn_play":
	(
		"Each turn you play one card. Choose it, then choose what it takes: a card of the "
		+ "same rank, or cards that add up to it. If nothing fits, leave it on the table."
	),
	&"cassino_turn_take_sum":
	(
		"Look at the sums. One of your cards can take several cards at once, as long as each "
		+ "group adds up to it. An ace counts one. Picture cards have no number and only match "
		+ "their own rank."
	),
	&"cassino_turn_build":
	(
		"You could also build: put a card on others so that they add up to a card you keep, "
		+ "and take them all with it next turn. It is safe unless the other player "
		+ "holds that number too, or raises it with a card from their hand."
	),
	&"cassino_after_build":
	(
		"A build can only be taken whole, by a card of its number. While you own one you may "
		+ "not leave a card on the table."
	),
	&"cassino_after_sweep":
	(
		"That was a sweep: every card on the table taken at once. It is worth a point, so think "
		+ "twice before you leave a table that one card can clear."
	),
	&"cassino_after_new_cards":
	(
		"New cards go to the hands only. The table gets no more, so every card left there is "
		+ "one that somebody chose to leave."
	),
	&"cassino_after_last_cards":
	(
		"When the last card is played, whoever took cards last also gets what lies on the "
		+ "table. That is not a sweep."
	),
}


## The lesson with its numbers filled in, or nothing for a moment that
## has none.
static func text(key: StringName, rules: DuelRules) -> String:
	var words: String = TEXTS.get(key, "")
	if words.is_empty():
		return ""
	var numbers: Dictionary[String, String] = {}
	if rules.game == Duel.GameId.CRIBBAGE:
		numbers["target"] = str(rules.value(CribbageGame.TARGET))
	elif rules.game == Duel.GameId.GIN:
		numbers["limit"] = str(rules.value(GinGame.LIMIT))
		numbers["gin"] = str(GinGame.gin_bonus(rules))
		numbers["first_to"] = first_to(rules.value(GinGame.TARGET))
	elif rules.game == Duel.GameId.CASSINO:
		numbers["first_to"] = first_to(rules.value(CassinoGame.TARGET))
	return words.format(numbers)


## How a match is won. A target of one point is a match of one deal.
static func first_to(target: int) -> String:
	if target <= 1:
		return "One deal decides the match."
	return "The first to %d points wins the match." % target
