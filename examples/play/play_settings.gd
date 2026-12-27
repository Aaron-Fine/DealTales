# SPDX-License-Identifier: MPL-2.0
class_name PlaySettings
extends RefCounted
## What the example project lets a person choose before a hand: a value for
## every setting of a catalog, and the options of the sitting that are not
## rules. Held in memory for the run. [PlaySettingsData]
## turns it into plain data for a host that keeps it.
##
## The rules come from [method HeartsSettings.catalog] and nothing here
## names one of them. Whether a combination may be played is asked of
## [method HandSetup.validate], never decided here.
##
## A new one holds what the example project offers a person who opens it:
## the table talks at the full level and the three characters each play
## their own way. [method plain] gives the quiet table of v0.2 instead.

## Who plays how. TEACHING seats William as the positional player, Emily
## as the card tracker and James as the casual one.
enum Bots { TEACHING = 1, ALL_CASUAL = 2 }

const MAX_SEED: int = 999999
const MIN_HANDS: int = 2
const MAX_HANDS: int = 20
## A suit holds this many cards, so a hand this many hearts.
const HEARTS_IN_A_HAND: int = 13
const BOTS_TEXTS: Dictionary[Bots, String] = {
	Bots.TEACHING: "Teaching table",
	Bots.ALL_CASUAL: "All casual",
}
const COMMENTARY_TEXTS: Dictionary[Commentary.Level, String] = {
	Commentary.Level.OFF: "Off",
	Commentary.Level.RULES: "Rules only",
	Commentary.Level.FULL: "Full",
}

## The settings on offer. A test may hand in another catalog.
var catalog: Array[HeartsSetting] = HeartsSettings.catalog()
## The chosen value of each setting, by setting ID.
var values: Dictionary[StringName, int] = {}
## What the other hands show. The menu's entry sets it: face down for a
## normal hand, face up for the other. The chooser has no row for it.
var visibility: Hearts.Visibility = Hearts.Visibility.CONCEALED
var length_kind: MatchLength.Kind = MatchLength.Kind.ONE_HAND
## How many hands a fixed-length match runs.
var hand_count: int = 4
## The seed as typed. Empty deals a new random hand every time.
var seed_text: String = ""
var fast: bool = false
## How much the table says. It can be changed at the table too.
var commentary: Commentary.Level = Commentary.Level.FULL
var bots: Bots = Bots.TEACHING
## The fewest points a play must certainly avoid or shed to be praised.
var standout_points: int = CueThresholds.DEFAULT_STANDOUT_POINTS
## The ideas the table has explained to this learner. A new match does not
## explain them again. A match that is resumed carries its own list.
var introduced: Array[StringName] = []
## The seed of the last setup made, so the table can show it.
var last_seed: int = 0


func _init(settings: Array[HeartsSetting] = []) -> void:
	if not settings.is_empty():
		catalog = settings
	reset_rules()


## The quiet table of v0.2: no commentary and three casual bots, which is
## also what a [HandSetup] holds when nobody chooses.
static func plain(settings: Array[HeartsSetting] = []) -> PlaySettings:
	var quiet: PlaySettings = PlaySettings.new(settings)
	quiet.commentary = Commentary.Level.OFF
	quiet.bots = Bots.ALL_CASUAL
	return quiet


## Puts every rule back to the value the shipped convention uses.
func reset_rules() -> void:
	values.clear()
	for setting: HeartsSetting in catalog:
		values[setting.id] = setting.default_value


func value(setting: HeartsSetting) -> int:
	return values.get(setting.id, setting.default_value)


func is_default(setting: HeartsSetting) -> bool:
	return value(setting) == setting.default_value


## A fresh ruleset holding the chosen values.
func ruleset() -> HeartsRuleset:
	var rules: HeartsRuleset = HeartsSettings.default_ruleset()
	for setting: HeartsSetting in catalog:
		setting.apply(rules, value(setting))
	return rules


func length() -> MatchLength:
	match length_kind:
		MatchLength.Kind.FIXED_HANDS:
			return MatchLength.fixed_hands(hand_count)
		MatchLength.Kind.TO_TARGET:
			return MatchLength.to_target()
	return MatchLength.one_hand()


## True when the seed field holds a number to deal from.
func has_fixed_seed() -> bool:
	return seed_text.strip_edges().is_valid_int()


## A setup for the next match. A typed seed is used as it is. Otherwise a
## new one is drawn, and [member last_seed] remembers it either way.
func make_setup() -> HandSetup:
	last_seed = seed_text.strip_edges().to_int() if has_fixed_seed() else randi_range(1, MAX_SEED)
	return _teach(HandSetup.seeded(ruleset(), last_seed, visibility, length()))


