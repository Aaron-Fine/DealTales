# SPDX-License-Identifier: MPL-2.0
extends PanelContainer
## The gaps below the three fans, outside the trick and the status strip.

signal cleared

const POSITIONS: Dictionary[String, Vector2] = {
	"William": Vector2(306, 156),
	"Emily": Vector2(960, 337),
	"James": Vector2(20, 337),
}
const READ_SECONDS: float = 3.0

var _badge: SpeakerBadge = SpeakerBadge.new()
var _words: Label = ExampleStyle.label("", 17)
var _box: StyleBoxFlat = ExampleStyle.panel_box()
var _expiry: Timer = Timer.new()


func _init() -> void:
	name = "RemarkBubble"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_content_margin_all(9)
	add_theme_stylebox_override("panel", _box)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	row.add_child(_badge)
	row.add_child(_words)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_words.accessibility_live = AccessibilityServer.LIVE_POLITE
	_expiry.one_shot = true
	_expiry.timeout.connect(clear)
	add_child(_expiry)
	hide()


func say(speaker: String, words: String) -> void:
	position = POSITIONS[speaker]
	size = Vector2(266 if speaker == "William" else 300, 0)
	_badge.shape = SpeakerStyle.shape(speaker)
	_badge.color = SpeakerStyle.color(speaker)
	_box.border_color = _badge.color
	_words.accessibility_name = "%s. %s" % [speaker, words]
	_words.text = words
	show()
	_expiry.start(READ_SECONDS)


func clear() -> void:
	if not visible:
		return
	_expiry.stop()
	hide()
	_words.text = ""
	_words.accessibility_name = ""
	cleared.emit()
