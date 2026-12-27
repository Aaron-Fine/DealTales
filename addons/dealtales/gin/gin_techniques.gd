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
			return made.with_technique(KnockAtOnce.new()).with_technique(ChaseGin.new())
		Duel.Character.WILLIAM:
			return made.with_technique(KeepPartners.new()).with_technique(KnockWhenCheap.new())
	return (
		made
		. with_technique(KeepPartners.new(), 0.5)
		. with_technique(LiveCards.new())
		. with_technique(LighterHand.new())
		. with_technique(WhatTheyPickUp.new())
		. with_technique(DeadCards.new())
		. with_technique(Echo.new())
		. with_technique(ReadTheKnock.new())
	)


class TakeForAMeld:
	extends DuelTechnique

	func _init() -> void:
		key = &"take_meld"
		title = "Take only what makes a meld"
		idea = (
			"A card from the pile tells the other player what you collect. Take it when it "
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
				"%s completes no meld, and taking it would show what this hand needs." % card,
				&"leave_card"
			)
		return because(
			move, "%s would make a meld but leave the hand no cheaper." % card, &"leave_card"
		)


class CheapHand:
	extends DuelTechnique

	func _init() -> void:
		key = &"dearest_loose"
		title = "Discard the costliest loose card"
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
		if left == null:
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


## A card that helps needs turns to arrive, so it counts for most at the
## start and for nothing after some fifteen draws. The bots of Maravich,
## Neller and Neller, cited in docs/provenance.md, were the better for the same.
class LiveCards:
	extends DuelTechnique
	const PER_CARD: float = 2.0
	const LAST: float = 15.0

	func _init() -> void:
		key = &"most_helped"
		title = "Count the cards that still help"
		idea = (
			"Of the cards you have not seen, count those that would join a meld, and early on "
			+ "keep the hand with the most. A card already in the pile helps nobody."
		)

	func matters(outlook: DuelOutlook) -> float:
		return maxf(0.0, 1.0 - (outlook as GinOutlook).turns() / LAST)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: GinOutlook = outlook as GinOutlook
		var left: GinDiscard = here.discard(move)
		if left == null:
			return 0.0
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


## The end of the deal comes nearer with every draw, and with it the bill
## for what is loose.
class LighterHand:
	extends DuelTechnique
	const PER_TURN: float = 0.16

	func _init() -> void:
		key = &"lighter_hand"
		title = "Get lighter as the deal goes on"
		idea = (
			"Early you can hold a high pair and hope. With every draw the end comes nearer, so "
			+ "later the costly cards go, hope or not."
		)

	func matters(outlook: DuelOutlook) -> float:
		return PER_TURN * (outlook as GinOutlook).turns()

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var left: GinDiscard = (outlook as GinOutlook).discard(move)
		if left == null:
			return 0.0
		return -left.deadwood

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		var here: GinOutlook = outlook as GinOutlook
		if instead == null or here.is_draw() or move.kind == GinGame.KNOCK:
			return null
		var saved: int = here.discard(instead).deadwood - here.discard(move).deadwood
		if saved <= 0 or here.discard(move).in_meld:
			return null
		return because(
			move,
			(
				(
					"The deal may end any turn now. Without %s the loose cards cost %d less than "
					+ "without %s."
				)
				% [
					HeartsRuleText.card_phrase(move.card),
					saved,
					HeartsRuleText.card_phrase(instead.card)
				]
			)
		)


class WhatTheyPickUp:
	extends DuelTechnique
	const PER_CARD: float = 2.0

	func _init() -> void:
		key = &"what_they_pick_up"
		title = "Watch what they pick up"
		idea = "Do not discard a card that goes with one the other player took from the pile."

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: GinOutlook = outlook as GinOutlook
		var left: GinDiscard = here.discard(move)
		if left == null:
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
				"%s goes with what the other player has picked up, so it stays."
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
		title = "Late on, discard what nobody can use"
		idea = (
			"A card is dead when the cards it would meld with are gone or in your own hand. The "
			+ "longer the deal lasts, the better a dead card is to discard."
		)

	func matters(outlook: DuelOutlook) -> float:
		return (outlook as GinOutlook).stage()

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: GinOutlook = outlook as GinOutlook
		var left: GinDiscard = here.discard(move)
		if left == null:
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
			return because(move, "%s can no longer make a meld for the other player." % card)
		return because(
			move,
			(
				"%s gives the other player less to work with than %s would."
				% [card, HeartsRuleText.card_phrase(instead.card)]
			)
		)


