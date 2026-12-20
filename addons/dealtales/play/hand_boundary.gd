# SPDX-License-Identifier: MPL-2.0
class_name HandBoundary
extends RefCounted
## Where a match stands between hands. Read-only.
##
## A summary for the host in v0.2. The saved snapshot of v0.3 grows from
## it. Nothing reads it back in yet, so it is not a save format.

## The number the next hand would carry.
var next_hand_number: int = 1
var hands_played: int = 0
## Match totals, indexed by [enum Hearts.Seat].
var totals: Array[int] = []
## The random state the next deal would start from. Zero when the match
## was not dealt from a seed.
var random_state: int = 0
var ruleset_id: StringName = &""
var rules_revision: int = 0
## The active settings as stable keys, from
## [method HeartsSettingsText.summary_keys].
var settings: PackedStringArray = PackedStringArray()
var visibility: Hearts.Visibility = Hearts.Visibility.OPEN
## Every cue ID the match has handed out.
var consumed_cue_ids: Array[StringName] = []


func fingerprint() -> String:
	return (
		"next=%d played=%d totals=%s random=%d rules=%s@%d [%s] visibility=%d cues=%s"
		% [
			next_hand_number,
			hands_played,
			totals,
			random_state,
			ruleset_id,
			rules_revision,
			",".join(settings),
			visibility,
			consumed_cue_ids,
		]
	)
