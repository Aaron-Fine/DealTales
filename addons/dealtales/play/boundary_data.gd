# SPDX-License-Identifier: MPL-2.0
class_name BoundaryData
extends RefCounted
## Turns a [HandBoundary] into plain data and back. This is the one place
## where untyped data enters the add-on, so every field is checked on the
## way in: its presence, its type, its range and its length. A number
## stored as text or with a fraction is refused. A whole number that came
## back as a float, as a text format may return it, is accepted.
##
## A snapshot of another schema is refused whole and nothing else in it is
## read.

## The largest magnitude at which a float still holds every whole number.
## Every number in the plain data is far below it. The seed alone can be
## larger, and is text.
const EXACT_FLOAT: float = 9007199254740992.0
const RULE_FIELDS: Array[String] = [
	"heart_points",
	"queen_of_spades_points",
	"opening_lead",
	"first_trick",
	"hearts_breaking",
	"moon",
	"pass_cycle",
	"ties",
	"target_score",
]

## The snapshot being read and the data it is read from.
var _mark: HandBoundary = HandBoundary.new()
var _data: Dictionary = {}


static func write(mark: HandBoundary) -> Dictionary:
	var built: HeartsRuleset = mark.ruleset()
	var rules: Dictionary = {
		"ruleset_id": String(built.ruleset_id),
		"revision": built.revision,
	}
	for field: String in RULE_FIELDS:
		rules[field] = built.get(field)
	return {
		"schema": mark.schema,
		"implementation": mark.implementation,
		"rules": rules,
		"match_id": String(mark.match_id),
		"resumable": mark.resumable,
		"seed": str(mark.seed_value),
		"length": {"kind": mark.length.kind, "hand_count": mark.length.hand_count},
		"starting_totals": mark.starting_totals.duplicate(),
		"first_hand_number": mark.first_hand_number,
		"next_hand_number": mark.next_hand_number,
		"hands_played": mark.hands_played,
		"totals": mark.totals.duplicate(),
		"random_state": mark.random_state,
		"match_over": mark.match_over,
		"reviewed": mark.reviewed,
		"visibility": mark.visibility,
		"profiles": mark.profiles.values(),
		"commentary": mark.commentary,
		"introduced_concepts": _texts(mark.introduced_concepts),
		"consumed_cue_ids": _texts(mark.consumed_cue_ids),
		"last_sole_leader": mark.standing.last_sole_leader,
		"deepest_margins": mark.standing.deepest.duplicate(),
		"thresholds":
		{
			"major_reversal_swing": mark.cue_thresholds.major_reversal_swing,
			"comeback_deficit": mark.cue_thresholds.comeback_deficit,
			"standout_points": mark.cue_thresholds.standout_points,
		},
		"praise":
		{
			"variants": mark.praise_voices.variants.duplicate(),
			"per_hand": mark.praise_voices.per_hand,
			"count": mark.praise_count,
			"last": mark.praise_last.duplicate(),
			"in_hand": mark.praise_in_hand,
		},
	}


static func read(data: Dictionary) -> HandBoundary:
	var reader: BoundaryData = BoundaryData.new()
	reader._data = data
	return reader._read()


