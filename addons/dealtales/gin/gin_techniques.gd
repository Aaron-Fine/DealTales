# SPDX-License-Identifier: MPL-2.0
class_name GinTechniques
extends RefCounted
## The ideas the three characters play Gin Rummy by, in points of the
## game, which are also points of deadwood. docs/duel-games.md says where
## each comes from and what it was measured to be worth.


static func profile(character: Duel.Character) -> DuelProfile:
	var made: DuelProfile = (
		DuelProfile
		. new(Duel.GameId.GIN)
		. with_technique(TakeForAMeld.new())
		. with_technique(CheapHand.new())
	)
	match character:
		Duel.Character.JAMES:
			return made.with_technique(KnockAtOnce.new())
		Duel.Character.WILLIAM:
			return made.with_technique(KeepPartners.new()).with_technique(KnockWhenCheap.new())
	return (
		made
		. with_technique(KeepPartners.new(), 0.5)
		. with_technique(LiveCards.new())
		. with_technique(WhatTheyPickUp.new())
		. with_technique(DeadCards.new())
		. with_technique(ReadTheKnock.new())
	)


class TakeForAMeld:
	extends DuelTechnique

	func _init() -> void:
		key = &"take_meld"
		title = "Take only what makes a meld"
		idea = (
			"A card from the pile tells the other side what you collect. Take it when it "
			+ "completes a meld, and draw from the stock otherwise."
		)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		if move.kind != GinGame.TAKE:
			return 0.0
		return -10.0 if (outlook as GinOutlook).gain().is_empty() else 10.0

	func explain(outlook: DuelOutlook, move: DuelMove, _instead: DuelMove) -> DuelChoice:
		var here: GinOutlook = outlook as GinOutlook
		if not here.is_draw():
			return null
		var top: PlayingCard = here.seen.top()
		var card: String = DuelText.capital(HeartsRuleText.card_phrase(top))
		if move.kind == GinGame.TAKE:
			var meld: Array[PlayingCard] = here.gain()
			if meld.is_empty():
				return null
			var choice: DuelChoice = because(
				move, "%s makes a meld: %s." % [card, DuelText.list(meld)]
			)
			choice.cards = meld
			return choice
		var with_top: GinHand = GinHand.best(DuelGame.with_card(here.seen.hand, top))
		if with_top.meld_of(top).is_empty():
			return because(
				move,
				"%s completes no meld, and taking it would show what this hand is after." % card,
				&"leave_card"
			)
		return because(
			move, "%s would make a meld but leave the hand no cheaper." % card, &"leave_card"
		)


class CheapHand:
	extends DuelTechnique

	func _init() -> void:
		key = &"dearest_loose"
		title = "Let the dearest loose card go"
		idea = "Loose cards cost their pips if the deal ends now, so the high ones go first."

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var left: GinDiscard = (outlook as GinOutlook).discard(move)
		if left == null:
			return 0.0
		return -left.deadwood - (0.01 if left.in_meld else 0.0)

	func explain(outlook: DuelOutlook, move: DuelMove, _instead: DuelMove) -> DuelChoice:
		var left: GinDiscard = (outlook as GinOutlook).discard(move)
		if left == null or move.kind == GinGame.KNOCK:
			return null
		if left.in_meld:
			return because(
				move, "Every card is in a meld. This one can be spared.", &"spare_of_meld"
			)
		return because(
			move,
			(
				"%s is in no meld and costs %d."
				% [DuelText.capital(HeartsRuleText.card_phrase(left.card)), left.pips()]
			)
		)


