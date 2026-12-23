# SPDX-License-Identifier: MPL-2.0
class_name DuelRulesReference
extends RefCounted
## The rules of a two-player game as a page can show them: one entry for
## each idea, with the numbers of the rules in play and cards to look at.
## What the cards come to is worked out by the game's own counters.


static func entries(rules: DuelRules) -> Array[RuleReferenceEntry]:
	var found: Array[RuleReferenceEntry] = _rules_of(rules)
	if not found.is_empty():
		found.append_array(_ways_to_play(rules.game))
	return found


## What the characters go by, in two pages: what William does, and what
## Emily does beyond that. Advice comes from the same list.
static func _ways_to_play(game: Duel.GameId) -> Array[RuleReferenceEntry]:
	var basics: DuelProfile = DuelKit.profile(game, Duel.Character.WILLIAM)
	var further: DuelProfile = DuelKit.profile(game, Duel.Character.EMILY)
	for technique: DuelTechnique in basics.techniques():
		further = further.without(technique.key)
	return [
		RuleReferenceEntry.with_rows(
			&"ways_basic", "Ways to play: first habits", _ideas(basics), []
		),
		RuleReferenceEntry.with_rows(
			&"ways_further", "Ways to play: going further", _ideas(further), []
		),
	]


static func _ideas(profile: DuelProfile) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for technique: DuelTechnique in profile.techniques():
		parts.append("%s: %s" % [technique.title.to_upper(), technique.idea])
	return "\n\n".join(parts)


static func _rules_of(rules: DuelRules) -> Array[RuleReferenceEntry]:
	match rules.game:
		Duel.GameId.CRIBBAGE:
			return _cribbage(rules)
		Duel.GameId.GIN:
			return _gin(rules)
		Duel.GameId.CASSINO:
			return _cassino(rules)
	push_error("There is no rules page for game %d." % rules.game)
	return []


static func _row(heading: String, ids: String, result: String = "") -> RuleExample.Row:
	return RuleExample.Row.new(heading, ids, result)


## A hand of four with its starter last, counted.
static func _counted(heading: String, ids: String, is_crib: bool = false) -> RuleExample.Row:
	var row: RuleExample.Row = _row(heading, ids)
	var count: CribbageCount = CribbageCount.of(row.cards.slice(0, 4), row.cards[4], is_crib)
	row.result = count.spoken()
	return row


## Cards laid one after the other, with what the last one pegs.
static func _pegged(heading: String, ids: String) -> RuleExample.Row:
	var row: RuleExample.Row = _row(heading, ids)
	row.result = "%d: %s" % [CribbagePeg.total(row.cards), CribbagePeg.of(row.cards).text()]
	return row


static func _melded(heading: String, ids: String) -> RuleExample.Row:
	var row: RuleExample.Row = _row(heading, ids)
	var best: GinHand = GinHand.best(row.cards)
	row.result = "Deadwood %d" % best.deadwood
	return row