## What the session would say to these choices, without dealing.
func validate() -> SetupReport:
	return _teach(HandSetup.seeded(ruleset(), 0, visibility, length())).validate()


func profiles() -> ProfileAssignment:
	if bots == Bots.TEACHING:
		return ProfileAssignment.teaching()
	return ProfileAssignment.all_casual()


## The rules as they would be played, for a rules page shown before any
## deal. Empty while the chosen values cannot be played together.
func rules_reference() -> Array[RuleReferenceEntry]:
	var none: Array[RuleReferenceEntry] = []
	var report: SetupReport = validate()
	if not report.is_ok():
		return none
	return HeartsRulesReference.entries(report.rules)


## The most points a standout threshold can ask for: the whole of a hand
## at the chosen values, thirteen hearts and the queen of spades, and never
## more than the session accepts. No play can avoid more. Zero when no card
## costs anything, and zero as a threshold turns the cue and its praise off.
func max_standout_points() -> int:
	var hearts: int = values.get(HeartsSettings.HEART_POINTS, 1)
	var queen: int = values.get(HeartsSettings.QUEEN_POINTS, 13)
	return clampi(HEARTS_IN_A_HAND * hearts + queen, 0, CueThresholds.MAX_POINTS)


## The threshold a new match is given: the one chosen, or the whole of a
## hand when the point values were lowered under it since.
func standout_in_force() -> int:
	return clampi(standout_points, 0, max_standout_points())


## Adds the choices that are not rules: who plays how, how much is said
## and what earns praise.
func _teach(setup: HandSetup) -> HandSetup:
	setup.profiles = profiles()
	setup.commentary = commentary
	setup.introduced_concepts = introduced.duplicate()
	setup.cue_thresholds.standout_points = standout_in_force()
	return setup


## One sentence per problem, in the rules' own words.
func issue_texts() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for issue: SetupIssue in validate().issues:
		var text: String = HeartsSettingsText.issue_text(issue)
		if not texts.has(text):
			texts.append(text)
	return texts


static func label_of(setting: HeartsSetting) -> String:
	if HeartsSettingsText.LABELS.has(setting.id):
		return HeartsSettingsText.label(setting)
	return String(setting.id).capitalize()


static func description_of(setting: HeartsSetting) -> String:
	if HeartsSettingsText.DESCRIPTIONS.has(setting.id):
		return HeartsSettingsText.description(setting)
	return ""


## An option's label, or its stable ID when nobody worded it.
static func value_text_of(setting: HeartsSetting, setting_value: int) -> String:
	var text: String = HeartsSettingsText.value_text(setting, setting_value)
	if text.is_empty():
		text = String(setting.option_id(setting_value)).capitalize()
	return text


## The rules of an accepted snapshot that differ from the shipped
## convention, as one line. A table shows this: it describes the match on
## it, whatever the chooser holds now. A setting the snapshot leaves unset,
## as a scenario's may, is not listed.
static func snapshot_line(rules: HeartsRulesSnapshot, settings: Array[HeartsSetting]) -> String:
	var changed: PackedStringArray = PackedStringArray()
	for setting: HeartsSetting in settings:
		# A setting the rules do not know cannot have changed them.
		if HeartsSettings.find(setting.id) == null:
			continue
		var chosen: int = HeartsSettingsText.value_in_snapshot(setting, rules)
		if chosen != setting.default_value and setting.accepts(chosen):
			changed.append("%s: %s" % [label_of(setting), value_text_of(setting, chosen)])
	if changed.is_empty():
		return "Standard rules."
	return "Changed rules. %s." % ". ".join(changed)


## The chosen rules that differ from the shipped convention, as one line.
func rules_line() -> String:
	var changed: PackedStringArray = PackedStringArray()
	for setting: HeartsSetting in catalog:
		if not is_default(setting):
			changed.append("%s: %s" % [label_of(setting), value_text_of(setting, value(setting))])
	if changed.is_empty():
		return "Standard rules."
	return "Changed rules. %s." % ". ".join(changed)


## The sitting's options as one line. It leaves out what the hands show:
## the menu offers both and the line holds for either.
func session_line() -> String:
	var long: String = "One hand"
	if length_kind == MatchLength.Kind.FIXED_HANDS:
		long = "%d hands" % hand_count
	elif length_kind == MatchLength.Kind.TO_TARGET:
		long = "To the target score"
	var deal: String = "seed %s" % seed_text.strip_edges() if has_fixed_seed() else "random deal"
	return (
		"%s  ·  %s  ·  %s speed  ·  commentary %s  ·  %s"
		% [
			long,
			deal,
			"fast" if fast else "normal",
			COMMENTARY_TEXTS[commentary].to_lower(),
			BOTS_TEXTS[bots].to_lower()
		]
	)
