# SPDX-License-Identifier: MPL-2.0
class_name Commentary
extends RefCounted
## How much the table says during a hand. The host sets a level at setup
## and the learner may change it at any time through
## [method HandSession.set_commentary].
##
## The level decides what is said and nothing else. Legality, the bots'
## decisions, scores, cues and the rules reference are the same at every
## level.
##
## [br]- OFF: what the table needs to be played at all. Prompts, refusals,
## the one-line result of each trick and the score. This is v0.2.
## [br]- RULES: also the table's own explanations, each once per session,
## and the factual beat after a hand's score.
## [br]- FULL: also the bots' reasons for their plays and passes, in their
## own voices, where the audience may see the evidence.

enum Level { OFF = 1, RULES = 2, FULL = 3 }

const KEYS: Dictionary[Level, StringName] = {
	Level.OFF: &"off",
	Level.RULES: &"rules",
	Level.FULL: &"full",
}


static func levels() -> Array[Level]:
	return [Level.OFF, Level.RULES, Level.FULL]


static func is_level(value: int) -> bool:
	return value >= Level.OFF and value <= Level.FULL


static func key(level: Level) -> StringName:
	return KEYS[level]
