# SPDX-License-Identifier: MPL-2.0
extends RefCounted
## Which of a hand's cards the table really shows, for the leak scan of
## the hand driver: a card counts as seen by the learner only once its
## face is shown, not from the moment the board holds a node for it.


## The cards of [param nodes] whose faces are shown within [param screen].
static func ids(nodes: Array[Card], screen: Rect2) -> Array[StringName]:
	var shown: Array[StringName] = []
	for node: Card in nodes:
		var data: LessonCardData = node.card_data as LessonCardData
		if data != null and data.playing_card != null and why_hidden(node, screen) == "":
			shown.append(data.playing_card.id)
	return shown


## Why the card's face is not shown, or nothing. A card back, a card
## turned face down, a hidden or transparent node and a card parked off
## the screen show no face. A node added in this very frame has no size
## yet: it is drawn when the frame ends, so it counts as shown.
static func why_hidden(node: Card, screen: Rect2) -> String:
	if node is CardTable.CardBack:
		return "a card back"
	if not node.is_front_face:
		return "face down"
	# Simple Cards hides the button itself in Card.set_card_size().
	# Its self_modulate does not affect the child that draws the face.
	var face: LessonCardFace = node.get_layout() as LessonCardFace
	if face == null or not face.is_visible_in_tree() or face.card_resource != node.card_data:
		return "missing or hidden face"
	if node.modulate.a <= 0.0 or face.modulate.a <= 0.0 or face.self_modulate.a <= 0.0:
		return "transparent"
	var box: Rect2 = face.get_global_rect()
	box.position += face.art_shift()
	if box.has_area() and not screen.intersects(box):
		return "off the screen at %s" % box
	return ""


## Review cards overlap only within a fan, leaving every rank and suit exposed.
static func review_layout(panel: Control) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var screen: Rect2 = panel.get_global_rect()
	var boxes: Dictionary[Control, Rect2] = {}
	for node: Node in panel.find_children("*", "Control", true, false):
		var item: Control = node as Control
		if not (item is Label or item is Button or item is LessonCardFace or item is SpeakerBadge):
			continue
		var box: Rect2 = item.get_global_rect()
		var label: Label = item as Label
		if not item.is_visible_in_tree() or not box.has_area() or not screen.encloses(box):
			problems.append("%s outside review at %s" % [item, box])
		if label != null and label.get_visible_line_count() < label.get_line_count():
			problems.append("Clipped: %s" % label.text)
		for other: Control in boxes:
			if not box.intersects(boxes[other]):
				continue
			var offset: Vector2 = (box.position - boxes[other].position).abs()
			if (
				item is LessonCardFace
				and (item as LessonCardFace).fanned
				and other is LessonCardFace
				and (other as LessonCardFace).fanned
				and offset.y <= 12
				and offset.x >= 28
			):
				continue
			problems.append("%s %s overlaps %s %s" % [item, box, other, boxes[other]])
		boxes[item] = box
	return problems


static func review_cards(panel: Control, marked: bool) -> Array[StringName]:
	var cards: Array[StringName] = []
	for node: Node in panel.find_children("*", "", true, false):
		var face: LessonCardFace = node as LessonCardFace
		if (
			face != null
			and face.fanned
			and face.is_visible_in_tree()
			and (not marked or face.winner)
		):
			cards.append(CardPicture.card_of(face).id)
	return cards