func _read() -> HandBoundary:
	_mark.schema = _whole(_data, "schema", 0, 1 << 30)
	if not _mark.problems.is_empty() or _mark.schema != HandBoundary.SCHEMA:
		_mark.problems.clear()
		_mark.add_problem(Hearts.SetupError.SNAPSHOT_UNKNOWN_SCHEMA, "schema")
		return _mark
	_mark.implementation = _text(_data, "implementation")
	_read_rules(_part("rules"))
	_mark.match_id = StringName(_text(_data, "match_id"))
	_mark.resumable = _flag("resumable")
	_mark.seed_value = _seed()
	var length: Dictionary = _part("length")
	var kind: int = _whole(length, "kind", 1, 3)
	var count: int = _whole(length, "hand_count", 0, 1 << 20)
	if kind == MatchLength.Kind.FIXED_HANDS:
		_mark.length = MatchLength.fixed_hands(count)
		if not _mark.length.is_valid():
			_fail("length")
	elif kind == MatchLength.Kind.TO_TARGET:
		_mark.length = MatchLength.to_target()
	_mark.starting_totals = _wholes("starting_totals", Hearts.SEAT_COUNT, -(1 << 30), 1 << 30)
	_mark.first_hand_number = _whole(_data, "first_hand_number", 1, HandBoundary.MAX_COUNT)
	_mark.next_hand_number = _whole(_data, "next_hand_number", 1, 2 * HandBoundary.MAX_COUNT)
	_mark.hands_played = _whole(_data, "hands_played", 0, HandBoundary.MAX_COUNT)
	_mark.totals = _wholes("totals", Hearts.SEAT_COUNT, -(1 << 30), 1 << 30)
	_mark.random_state = _whole(_data, "random_state", 0, DealRandom.MODULUS)
	if _mark.resumable and not DealRandom.is_state(_mark.random_state):
		_fail("random_state")
	_mark.match_over = _flag("match_over")
	_mark.reviewed = _flag("reviewed")
	_mark.visibility = _whole(_data, "visibility", 1, 2) as Hearts.Visibility
	if not Hearts.Visibility.values().has(_mark.visibility):
		_fail("visibility")
	_read_teaching()
	_read_standing()
	_read_praise(_part("praise"))
	# Each field is sound on its own. Now they are held against each other.
	if _mark.problems.is_empty():
		for field: String in _mark.inconsistent_fields():
			_fail(field)
	return _mark


func _read_rules(rules: Dictionary) -> void:
	var built: HeartsRuleset = HeartsRuleset.new()
	built.ruleset_id = StringName(_text(rules, "ruleset_id"))
	built.revision = _whole(rules, "revision", 0, 1 << 30)
	for field: String in RULE_FIELDS:
		built.set(field, _whole(rules, field, -(1 << 30), 1 << 30))
	_mark.rules = HeartsSetup.snapshot_of(built)


func _read_teaching() -> void:
	var kinds: Array[int] = []
	for value: int in _wholes("profiles", Hearts.SEAT_COUNT, 0, 1 << 20):
		if StrategyProfile.is_kind(value):
			kinds.append(value)
	if kinds.size() == Hearts.SEAT_COUNT:
		_mark.profiles = ProfileAssignment.from_values(kinds)
	else:
		_mark.add_problem(Hearts.SetupError.INVALID_PROFILE, "profiles")
	var level: int = _whole(_data, "commentary", 0, 1 << 20)
	if Commentary.is_level(level):
		_mark.commentary = level as Commentary.Level
	else:
		_mark.add_problem(Hearts.SetupError.INVALID_COMMENTARY, "commentary")
	_mark.introduced_concepts = _names("introduced_concepts")
	for concept: StringName in _mark.introduced_concepts:
		if not TeachingConcept.is_known(concept):
			_fail("introduced_concepts")
	_mark.consumed_cue_ids = _names("consumed_cue_ids")


func _read_standing() -> void:
	var leader: int = _whole(_data, "last_sole_leader", MatchStanding.NOBODY, 3)
	_mark.standing.last_sole_leader = leader
	_mark.standing.deepest = _wholes("deepest_margins", Hearts.SEAT_COUNT, -(1 << 30), 0)
	var thresholds: Dictionary = _part("thresholds")
	_mark.cue_thresholds = CueThresholds.of(
		_whole(thresholds, "major_reversal_swing", 0, CueThresholds.MAX_POINTS),
		_whole(thresholds, "comeback_deficit", 0, CueThresholds.MAX_POINTS),
		_whole(thresholds, "standout_points", 0, CueThresholds.MAX_POINTS)
	)


