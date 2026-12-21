# SPDX-License-Identifier: MPL-2.0
class_name ProfileAssignment
extends RefCounted
## Which [StrategyProfile] plays each seat. Chosen by the host at setup.
## Read-only: the with_ methods return a changed copy.
##
## A setup that names no assignment gets [method all_casual], the bots of
## v0.2, so a host written for v0.2 plays exactly as before. The mapping
## meant for teaching is [method teaching]: William is positional, Emily
## tracks cards and James is casual. The learner's seat has a profile too.
## It is used only when a headless run plays that seat, and it is casual in
## both.

var _kinds: Array[int] = [
	StrategyProfile.Kind.CASUAL,
	StrategyProfile.Kind.CASUAL,
	StrategyProfile.Kind.CASUAL,
	StrategyProfile.Kind.CASUAL,
]


## Every seat casual: the v0.2 bots. The default of a [HandSetup].
static func all_casual() -> ProfileAssignment:
	return ProfileAssignment.new()


## One profile per character, so the three tactics can be told apart.
static func teaching() -> ProfileAssignment:
	return from_values(
		[
			StrategyProfile.Kind.POSITIONAL,
			StrategyProfile.Kind.CARD_TRACKING,
			StrategyProfile.Kind.CASUAL,
			StrategyProfile.Kind.CASUAL,
		]
	)


## Every seat plays the same profile.
static func uniform(kind: StrategyProfile.Kind) -> ProfileAssignment:
	return from_values([kind, kind, kind, kind])


## One value per seat in table order. Returns an assignment even when a
## value names no profile, so [method is_valid] can report it.
static func from_values(kinds: Array[int]) -> ProfileAssignment:
	var assignment: ProfileAssignment = ProfileAssignment.new()
	assignment._kinds = kinds.duplicate()
	return assignment


func is_valid() -> bool:
	if _kinds.size() != Hearts.SEAT_COUNT:
		return false
	for value: int in _kinds:
		if not StrategyProfile.is_kind(value):
			return false
	return true


func for_seat(seat: Hearts.Seat) -> StrategyProfile.Kind:
	return _kinds[seat] as StrategyProfile.Kind


func with_seat(seat: Hearts.Seat, kind: StrategyProfile.Kind) -> ProfileAssignment:
	var changed: ProfileAssignment = from_values(_kinds)
	changed._kinds[seat] = kind
	return changed


## One value per seat in table order, for a snapshot.
func values() -> Array[int]:
	return _kinds.duplicate()


func fingerprint() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for value: int in _kinds:
		parts.append(str(value))
	return "/".join(parts)
