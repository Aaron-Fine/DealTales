# SPDX-License-Identifier: MPL-2.0
@abstract class_name DuelJudge
extends RefCounted
## Looks at a move the learner is about to make, from the learner's own
## view and nothing else, and says whether there is something to learn
## from it. It never sees the other hand or what comes next, so luck can
## neither earn praise nor cause a remark.

@abstract func judge(view: DuelView, move: DuelMove) -> DuelVerdict
