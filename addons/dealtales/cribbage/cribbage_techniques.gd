# SPDX-License-Identifier: MPL-2.0
class_name CribbageTechniques
extends RefCounted
## The ideas the three characters play Cribbage by, in points of the game.
## docs/duel-games.md says where each comes from and what it was measured
## to be worth.


static func profile(character: Duel.Character) -> DuelProfile:
	var made: DuelProfile = DuelProfile.new(Duel.GameId.CRIBBAGE)
	match character:
		Duel.Character.JAMES:
			return (
				made
				. with_technique(PointsAsTheyLie.new())
				. with_technique(TakePoints.new())
				. with_technique(KeepSmall.new())
				. with_technique(PairTrap.new(), 2.0)
			)
		Duel.Character.WILLIAM:
			return (
				made
				. with_technique(EveryStarter.new())
				. with_technique(TakePoints.new())
				. with_technique(KeepSmall.new())
				. with_technique(SafeCount.new())
			)
	return (
		made
		. with_technique(EveryStarter.new())
		. with_technique(TakePoints.new())
		. with_technique(KeepSmall.new())
		. with_technique(WhoseCrib.new())
		. with_technique(WeighTheReply.new())
		. with_technique(PairTrap.new())
		. with_technique(CardsForThePlay.new())
		. with_technique(BoardPosition.new())
		. with_technique(EnoughToWin.new())
	)


static func say_keep(move: DuelMove, reason: StringName, why: String) -> DuelChoice:
	var choice: DuelChoice = DuelChoice.of(move, reason, why)
	choice.notable = true
	return choice


class PointsAsTheyLie:
	extends DuelTechnique

	func _init() -> void:
		key = &"keep_points"
		title = "Keep what scores already"
		idea = "Keep the four cards that count the most as they lie."

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if not here.is_lay_away():
			return 0.0
		return CribbageCount.points_of(here.keep(move).kept, null, false)

	func explain(outlook: DuelOutlook, move: DuelMove, _instead: DuelMove) -> DuelChoice:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if not here.is_lay_away():
			return null
		return CribbageTechniques.say_keep(
			move,
			key,
			(
				"Keeping %s holds %s before the starter is even turned."
				% [
					DuelText.ranks(here.keep(move).kept),
					DuelText.points(roundi(value(outlook, move)))
				]
			)
		)


class EveryStarter:
	extends DuelTechnique

	func _init() -> void:
		key = &"keep_mean"
		title = "Weigh every starter"
		idea = (
			"The four that count the most now are not always the four that count the most with "
			+ "the starter. Think of all the cards that may be turned up."
		)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: CribbageOutlook = outlook as CribbageOutlook
		return here.keep(move).hand_mean if here.is_lay_away() else 0.0

	func explain(outlook: DuelOutlook, move: DuelMove, _instead: DuelMove) -> DuelChoice:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if not here.is_lay_away():
			return null
		var mine: CribbageKeep = here.keep(move)
		var words: String = (
			"Over the 46 starters that may come, %s averages %s."
			% [DuelText.ranks(mine.kept), DuelText.average(mine.hand_mean)]
		)
		var is_most: bool = true
		for other: DuelMove in here.moves:
			is_most = is_most and here.keep(other).hand_mean <= mine.hand_mean + 0.0001
		return CribbageTechniques.say_keep(
			move, key, words + (" No other four does better." if is_most else "")
		)


class WhoseCrib:
	extends DuelTechnique

	func _init() -> void:
		key = &"keep_and_crib"
		title = "Mind whose crib it is"
		idea = (
			"The two cards you lay away score for the dealer. Give your own crib fives, pairs "
			+ "and neighbors. Give the other player’s crib cards that lie far apart."
		)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if not here.is_lay_away():
			return 0.0
		return here.keep(move).crib_mean * (1.0 if here.own_crib else -1.0)

	func explain(outlook: DuelOutlook, move: DuelMove, _instead: DuelMove) -> DuelChoice:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if not here.is_lay_away():
			return null
		var keep: CribbageKeep = here.keep(move)
		return CribbageTechniques.say_keep(
			move,
			key,
			(
				"%s averages %s over the 46 starters. %s-%s in %s crib is worth about %s %s."
				% [
					DuelText.ranks(keep.kept),
					DuelText.average(keep.hand_mean),
					DuelText.rank_label(keep.away[0]),
					DuelText.rank_label(keep.away[1]),
					"the dealer’s own" if here.own_crib else "the other player’s",
					DuelText.average(keep.crib_mean),
					"more" if here.own_crib else "to them"
				]
			)
		)


