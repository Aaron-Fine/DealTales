# SPDX-License-Identifier: MPL-2.0
class_name HeartsRuleset
extends Resource
## Names a Hearts convention and supplies its point values and policies.
##
## Two assets ship. [code]hearts_lesson.tres[/code] is the one-trick lesson
## ruleset. It names point values only, so it can settle a mid-hand trick
## and nothing more. [code]hearts_standard.tres[/code] is the complete
## four-player convention of docs/rules.md. A session validates the resource
## once and copies the values into a [HeartsRulesSnapshot]. It never reads
## this resource again.
##
## A policy left at UNSET is not a default. A full hand refuses it. A host
## builds its own convention by copying an asset and choosing values.
## [HeartsSettings] lists what may be chosen.

const LESSON_PATH: String = "res://addons/dealtales/hearts/hearts_lesson.tres"
const STANDARD_PATH: String = "res://addons/dealtales/hearts/hearts_standard.tres"
const KNOWN_ID: StringName = &"hearts.lesson"
const STANDARD_ID: StringName = &"hearts.standard"
const SUPPORTED_REVISIONS: Array[int] = [1]

@export var ruleset_id: StringName = &"hearts.lesson"
@export var revision: int = 1
@export var heart_points: int = 1
@export var queen_of_spades_points: int = 13
@export var opening_lead: HeartsPolicies.OpeningLead = HeartsPolicies.OpeningLead.UNSET
@export var first_trick: HeartsPolicies.FirstTrick = HeartsPolicies.FirstTrick.UNSET
@export var hearts_breaking: HeartsPolicies.HeartsBreaking = HeartsPolicies.HeartsBreaking.UNSET
@export var moon: HeartsPolicies.Moon = HeartsPolicies.Moon.UNSET
@export var pass_cycle: HeartsPolicies.PassCycle = HeartsPolicies.PassCycle.UNSET
## Cards each seat passes: three with a cycle that passes, zero with NONE.
@export var pass_count: int = 0
@export var ties: HeartsPolicies.Ties = HeartsPolicies.Ties.UNSET
## The total that ends a match played to a target. Zero means unset.
@export var target_score: int = 0
