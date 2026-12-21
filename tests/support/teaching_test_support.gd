# SPDX-License-Identifier: MPL-2.0
class_name TeachingTestSupport
extends RefCounted
## Setups for the commentary tests. Expected results never live here.


## A seeded match with a profile per character and the table talking.
static func setup(
	seed_value: int,
	visibility: Hearts.Visibility,
	level: Commentary.Level = Commentary.Level.FULL,
	length: MatchLength = MatchLength.one_hand()
) -> HandSetup:
	var talking: HandSetup = HandTestSupport.seeded(seed_value, length, visibility)
	talking.profiles = ProfileAssignment.teaching()
	talking.commentary = level
	return talking
