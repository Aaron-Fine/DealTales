# SPDX-License-Identifier: MPL-2.0
class_name CassinoRuleText
extends RefCounted

const R = CassinoResult.Reason
const TEXT: Dictionary[int, String] = {
	R.OK: "This play is legal.",
	R.TURN: "Only the seat on turn may play.",
	R.NOT_HELD: "Play one card from your hand.",
	R.SELECTION: "Select each loose card or whole build on the table at most once.",
	R.ACTION: "Trail alone, capture something or announce a build value.",
	R.FACE: "A face card can only trail or take one loose card of its rank.",
	R.GROUPS: "All selected cards must fit into complete groups of the target value.",
	R.VALUE: "A build must be worth between one and ten.",
	R.NO_MATCH: "Keep a card in hand that can take the new build.",
	R.MULTIPLE: "A multiple build cannot change value.",
	R.OWN_RAISE: "These rules forbid raising your own build.",
	R.RAISE: "Only the played card can raise one single build to the new value.",
	R.OWNER_TRAIL: "You cannot trail while you own a build.",
	R.LAST_MATCH: "You must keep a matching card for each build you still own.",
	R.BUILD_VALUE: "A build can be taken only at its announced value.",
}


static func sentence(reason: CassinoResult.Reason) -> String:
	return TEXT[reason]
