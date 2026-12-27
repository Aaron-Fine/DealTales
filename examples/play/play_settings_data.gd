# SPDX-License-Identifier: MPL-2.0
class_name PlaySettingsData
extends RefCounted
## [PlaySettings] as plain data and back, for a host that keeps the choices
## between visits. The rules stand under their stable IDs. The typed seed
## is not kept: the next visit deals new cards.


static func write(settings: PlaySettings) -> Dictionary:
	var rules: Dictionary[String, int] = {}
	for setting: HeartsSetting in settings.catalog:
		rules[String(setting.id)] = settings.value(setting)
	return {
		"rules": rules,
		"length": settings.length_kind,
		"hands": settings.hand_count,
		"fast": settings.fast,
		"commentary": settings.commentary,
		"bots": settings.bots,
		"praise": settings.standout_points,
		"introduced":
		Array(settings.introduced.map(func(key: StringName) -> String: return str(key))),
	}


## Puts stored choices into [param settings]. A field that is missing or
## that this version does not accept leaves the choice as it was.
static func read(settings: PlaySettings, data: Dictionary) -> void:
	var stored: Variant = data.get("rules")
	if stored is Dictionary:
		var rules: Dictionary = stored
		for setting: HeartsSetting in settings.catalog:
			var chosen: int = _number(rules, String(setting.id), setting.default_value)
			if setting.accepts(chosen):
				settings.values[setting.id] = chosen
	var length: int = _number(data, "length", settings.length_kind)
	if MatchLength.Kind.values().has(length):
		settings.length_kind = length as MatchLength.Kind
	settings.hand_count = clampi(
		_number(data, "hands", settings.hand_count), PlaySettings.MIN_HANDS, PlaySettings.MAX_HANDS
	)
	settings.fast = data.get("fast", settings.fast) == true
	var level: int = _number(data, "commentary", settings.commentary)
	if Commentary.is_level(level):
		settings.commentary = level as Commentary.Level
	var bots: int = _number(data, "bots", settings.bots)
	if PlaySettings.Bots.values().has(bots):
		settings.bots = bots as PlaySettings.Bots
	var praise: int = _number(data, "praise", settings.standout_points)
	settings.standout_points = clampi(praise, 0, settings.max_standout_points())
	var had: Variant = data.get("introduced")
	if had is Array:
		settings.introduced.clear()
		var keys: Array = had
		for key: Variant in keys:
			var concept: StringName = StringName(str(key))
			if TeachingConcept.is_known(concept) and not settings.introduced.has(concept):
				settings.introduced.append(concept)


static func _number(data: Dictionary, key: String, otherwise: int) -> int:
	var found: Variant = data.get(key)
	if found is int:
		var number: int = found
		return number
	return otherwise
