# SPDX-License-Identifier: MPL-2.0
class_name HeartsSetup
extends RefCounted
## Validates a fixture once and copies it into session-owned values.
##
## Invalid data is reported, never repaired. No default is substituted for
## a missing ruleset or a bad point value.


static func validate(fixture: HeartsFixture) -> SetupReport:
	var report: SetupReport = SetupReport.new()
	if fixture == null:
		report.add_error(Hearts.SetupError.MISSING_FIXTURE)
		return report
	if fixture.fixture_id == &"":
		report.add_error(Hearts.SetupError.MISSING_FIXTURE_ID)
	_check_ruleset(fixture.ruleset, report)
	var piles: Array[CardList] = _read_hands(fixture, report)
	if not Hearts.is_seat(fixture.leader):
		report.add_error(Hearts.SetupError.INVALID_LEADER)
	if not fixture.hearts_broken:
		# Leading restrictions before hearts are broken arrive with v0.2.
		report.add_error(Hearts.SetupError.UNSUPPORTED_POSITION)
	if not report.is_ok():
		return report
	var rules: HeartsRulesSnapshot = snapshot_of(fixture.ruleset)
	var state: HeartsState = HeartsState.new(
		fixture.fixture_id, piles, fixture.leader, fixture.hearts_broken
	)
	report.accept(rules, state, fixture.concept_ids)
	return report


## Copies a ruleset into session-owned values. Validate it first.
static func snapshot_of(ruleset: HeartsRuleset) -> HeartsRulesSnapshot:
	return HeartsRulesSnapshot.new(
		ruleset.ruleset_id,
		ruleset.revision,
		ruleset.heart_points,
		ruleset.queen_of_spades_points,
		HeartsPolicies.from_ruleset(ruleset)
	)


## Reports every problem of a ruleset. The lesson ruleset must name no
## policy and the standard ruleset must name every one.
static func check_ruleset(ruleset: HeartsRuleset, report: SetupReport) -> void:
	_check_ruleset(ruleset, report)


static func _check_ruleset(ruleset: HeartsRuleset, report: SetupReport) -> void:
	if ruleset == null:
		report.add_error(Hearts.SetupError.MISSING_RULESET)
		return
	var is_lesson: bool = ruleset.ruleset_id == HeartsRuleset.KNOWN_ID
	var is_standard: bool = ruleset.ruleset_id == HeartsRuleset.STANDARD_ID
	if not is_lesson and not is_standard:
		report.add_error(Hearts.SetupError.UNKNOWN_RULESET_ID)
	if not HeartsRuleset.SUPPORTED_REVISIONS.has(ruleset.revision):
		report.add_error(Hearts.SetupError.UNKNOWN_REVISION)
	if ruleset.heart_points < 0 or ruleset.queen_of_spades_points < 0:
		report.add_error(Hearts.SetupError.NEGATIVE_POINTS)
	if maxi(ruleset.heart_points, ruleset.queen_of_spades_points) > HeartsPolicies.MAX_POINTS:
		report.add_error(Hearts.SetupError.SETTING_OUT_OF_RANGE)
	if is_lesson:
		if not HeartsPolicies.from_ruleset(ruleset).is_empty():
			report.add_error(Hearts.SetupError.POLICY_NOT_ALLOWED)
	elif is_standard:
		_check_policies(ruleset, report)


## Every policy must name a known value, and the values must fit together.
static func _check_policies(ruleset: HeartsRuleset, report: SetupReport) -> void:
	for setting: HeartsSetting in HeartsSettings.catalog():
		if not setting.is_policy():
			continue
		var value: int = setting.value_in(ruleset)
		if setting.is_choice() and value == 0:
			report.add_issue(Hearts.SetupError.POLICY_UNSET, setting.id, &"")
		elif setting.is_choice() and not setting.has_option(value):
			report.add_issue(Hearts.SetupError.POLICY_UNKNOWN, setting.id, &"")
	if ruleset.target_score == 0:
		report.add_issue(Hearts.SetupError.POLICY_UNSET, HeartsSettings.TARGET_SCORE, &"")
	elif (
		ruleset.target_score < HeartsPolicies.MIN_TARGET
		or ruleset.target_score > HeartsPolicies.MAX_TARGET
	):
		report.add_issue(Hearts.SetupError.SETTING_OUT_OF_RANGE, HeartsSettings.TARGET_SCORE, &"")
	var passes: bool = ruleset.pass_cycle != HeartsPolicies.PassCycle.NONE
	if ruleset.pass_cycle != HeartsPolicies.PassCycle.UNSET:
		if ruleset.pass_count != (HeartsPolicies.PASS_COUNT if passes else 0):
			report.add_issue(
				Hearts.SetupError.INVALID_PASS_COUNT,
				HeartsSettings.PASS_COUNT,
				HeartsSettings.PASS_CYCLE
			)


static func _read_hands(fixture: HeartsFixture, report: SetupReport) -> Array[CardList]:
	var piles: Array[CardList] = []
	if fixture.hands.size() != Hearts.SEAT_COUNT:
		report.add_error(Hearts.SetupError.WRONG_SEAT_COUNT)
		return piles
	var seen: Array[PlayingCard] = []
	var hand_size: int = fixture.hands[0].size()
	for card_ids: PackedStringArray in fixture.hands:
		if card_ids.is_empty():
			report.add_error(Hearts.SetupError.EMPTY_HAND)
		if card_ids.size() != hand_size:
			report.add_error(Hearts.SetupError.UNEVEN_HANDS)
		var pile: CardList = CardList.new()
		for card_id: String in card_ids:
			var card: PlayingCard = PlayingCard.from_id(StringName(card_id))
			if card == null:
				report.add_error(Hearts.SetupError.UNKNOWN_CARD_ID)
				continue
			if seen.has(card):
				report.add_error(Hearts.SetupError.DUPLICATE_CARD)
				continue
			seen.append(card)
			pile.add(card)
		piles.append(pile)
	return piles
