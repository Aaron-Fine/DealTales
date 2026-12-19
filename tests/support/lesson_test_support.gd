# SPDX-License-Identifier: MPL-2.0
class_name LessonTestSupport
extends RefCounted
## Shared helpers for the headless tests. Expected results never live here.


static func load_fixture() -> HeartsFixture:
	var fixture: HeartsFixture = load(HeartsFixture.LAST_CLUB_PATH)
	return fixture


## A deep, independent copy that a test may edit.
static func copy_fixture() -> HeartsFixture:
	var copy: HeartsFixture = load_fixture().duplicate(true)
	var hands: Array[PackedStringArray] = []
	for hand: PackedStringArray in copy.hands:
		hands.append(hand.duplicate())
	copy.hands = hands
	var ruleset: HeartsRuleset = copy.ruleset.duplicate(true)
	copy.ruleset = ruleset
	return copy


## The negative fixture from the verification plan: James holds 2♣ in
## place of 6♦, so he must follow suit.
static func fixture_with_james_club() -> HeartsFixture:
	var copy: HeartsFixture = copy_fixture()
	copy.hands[Hearts.Seat.JAMES] = PackedStringArray(["QS", "AD", "2C", "2H"])
	return copy


static func card(card_id: String) -> PlayingCard:
	return PlayingCard.from_id(StringName(card_id))


static func cards(card_ids: Array[String]) -> Array[PlayingCard]:
	var found: Array[PlayingCard] = []
	for card_id: String in card_ids:
		found.append(card(card_id))
	return found


static func ids(some_cards: Array[PlayingCard]) -> Array[String]:
	var found: Array[String] = []
	for some_card: PlayingCard in some_cards:
		found.append(String(some_card.id))
	return found


static func play_ids(plays: Array[TrickPlay]) -> Array[String]:
	var found: Array[String] = []
	for play: TrickPlay in plays:
		found.append(String(play.card.id))
	return found


static func allowed_ids(results: Array[RuleResult]) -> Array[String]:
	var found: Array[String] = []
	for result: RuleResult in results:
		if result.allowed:
			found.append(String(result.card.id))
	return found


static func rejected_ids(results: Array[RuleResult]) -> Array[String]:
	var found: Array[String] = []
	for result: RuleResult in results:
		if not result.allowed:
			found.append(String(result.card.id))
	return found


## Commits the given cards in turn order starting from the state's turn.
static func commit_all(rules: HeartsRules, state: HeartsState, card_ids: Array[String]) -> void:
	for card_id: String in card_ids:
		rules.commit_play(state, state.turn, card(card_id))


## Four plays in seat order starting with William.
static func plays_from_william(card_ids: Array[String]) -> Array[TrickPlay]:
	var plays: Array[TrickPlay] = []
	var seat: Hearts.Seat = Hearts.Seat.WILLIAM
	for card_id: String in card_ids:
		plays.append(TrickPlay.new(seat, card(card_id)))
		seat = Hearts.next_seat(seat)
	return plays


## A valid fixture copy with the given hands, one per seat from William.
static func fixture_with_hands(
	william: Array[String], emily: Array[String], learner: Array[String], james: Array[String]
) -> HeartsFixture:
	var copy: HeartsFixture = copy_fixture()
	var hands: Array[PackedStringArray] = [
		PackedStringArray(william),
		PackedStringArray(emily),
		PackedStringArray(learner),
		PackedStringArray(james),
	]
	copy.hands = hands
	return copy
