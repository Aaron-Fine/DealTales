# SPDX-License-Identifier: MPL-2.0
class_name CassinoRuleset
extends Resource

enum Policy { OFF = 0, ON = 1 }

@export var raise_own: Policy = Policy.ON
@export var sweeps: Policy = Policy.ON


func snapshot() -> CassinoRulesSnapshot:
	if not Policy.values().has(raise_own) or not Policy.values().has(sweeps):
		return null
	return CassinoRulesSnapshot.new(raise_own == Policy.ON, sweeps == Policy.ON)