static func _cribbage(rules: DuelRules) -> Array[RuleReferenceEntry]:
	var target: int = rules.value(CribbageGame.TARGET)
	var found: Array[RuleReferenceEntry] = [
		RuleReferenceEntry.with_rows(
			&"race",
			"The race",
			(
				(
					"The first to %d points wins, and the match ends on that point, in the "
					+ "middle of a deal or a count if need be. The deal changes sides each time."
				)
				% target
			),
			[]
		),
		(
			RuleReferenceEntry
			. with_rows(
				&"crib",
				"The crib",
				(
					"Both sides get six cards, keep four and lay two away face down. Those four "
					+ "make the crib, a second hand that counts for the dealer. Fives, pairs and "
					+ "neighbors are generous cards: good in your own crib, dear in the other one."
				),
				[
					_row(
						"Good cards for your own crib",
						"5H 5C",
						"a pair already, and half of many fifteens"
					),
					_row(
						"Safer cards for the other crib", "KD 8S", "far apart: no run, no fifteen"
					),
				]
			)
		),
		RuleReferenceEntry.with_rows(
			&"starter",
			"The starter",
			(
				"Once the crib is laid away the next card of the stock is turned up. It counts "
				+ "as a fifth card in both hands and in the crib. If it is a jack the dealer "
				+ "scores 2 at once: two for his heels."
			),
			[_row("A jack turned up", "JD", "2 for the dealer")]
		),
		RuleReferenceEntry.with_rows(
			&"play",
			"The play",
			(
				"The side that did not deal lays a card first, then both take turns and add up. "
				+ "The count may not pass 31. A side with no card that fits says “go” and the "
				+ "other plays on. Whoever lays the last card under 31 scores 1, and the count "
				+ "starts again. An ace counts one and a picture card ten."
			),
			[_row("The count so far", "TC 8D KH", "28. Only a three or lower still fits.")]
		),
		(
			RuleReferenceEntry
			. with_rows(
				&"pegging",
				"Points in the play",
				(
					"A card scores with the cards laid just before it, whoever laid them. Making 15 "
					+ "or 31 is 2. A second card of a rank is 2, a third 6 and a fourth 12. The last "
					+ "three or more cards score 1 each when they make a run in any order."
				),
				[
					_pegged("Fifteen", "7S 8D"),
					_pegged("Three of a kind", "4C 4H 4S"),
					_pegged("A run, out of order", "3C 5D 4H"),
				]
			)
		),
		(
			RuleReferenceEntry
			. with_rows(
				&"count",
				"Counting a hand",
				(
					"After the play every hand is counted with the starter. Each group of cards "
					+ "that adds up to fifteen is 2, each pair 2, and each run a point for every "
					+ "card. A card may serve again and again. No hand is worth more than 29."
				),
				[
					_counted("Four cards and the starter", "7C 8D 8H 9S KD"),
					_counted("The best there is", "5C 5D 5H JS 5S"),
				]
			)
		),
		(
			RuleReferenceEntry
			. with_rows(
				&"extras",
				"Flush and nobs",
				(
					"Four cards of one suit in the hand are 4, and 5 when the starter matches. In "
					+ "the crib only all five count. A jack of the starter’s suit is 1: one for his "
					+ "nob."
				),
				[
					_counted("A flush of four", "2C 4C 6C 8C KD"),
					_counted("The jack of the starter’s suit", "2C 4D 8S JH KH"),
				]
			)
		),
		RuleReferenceEntry.with_rows(
			&"order",
			"Who counts first",
			(
				"The side that did not deal counts first, then the dealer’s hand, then the crib. "
				+ "Near the end of the race that decides matches."
			),
			[]
		),
	]
	if rules.value(CribbageGame.COUNTING) == CribbageGame.YOU_COUNT:
		found.append(
			RuleReferenceEntry.with_rows(
				&"you_count",
				"You count first",
				(
					"You say what your hand and your crib are worth before the table counts them. "
					+ "You score what they are really worth, whatever you said."
				),
				[]
			)
		)
	return found


static func _gin(rules: DuelRules) -> Array[RuleReferenceEntry]:
	var limit: int = rules.value(GinGame.LIMIT)
	var gin: int = GinGame.gin_bonus(rules)
	var undercut: int = GinGame.undercut_bonus(rules)
	var found: Array[RuleReferenceEntry] = [
		(
			RuleReferenceEntry
			. with_rows(
				&"melds",
				"Melds",
				(
					"Ten cards each. Three or four cards of a rank make a set, and three or more in "
					+ "a row in one suit make a run. An ace is low: it stands beside the two and "
					+ "never beside the king. A card belongs to one meld at a time."
				),
				[
					_melded("A set", "9C 9H 9S"),
					_melded("A run", "4D 5D 6D 7D"),
					_melded("No run: the ace is low", "QC KC AC"),
				]
			)
		),
		RuleReferenceEntry.with_rows(
			&"deadwood",
			"Deadwood",
			(
				"Cards in no meld are deadwood. An ace costs 1, a picture card 10 and the others "
				+ "what they say. The table always melds your hand in the cheapest way."
			),
			[_melded("The six fits the run or the set", "4H 5H 6H 6C 6D")]
		),
		RuleReferenceEntry.with_rows(
			&"turn",
			"A turn",
			(
				"Draw one card, then let one go. Draw the top of the pile, which the other side "
				+ "sees, or the top of the stock, which it does not. A card just taken from the "
				+ "pile may not go straight back."
			),
			[]
		),
		RuleReferenceEntry.with_rows(
			&"first_card",
			"The first card",
			(
				"The deal turns one card up. The side that did not deal may take it or pass, "
				+ "then the dealer may. If both pass, the first side draws from the stock."
			),
			[]
		),
	]
	if limit > 0:
		(
			found
			. append(
				(
					RuleReferenceEntry
					. with_rows(
						&"knock",
						"Knocking",
						(
							(
								"When you let a card go and the rest has %d deadwood or less, you may knock. "
								+ "Both hands are laid down. If yours has less deadwood you score the "
								+ "difference."
							)
							% limit
						),
						[_melded("Ready to knock", "3C 4C 5C 9D 9H 9S JH QH KH AS")]
					)
				)
			)
		)
		(
			found
			. append(
				(
					RuleReferenceEntry
					. with_rows(
						&"lay_off",
						"Laying off",
						(
							"After a knock the other side may add its loose cards to the knocker’s melds, "
							+ "and they no longer count against it."
						),
						[
							_row("The knocker’s run", "3C 4C 5C"),
							_row(
								"Loose cards of the other side",
								"6C 7C KD",
								"The six and seven go. The king costs 10."
							),
						]
					)
				)
			)
		)
		found.append(
			RuleReferenceEntry.with_rows(
				&"undercut",
				"The undercut",
				(
					(
						"If the other side ends level with the knocker or lower, it scores the "
						+ "difference and %d more. A knock with a high count is a risk."
					)
					% undercut
				),
				[]
			)
		)
	found.append(
		RuleReferenceEntry.with_rows(
			&"gin",
			"Gin",
			(
				(
					"No deadwood at all is gin. It scores the other side’s deadwood and %d more, "
					+ "and nothing may be laid off against it."
				)
				% gin
			),
			[_melded("Gin", "3C 4C 5C 9D 9H 9S TH JH QH KH")]
		)
	)
	found.append(
		RuleReferenceEntry.with_rows(
			&"end",
			"The end of a deal",
			(
				(
					"If two cards are left in the stock and nobody has knocked, the deal is void "
					+ "and the same side deals again. Otherwise the winner deals. The first to %s "
					+ "wins the match."
				)
				% DuelText.points(rules.value(GinGame.TARGET))
			),
			[]
		)
	)
	return found


