# SPDX-License-Identifier: MPL-2.0
class_name HandTestSupport
extends RefCounted
## Shared helpers for the full-hand tests. Expected results never live here.


## An independent copy of the shipped standard ruleset that a test may edit.
static func standard_ruleset() -> HeartsRuleset:
	var shipped: HeartsRuleset = load(HeartsRuleset.STANDARD_PATH)
	var copy: HeartsRuleset = shipped.duplicate(true)
	return copy


## The standard ruleset with one setting changed.
static func ruleset_with(setting_id: StringName, value: int) -> HeartsRuleset:
	var ruleset: HeartsRuleset = standard_ruleset()
	ruleset.set(setting_id, value)
	return ruleset


static func rules(ruleset: HeartsRuleset = null) -> HeartsRules:
	var source: HeartsRuleset = ruleset if ruleset != null else standard_ruleset()
	return HeartsRules.new(HeartsSetup.snapshot_of(source))


## A position with the given hands, one per seat from William. Each hand is
## a space-separated list of card IDs.
static func state(
	hands: Array[String], leader: Hearts.Seat, hearts_broken: bool, opening_trick: bool
) -> HeartsState:
	var piles: Array[CardList] = []
	for hand: String in hands:
		piles.append(CardList.new(cards(hand)))
	return HeartsState.new(&"test.position", piles, leader, hearts_broken, opening_trick)


static func cards(card_ids: String) -> Array[PlayingCard]:
	var found: Array[PlayingCard] = []
	for card_id: String in card_ids.split(" ", false):
		found.append(PlayingCard.from_id(StringName(card_id)))
	return found


static func ids(some_cards: Array[PlayingCard]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for card: PlayingCard in some_cards:
		parts.append(String(card.id) if card != null else "null")
	return " ".join(parts)


static func allowed(results: Array[RuleResult]) -> String:
	var found: Array[PlayingCard] = []
	for result: RuleResult in results:
		if result.allowed:
			found.append(result.card)
	return ids(found)


static func result_for(results: Array[RuleResult], card_id: String) -> RuleResult:
	for result: RuleResult in results:
		if String(result.card.id) == card_id:
			return result
	return null


static func reason_key(results: Array[RuleResult], card_id: String) -> String:
	return String(Hearts.rule_reason_key(result_for(results, card_id).reason))


## Commits the given cards in turn order starting from the state's turn.
static func commit(hearts_rules: HeartsRules, position: HeartsState, card_ids: String) -> void:
	for card: PlayingCard in cards(card_ids):
		hearts_rules.commit_play(position, position.turn, card)


static func issue_texts(report: SetupReport) -> Array[String]:
	var texts: Array[String] = []
	for issue: SetupIssue in report.issues:
		texts.append(str(issue))
	return texts