## The play is worth a point or two a deal. A small card nearly always
## finds a place in it.
class CardsForThePlay:
	extends DuelTechnique
	const PER_CARD: float = 0.2
	const ENOUGH: int = 2

	func _init() -> void:
		key = &"cards_for_the_play"
		title = "Keep a small card for the play"
		idea = "Between keeps that count alike, the one with an ace to four pegs more."

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if not here.is_lay_away():
			return 0.0
		return PER_CARD * minf(ENOUGH, _small(here.keep(move).kept))

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if instead == null or not here.is_lay_away():
			return null
		if _small(here.keep(move).kept) <= _small(here.keep(instead).kept):
			return null
		return CribbageTechniques.say_keep(
			move,
			key,
			(
				"%s counts about as much as %s, and its small cards will find a place in the play."
				% [DuelText.ranks(here.keep(move).kept), DuelText.ranks(here.keep(instead).kept)]
			)
		)

	static func _small(cards: Array[PlayingCard]) -> int:
		var found: int = 0
		for card: PlayingCard in cards:
			found += 1 if DuelGame.pips(card) < 5 else 0
		return found


class TakePoints:
	extends DuelTechnique

	func _init() -> void:
		key = &"take_points"
		title = "Take points in the play"
		idea = "A fifteen, a pair, a run or a 31 scores at once."

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: CribbageOutlook = outlook as CribbageOutlook
		return float(here.peg(move).points) if here.is_play() else 0.0

	func explain(outlook: DuelOutlook, move: DuelMove, _instead: DuelMove) -> DuelChoice:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if not here.is_play() or here.peg(move).points == 0:
			return null
		return because(move, "%s." % DuelText.capital(here.peg(move).text()))


## Between equals only: small cards still fit when the count is high.
class KeepSmall:
	extends DuelTechnique

	func _init() -> void:
		key = &"keep_small"
		title = "Big cards first"
		idea = "Play the high cards early. Small ones still fit when the count is near 31."

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		if not (outlook as CribbageOutlook).is_play():
			return 0.0
		return DuelGame.pips(move.card) * 0.01

	func explain(outlook: DuelOutlook, move: DuelMove, _instead: DuelMove) -> DuelChoice:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if not here.is_play() or here.peg(move).points > 0:
			return null
		for other: DuelMove in here.moves:
			if DuelGame.pips(other.card) > DuelGame.pips(move.card):
				return null
		return because(move, "No points to take. The big card goes first and the small ones stay.")


class SafeCount:
	extends DuelTechnique
	const DANGER: float = 0.8
	const SMALL_LEAD: float = 0.15

	func _init() -> void:
		key = &"safe_count"
		title = "Leave no easy count"
		idea = (
			"Sixteen cards count ten, so do not leave the count at 5 or 21. Lead a four or less, "
			+ "and nobody can make fifteen at once."
		)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if not here.is_play():
			return 0.0
		var count: int = here.count_after(move)
		if count == 5 or count == 21:
			return -DANGER
		return SMALL_LEAD if here.open.is_empty() and count < 5 else 0.0

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if not here.is_play() or instead == null:
			return null
		if here.open.is_empty() and here.count_after(move) < 5:
			return because(
				move, "Nobody can make fifteen with one card on a lead under five.", &"safe_lead"
			)
		var left: int = here.count_after(instead)
		if left != 5 and left != 21:
			return null
		var goal: int = 15 if left == 5 else 31
		return because(
			move,
			(
				"%s would leave the count at %d, and any card that counts ten makes it %d."
				% [DuelText.capital(HeartsRuleText.card_phrase(instead.card)), left, goal]
			)
		)