func _read_praise(praise: Dictionary) -> void:
	var speakers: int = PraiseVoices.SPEAKERS.size()
	var most: int = PraiseVoices.MAX_VARIANTS
	_mark.praise_voices = PraiseVoices.of(
		_wholes_of(praise, "variants", speakers, 0, most),
		_whole(praise, "per_hand", 0, PraiseVoices.MAX_PER_HAND)
	)
	if not _mark.praise_voices.is_valid():
		_fail("variants")
	_mark.praise_count = _whole(praise, "count", 0, HandBoundary.MAX_COUNT)
	_mark.praise_last = _wholes_of(praise, "last", speakers, 0, most)
	_mark.praise_in_hand = _whole(praise, "in_hand", 0, PraiseVoices.MAX_PER_HAND)


func _fail(field: String) -> void:
	_mark.add_problem(Hearts.SetupError.SNAPSHOT_INVALID, field)


## A whole number in range, or the low bound and a problem.
func _whole(source: Dictionary, field: String, low: int, high: int) -> int:
	if not source.has(field):
		_fail(field)
		return low
	return _as_whole(source[field], field, low, high)


func _as_whole(value: Variant, field: String, low: int, high: int) -> int:
	var number: int = low
	if typeof(value) == TYPE_INT:
		number = value
	elif typeof(value) == TYPE_FLOAT:
		# Exactly whole, and small enough for a float to hold every whole
		# number near it. A tolerance would grow with the number.
		var fraction: float = value
		if fraction != floorf(fraction) or absf(fraction) > EXACT_FLOAT:
			_fail(field)
			return low
		number = int(fraction)
	else:
		_fail(field)
		return low
	if number < low or number > high:
		_fail(field)
		return low
	return number


## The seed, which is stored as text: any integer is a seed, and a number
## past 2^53 does not survive a text format that reads numbers as floats.
## Only the text [method @GlobalScope.str] writes for an integer is read.
func _seed() -> int:
	if not _data.has("seed") or typeof(_data["seed"]) != TYPE_STRING:
		_fail("seed")
		return 0
	var text: String = _data["seed"]
	if not text.is_valid_int() or str(text.to_int()) != text:
		_fail("seed")
		return 0
	return text.to_int()


func _text(source: Dictionary, field: String) -> String:
	if not source.has(field) or typeof(source[field]) != TYPE_STRING or source[field] == "":
		_fail(field)
		return ""
	return source[field]


func _flag(field: String) -> bool:
	if not _data.has(field) or typeof(_data[field]) != TYPE_BOOL:
		_fail(field)
		return false
	return _data[field]


func _part(field: String) -> Dictionary:
	if not _data.has(field) or typeof(_data[field]) != TYPE_DICTIONARY:
		_fail(field)
		return {}
	return _data[field]


func _list(field: String) -> Array:
	return _list_of(_data, field)


func _list_of(source: Dictionary, field: String) -> Array:
	if not source.has(field) or typeof(source[field]) != TYPE_ARRAY:
		_fail(field)
		return []
	return source[field]


## Exactly [param size] whole numbers in range.
func _wholes(field: String, size: int, low: int, high: int) -> Array[int]:
	return _wholes_of(_data, field, size, low, high)


func _wholes_of(source: Dictionary, field: String, size: int, low: int, high: int) -> Array[int]:
	var numbers: Array[int] = []
	for value: Variant in _list_of(source, field):
		numbers.append(_as_whole(value, field, low, high))
	if numbers.size() != size:
		_fail(field)
		numbers.resize(size)
		numbers.fill(low if low > 0 else 0)
	return numbers


func _names(field: String) -> Array[StringName]:
	var names: Array[StringName] = []
	for value: Variant in _list(field):
		var text: String = value if typeof(value) == TYPE_STRING else ""
		if text == "" or names.has(StringName(text)):
			_fail(field)
		else:
			names.append(StringName(text))
	return names


static func _texts(names: Array[StringName]) -> Array[String]:
	var texts: Array[String] = []
	for entry: StringName in names:
		texts.append(String(entry))
	return texts