class KeepPartners:
	extends DuelTechnique
	const PER_PARTNER: float = 3.0

	func _init() -> void:
		key = &"no_partner"
		title = "Keep cards with a partner"
		idea = (
			"Two of a rank, or two near each other in a suit, are halfway to a meld. The card "
			+ "with no partner goes first."
		)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var left: GinDiscard = (outlook as GinOutlook).discard(move)
		if left == null or move.kind == GinGame.KNOCK:
			return 0.0
		return -PER_PARTNER * left.partners((outlook as GinOutlook).seen.hand)

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		var left: GinDiscard = (outlook as GinOutlook).discard(move)
		if left == null or instead == null or move.kind == GinGame.KNOCK or left.in_meld:
			return null
		return because(
			move,
			(
				"%s has %s here to grow a meld with, and it costs %d."
				% [
					DuelText.capital(HeartsRuleText.card_phrase(left.card)),
					DuelText.count_of(left.partners((outlook as GinOutlook).seen.hand), "partner"),
					left.pips()
				]
			)
		)


## Weighs only the cheapest few discards, since every one of them asks for
## the best arrangement of some forty hands.
class LiveCards:
	extends DuelTechnique
	const WEIGHED: int = 4
	const PER_CARD: float = 0.9

	func _init() -> void:
		key = &"most_helped"
		title = "Count the cards that still help"
		idea = (
			"Of the cards you have not seen, count those that would join a meld, and keep the "
			+ "hand with the most. A card already in the pile helps nobody."
		)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: GinOutlook = outlook as GinOutlook
		var left: GinDiscard = here.discard(move)
		if left == null or move.kind == GinGame.KNOCK:
			return 0.0
		if here.discards.find(left) >= WEIGHED:
			return -100.0
		return PER_CARD * here.helpers(left)

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		var here: GinOutlook = outlook as GinOutlook
		var left: GinDiscard = here.discard(move)
		if left == null or instead == null or move.kind == GinGame.KNOCK or left.in_meld:
			return null
		return because(
			move,
			(
				"Without %s, %s would still help this hand."
				% [
					HeartsRuleText.card_phrase(left.card),
					DuelText.count_of(here.helpers(left), "unseen card")
				]
			)
		)


class WhatTheyPickUp:
	extends DuelTechnique
	const PER_CARD: float = 2.0

	func _init() -> void:
		key = &"what_they_pick_up"
		title = "Watch what they pick up"
		idea = "Do not let go a card that goes with one the other side took from the pile."

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: GinOutlook = outlook as GinOutlook
		var left: GinDiscard = here.discard(move)
		if left == null or move.kind == GinGame.KNOCK:
			return 0.0
		return -PER_CARD * left.danger(here.seen)

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		var here: GinOutlook = outlook as GinOutlook
		if instead == null or here.is_draw() or move.kind == GinGame.KNOCK:
			return null
		if here.discard(instead).danger(here.seen) <= here.discard(move).danger(here.seen):
			return null
		return because(
			move,
			(
				"%s goes with what the other side has picked up, so it stays."
				% DuelText.capital(HeartsRuleText.card_phrase(instead.card))
			)
		)


## Early on the other side can use nearly anything and the cheap hand comes
## first. Late in the deal its hand is nearly made, and what it can still
## use matters more.
class DeadCards:
	extends DuelTechnique
	const PER_MELD: float = 0.7

	func _init() -> void:
		key = &"dead_cards"
		title = "Late on, let go what nobody can use"
		idea = (
			"A card is dead when the cards it would meld with are gone or in your own hand. The "
			+ "longer the deal lasts, the more a dead card is worth letting go."
		)

	func matters(outlook: DuelOutlook) -> float:
		return (outlook as GinOutlook).stage()

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: GinOutlook = outlook as GinOutlook
		var left: GinDiscard = here.discard(move)
		if left == null or move.kind == GinGame.KNOCK:
			return 0.0
		return -PER_MELD * left.uses_for_other(here.seen)

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		var here: GinOutlook = outlook as GinOutlook
		if instead == null or here.is_draw() or move.kind == GinGame.KNOCK:
			return null
		var left: GinDiscard = here.discard(move)
		var uses: int = left.uses_for_other(here.seen)
		if uses >= here.discard(instead).uses_for_other(here.seen):
			return null
		var card: String = DuelText.capital(HeartsRuleText.card_phrase(left.card))
		if uses == 0:
			return because(move, "%s can make no meld for the other side any more." % card)
		return because(
			move,
			(
				"%s gives the other side less to work with than %s would."
				% [card, HeartsRuleText.card_phrase(instead.card)]
			)
		)


