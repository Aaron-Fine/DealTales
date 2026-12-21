# SPDX-License-Identifier: MPL-2.0
class_name ReasonEntry
extends RefCounted
## One row of the [ReasonCatalogue]: a rule reason or a strategy reason
## with its stable key, the concept it teaches, how readily it is voiced
## and what kind of claim its text makes. Read-only.

enum Kind { RULE = 1, STRATEGY = 2 }

## How readily the planner voices a strategy reason.
## [br]- SILENT: never. There is nothing to explain.
## [br]- ROUTINE: only while its concept is new to the learner.
## [br]- NOTABLE: while its concept is new, and afterwards once per hand for
## each seat and subject.
enum Voice { SILENT = 0, ROUTINE = 1, NOTABLE = 2 }

## What a sentence of the text rests on. Every claim is one of these.
## [br]- RULE: the rules in play say so.
## [br]- OBSERVATION: the acting seat's own cards or a card on the table.
## [br]- DEDUCTION: follows from cards played in front of everyone.
## [br]- PREFERENCE: what the seat wants. Never offered as a fact.
enum Ground { RULE = 1, OBSERVATION = 2, DEDUCTION = 3, PREFERENCE = 4 }

var kind: Kind = Kind.RULE:
	get:
		return _kind

## The external key. For a strategy reason it is also the line key.
var key: StringName:
	get:
		return _key

var rule_reason: Hearts.RuleReason = Hearts.RuleReason.OPEN_LEAD:
	get:
		return _rule_reason

var strategy_reason: Hearts.StrategyReason = Hearts.StrategyReason.LOWEST_LEGAL:
	get:
		return _strategy_reason

## A [TeachingConcept] ID.
var concept: StringName:
	get:
		return _concept

var voice: Voice = Voice.SILENT:
	get:
		return _voice

var bases: Array[Ground]:
	get:
		return _bases.duplicate()

var _kind: Kind = Kind.RULE
var _key: StringName
var _rule_reason: Hearts.RuleReason = Hearts.RuleReason.OPEN_LEAD
var _strategy_reason: Hearts.StrategyReason = Hearts.StrategyReason.LOWEST_LEGAL
var _concept: StringName
var _voice: Voice = Voice.SILENT
var _bases: Array[Ground] = []


static func for_rule(reason: Hearts.RuleReason, taught: StringName) -> ReasonEntry:
	var entry: ReasonEntry = ReasonEntry.new()
	entry._kind = Kind.RULE
	entry._rule_reason = reason
	entry._key = Hearts.rule_reason_key(reason)
	entry._concept = taught
	entry._bases = [Ground.RULE]
	return entry


static func for_strategy(
	reason: Hearts.StrategyReason, taught: StringName, spoken: Voice, rests_on: Array[Ground]
) -> ReasonEntry:
	var entry: ReasonEntry = ReasonEntry.new()
	entry._kind = Kind.STRATEGY
	entry._strategy_reason = reason
	entry._key = LessonLine.reason_key(reason)
	entry._concept = taught
	entry._voice = spoken
	entry._bases = rests_on.duplicate()
	return entry


func is_strategy() -> bool:
	return _kind == Kind.STRATEGY