class WeighTheReply:
	extends DuelTechnique

	func _init() -> void:
		key = &"least_risk"
		title = "Weigh the reply"
		idea = (
			"Every card you play offers the other player something. Count what could follow it, "
			+ "and how likely they are to hold that."
		)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: CribbageOutlook = outlook as CribbageOutlook
		return -here.risk(move) if here.is_play() else 0.0

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if not here.is_play():
			return null
		var points: int = here.peg(move).points
		var opening: String = "No points to take."
		if instead != null and here.peg(instead).points > points:
			opening = (
				"%s would score %s now but invites more in return."
				% [
					DuelText.capital(HeartsRuleText.card_phrase(instead.card)),
					DuelText.points(here.peg(instead).points)
				]
			)
		elif points > 0:
			return null
		return because(
			move,
			(
				"%s At %d %s leaves %s."
				% [
					opening,
					here.count_after(move),
					HeartsRuleText.card_phrase(move.card),
					_reply_words(here.risk(move))
				]
			)
		)

	static func _reply_words(risk: float) -> String:
		if risk < 0.35:
			return "little for a reply"
		return "a reply worth about %s on average" % DuelText.points(roundi(risk + 0.15))


class PairTrap:
	extends DuelTechnique
	## Three of a kind is worth six, and not everybody walks into it.
	const GAIN: float = 6.0 * 0.6

	func _init() -> void:
		key = &"pair_trap"
		title = "Play from a pair"
		idea = "Holding two of a rank, play one. If the other player pairs it, the third makes six."

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if not here.is_play() or not _is_trap(here, move):
			return 0.0
		return GAIN * here.odds_held(DuelGame.order(move.card))

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if instead == null or not here.is_play() or not _is_trap(here, move):
			return null
		var rank: String = HeartsRuleText.rank_name(move.card.rank)
		return because(
			move, "There is a second %s behind this one. If it gets paired, three make six." % rank
		)

	static func _is_trap(here: CribbageOutlook, move: DuelMove) -> bool:
		if here.count_after(move) + 2 * DuelGame.pips(move.card) > CribbagePeg.LIMIT:
			return false
		for card: PlayingCard in here.seen.hand:
			if card != move.card and card.rank == move.card.rank:
				return true
		return false


## Counts what the other side gets for more when this side leads the race
## and for less when it trails.
class BoardPosition:
	extends DuelTechnique
	const MOST: float = 0.6

	func _init() -> void:
		key = &"board_position"
		title = "Look at the board"
		idea = (
			"A deal brings the dealer about sixteen points and the other player about ten. Ahead "
			+ "of that pace, play safe. Behind it, take chances for points."
		)

	func matters(outlook: DuelOutlook) -> float:
		return clampf((outlook as CribbageOutlook).race() * 0.5, -MOST, MOST)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if here.is_play():
			return -here.risk(move)
		return 0.0 if here.own_crib else -here.keep(move).crib_mean

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		if instead == null:
			return null
		var here: CribbageOutlook = outlook as CribbageOutlook
		var ahead: bool = here.race() > 0.0
		var words: String = "Behind in the race, points now are worth a risk."
		if ahead:
			words = "Ahead in the race, it pays to give the other player little."
		if here.is_lay_away():
			return CribbageTechniques.say_keep(move, key, words)
		return because(move, words)


class EnoughToWin:
	extends DuelTechnique
	## The most a hand can count, so further off nothing is near.
	const NEAR: int = 29
	const WIN: float = 10.0

	func _init() -> void:
		key = &"enough_to_win"
		title = "Count the holes to the end"
		idea = (
			"Near the end only the points you still need matter. Keep the four most likely to "
			+ "make them, and peg them if you can."
		)

	func matters(outlook: DuelOutlook) -> float:
		return 1.0 if (outlook as CribbageOutlook).need() <= NEAR else 0.0

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: CribbageOutlook = outlook as CribbageOutlook
		if here.is_play():
			return WIN if here.peg(move).points >= here.need() else 0.0
		return WIN * here.keep(move).chance_of(here.need())

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		if instead == null:
			return null
		var here: CribbageOutlook = outlook as CribbageOutlook
		if here.is_play():
			return because(move, "That is enough to win.")
		var chance: float = here.keep(move).chance_of(here.need())
		if chance <= here.keep(instead).chance_of(here.need()):
			return null
		return CribbageTechniques.say_keep(
			move,
			key,
			(
				"%s wins with %d of the 46 starters. That beats a higher average now."
				% [DuelText.ranks(here.keep(move).kept), roundi(chance * 46.0)]
			)
		)