## What the three ways to knock share: gin always goes down, and else the
## cheapest hand does once it costs no more than [method enough].
@abstract class Knock:
	extends DuelTechnique
	const SURE: float = 100.0

	@abstract func enough(here: GinOutlook) -> int

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		if move.kind != GinGame.KNOCK:
			return 0.0
		var here: GinOutlook = outlook as GinOutlook
		var left: int = here.discard(move).deadwood
		if left == 0:
			return SURE * 2.0
		return SURE if left <= enough(here) else -SURE

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		var here: GinOutlook = outlook as GinOutlook
		if here.is_draw():
			return null
		if move.kind != GinGame.KNOCK:
			if instead == null or instead.kind != GinGame.KNOCK:
				return null
			return because(move, _wait_words(here, here.discard(instead).deadwood), &"wait")
		var left: int = here.discard(move).deadwood
		var words: String = "Nothing is left loose. That is gin."
		if left > 0:
			words = (
				"The loose cards cost only %d. Knocking now gives the other side no more turns."
				% left
			)
		var choice: DuelChoice = because(move, words, &"gin" if left == 0 else &"knock")
		choice.notable = true
		return choice

	func _wait_words(_here: GinOutlook, left: int) -> String:
		return "A knock with %d would be undercut too easily by now." % left


class KnockAtOnce:
	extends Knock

	func _init() -> void:
		key = &"knock_at_once"
		title = "Knock as soon as you may"
		idea = "An early knock catches the other side with a hand full of loose cards."

	func enough(here: GinOutlook) -> int:
		return here.seen.limit


class KnockWhenCheap:
	extends Knock
	## Draws from the stock after which a dear knock is refused.
	const EARLY: int = 14
	const CHEAP: int = 6
	## From here on the deal may end before the next turn, and any knock that
	## may win is better than no score.
	const LAST_TURNS: int = 4

	func _init() -> void:
		key = &"knock_when_cheap"
		title = "Later, knock only with a cheap hand"
		idea = (
			"The longer a deal lasts, the less the other side has loose. What wins early is "
			+ "undercut late."
		)

	func enough(here: GinOutlook) -> int:
		if here.seen.stock_count <= LAST_TURNS:
			return here.seen.limit
		var gone: int = GinOutlook.FULL_STOCK - here.seen.stock_count
		return here.seen.limit if gone < EARLY else mini(here.seen.limit, CHEAP)


## Moves the line of [KnockWhenCheap] by what the other side has shown and
## by the score of the match.
class ReadTheKnock:
	extends KnockWhenCheap
	## A knock is worth more often than it looks: these are looser than the
	## line above, and measured better.
	const LATE: int = 20
	const STILL_CHEAP: int = 8
	const LESS: int = 3

	func _init() -> void:
		super()
		key = &"read_the_knock"
		title = "Read the table before you knock"
		idea = (
			"Somebody who took several cards from the pile has melds and little loose, so knock "
			+ "with less. When a gin would win them the match, end the deal as soon as you can."
		)

	func enough(here: GinOutlook) -> int:
		if here.seen.stock_count <= LAST_TURNS or _must_stop(here):
			return here.seen.limit
		var gone: int = GinOutlook.FULL_STOCK - here.seen.stock_count
		var usual: int = here.seen.limit if gone < LATE else mini(here.seen.limit, STILL_CHEAP)
		return usual - LESS if here.seen.other_took.size() >= 2 else usual

	func _wait_words(here: GinOutlook, left: int) -> String:
		if here.seen.other_took.size() >= 2:
			return (
				"The other side took %s from the pile, so a knock with %d could be undercut."
				% [DuelText.count_of(here.seen.other_took.size(), "card"), left]
			)
		return super(here, left)

	## The other side is close enough to win with one good deal.
	static func _must_stop(here: GinOutlook) -> bool:
		var theirs: int = here.seen.scores[Duel.other(here.seen.side)]
		return here.seen.target - theirs <= 25 and here.seen.target > 25
