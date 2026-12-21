# SPDX-License-Identifier: MPL-2.0
class_name TeachingContext
extends RefCounted
## What the planner needs to know about the session, apart from the event
## it is asked about. The session builds one per question.

var level: Commentary.Level = Commentary.Level.OFF
var visibility: Hearts.Visibility = Hearts.Visibility.CONCEALED
var rules: HeartsRulesSnapshot
## Read by the planner, never written.
var memory: TeachingMemory
## True from a skip request until the learner must act. See
## [method HandSession.skip_to_learner].
var quiet: bool = false


func _init(
	context_level: Commentary.Level,
	shown: Hearts.Visibility,
	snapshot: HeartsRulesSnapshot,
	told: TeachingMemory
) -> void:
	level = context_level
	visibility = shown
	rules = snapshot
	memory = told


func explains_rules() -> bool:
	return level != Commentary.Level.OFF and not quiet


## Bots' reasons rest on their own cards, so they are voiced only when the
## audience may see every hand.
func voices_reasons() -> bool:
	return level == Commentary.Level.FULL and not quiet and visibility == Hearts.Visibility.OPEN