class Echo:
	extends DuelTechnique
	const WORTH: float = 1.5

	func _init() -> void:
		key = &"echo"
		title = "Echo what they discard"
		idea = (
			"Somebody who throws a nine is not collecting nines. Another nine is one of the "
			+ "safer cards to throw after it."
		)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: GinOutlook = outlook as GinOutlook
		var left: GinDiscard = here.discard(move)
		if left == null:
			return 0.0
		return WORTH if left.is_echo(here.seen) else 0.0

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		var here: GinOutlook = outlook as GinOutlook
		if instead == null or here.is_draw() or move.kind == GinGame.KNOCK:
			return null
		if not here.discard(move).is_echo(here.seen):
			return null
		return because(
			move,
			(
				"The other player discarded %s, so %s is not likely to help them."
				% [
					HeartsRuleText.card_phrase(_thrown(here.seen, move.card)),
					HeartsRuleText.card_phrase(move.card)
				]
			)
		)

	static func _thrown(seen: GinView, card: PlayingCard) -> PlayingCard:
		for each: PlayingCard in seen.other_let_go:
			if each.rank == card.rank:
				return each
		return card


## What the three ways to knock share: gin always goes down, and else the
## cheapest hand does once it costs no more than [method enough]. The other
## ideas value a knock like the same card let go, so this one alone decides
## between the two, and says why.
@abstract class Knock:
	extends DuelTechnique
	const SURE: float = 1000.0
	const PER_LOOSE: float = 20.0

	@abstract func enough(here: GinOutlook) -> int

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		if move.kind != GinGame.KNOCK:
			return 0.0
		var here: GinOutlook = outlook as GinOutlook
		var left: int = here.discard(move).deadwood
		if left == 0:
			return SURE * 2.0
		return SURE - PER_LOOSE * left if left <= enough(here) else -SURE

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
				"The loose cards cost only %d. Knocking now gives the other player no more turns."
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
		idea = "An early knock catches the other player with a hand full of loose cards."

	func enough(here: GinOutlook) -> int:
		return here.seen.limit


class ChaseGin:
	extends DuelTechnique

	func _init() -> void:
		key = &"chase_gin"
		title = "Gamble on gin"
		idea = "With at least two ways to finish and stock to spare, risk an extra turn for gin."

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: GinOutlook = outlook as GinOutlook
		if move.kind != GinGame.KNOCK or here.seen.stock_count < 8:
			return 0.0
		var after: GinDiscard = here.discard(move)
		if after.deadwood > 0 and here.finishers(here.discards[0]) >= 2:
			return -Knock.SURE * 2.0
		return 0.0

	func explain(_outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		if instead == null or instead.kind != GinGame.KNOCK or move.kind != GinGame.DISCARD:
			return null
		return because(move, "I would risk another draw for a chance at gin.", &"wait")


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
			"The longer a deal lasts, the less the other player has loose. What wins early is "
			+ "undercut late."
		)

	func enough(here: GinOutlook) -> int:
		if here.seen.stock_count <= LAST_TURNS:
			return here.seen.limit
		var gone: int = GinOutlook.FULL_STOCK - here.seen.stock_count
		return here.seen.limit if gone < EARLY else mini(here.seen.limit, CHEAP)


## Weighs a knock now against gin later. What is loose, the turns gone by
## and the cards that would finish the hand each speak for waiting, and the
## last two are squared because a little of either means little. The form
## and the first guess at the numbers are those of Maravich, Neller and
## Neller, see docs/provenance.md. The start is higher here, since an undercut costs ten
## by these rules and not twenty-five.
class ReadTheKnock:
	extends KnockWhenCheap
	const START: float = 29.9
	const PER_TURN: float = 1.15
	const PER_LOOSE_SQUARED: float = 0.15
	const PER_FINISHER_SQUARED: float = 1.2
	const ONE_GIN: int = 25

	func _init() -> void:
		super()
		key = &"read_the_knock"
		title = "Knock now, or wait for gin"
		idea = (
			"Before you knock, count the cards that would finish your hand. With none, knock "
			+ "early. With a few of them and a long deal behind you, wait for gin. When one gin "
			+ "would win them the match, end the deal as soon as you can."
		)

	func enough(here: GinOutlook) -> int:
		if here.seen.stock_count <= LAST_TURNS or _must_stop(here):
			return here.seen.limit
		var best: GinDiscard = here.discards[0]
		var now: float = (
			START
			- PER_TURN * here.turns()
			- PER_LOOSE_SQUARED * best.deadwood * best.deadwood
			- PER_FINISHER_SQUARED * here.finishers(best) * here.finishers(best)
		)
		return here.seen.limit if now > 0.0 else 0

	func _wait_words(here: GinOutlook, left: int) -> String:
		var finishers: int = here.finishers(here.discards[0])
		if finishers < 2:
			return super(here, left)
		return (
			"%s would finish this hand. That is worth waiting for before knocking with %d."
			% [DuelText.capital(DuelText.count_of(finishers, "unseen card")), left]
		)

	## The other side is close enough to win with one good deal.
	static func _must_stop(here: GinOutlook) -> bool:
		var theirs: int = here.seen.scores[Duel.other(here.seen.side)]
		return here.seen.target - theirs <= ONE_GIN and here.seen.target > ONE_GIN
