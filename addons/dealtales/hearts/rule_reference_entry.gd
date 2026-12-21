# SPDX-License-Identifier: MPL-2.0
class_name RuleReferenceEntry
extends RefCounted
## One rule of the match in play, for a rules page: a stable key, the rule
## it belongs to, a title, the rule in words that read the active values
## and a worked example. Read-only by convention.

## Stable and unique in the list, for example [code]first_trick[/code].
var key: StringName = &""
var rule: Hearts.RuleId = Hearts.RuleId.FOLLOW_SUIT
var title: String = ""
## The rule as this match plays it.
var text: String = ""
## Null when the rule needs no example.
var example: RuleExample


static func of(
	entry_key: StringName,
	entry_rule: Hearts.RuleId,
	entry_title: String,
	entry_text: String,
	entry_example: RuleExample = null
) -> RuleReferenceEntry:
	var entry: RuleReferenceEntry = RuleReferenceEntry.new()
	entry.key = entry_key
	entry.rule = entry_rule
	entry.title = entry_title
	entry.text = entry_text
	entry.example = entry_example
	return entry