static func _cassino(rules: DuelRules) -> Array[RuleReferenceEntry]:
	var sweeps: bool = rules.value(CassinoGame.SWEEPS) == 1
	var all_pictures: bool = rules.value(CassinoGame.PICTURES) == 1
	var found: Array[RuleReferenceEntry] = [
		(
			RuleReferenceEntry
			. with_rows(
				&"points",
				"What counts",
				(
					"Cards you take are scored at the end of the deal. Most cards is 3 points and "
					+ "most spades 1. When both sides are level nobody gets those."
				),
				[
					_row("Big Cassino", "TD", "2 points"),
					_row("Little Cassino", "2S", "1 point"),
					_row("Every ace", "AC AD AH AS", "1 point each"),
				]
			)
		),
		(
			RuleReferenceEntry
			. with_rows(
				&"take",
				"Taking cards",
				(
					"Play one card a turn. It takes cards of its own rank, and groups of cards that "
					+ "add up to it, as many at once as there are. Your card goes to your pile with "
					+ "them. An ace counts one."
				),
				[
					_row("On the table", "8S 3H 5D 2C"),
					_row("Your card", "8H", "takes the eight, and the three with the five"),
				]
			)
		),
		RuleReferenceEntry.with_rows(
			&"pictures",
			"Picture cards",
			(
				"Jacks, queens and kings have no number. They are part of no sum and no build, "
				+ (
					"and take every card of their own rank."
					if all_pictures
					else "and take one card of their own rank at a time."
				)
			),
			[_row("Your card and the table", "QH QS", "a queen for a queen")]
		),
		(
			RuleReferenceEntry
			. with_rows(
				&"build",
				"Building",
				(
					"Put a card on others so that together they make a number you hold, and say the "
					+ "number. On your next turn you may take them all with it. The other side may "
					+ "too, if it holds that number. A build is only taken whole."
				),
				[
					_row("Your cards", "3H 8C"),
					_row(
						"The three goes on a five", "5D 3H", "a build of 8, for the eight you keep"
					),
				]
			)
		),
		(
			RuleReferenceEntry
			. with_rows(
				&"raise",
				"Changing a build",
				(
					"A build of one group may be raised with a card from the hand, by either side, "
					+ "to another number that side holds. Either side may also add a card or a "
					+ "group that makes the same number, if it keeps a card that takes the build. "
					+ "A build of several groups can no longer be raised. Whoever changed a build "
					+ "last owns it."
				),
				[
					_row("An ace on a build of 8", "5D 3H AS", "a build of 9 now"),
					_row("A seven and an ace added", "5D 3H 7C AS", "still 8, and fixed"),
				]
			)
		),
		RuleReferenceEntry.with_rows(
			&"leave",
			"Leaving a card",
			(
				"If you take nothing and build nothing, your card stays on the table. While you "
				+ "own a build you may not leave a card, and you must keep the card that takes it."
			),
			[]
		),
	]
	if sweeps:
		found.append(
			RuleReferenceEntry.with_rows(
				&"sweep",
				"A sweep",
				"Take everything on the table at once and you score 1 point for a sweep.",
				[]
			)
		)
	(
		found
		. append(
			(
				RuleReferenceEntry
				. with_rows(
					&"end",
					"New cards and the end",
					(
						(
							"When both hands are empty each side gets four more cards. The table gets none. "
							+ "After the last hand, whoever took cards last also gets what is left. The first "
							+ "to %s wins the match. If both are level there, play goes on."
						)
						% DuelText.points(rules.value(CassinoGame.TARGET))
					),
					[]
				)
			)
		)
	)
	return found
