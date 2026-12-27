# SPDX-License-Identifier: MPL-2.0
class_name TableSkin
extends Resource
## Everything a host changes to make the tables look like its own story:
## the cards, the characters, the room, the fonts and the colours.
##
## A new skin is the look of the examples. Save one as a .tres file, change
## what should differ in the inspector and either name the file in the
## project setting [constant SETTING] or call [method wear] before a table
## is built. A table that is already up keeps what it was built with.

const SETTING: String = "dealtales/table_skin"

static var _worn: TableSkin
static var _cast: Dictionary[StringName, CharacterSkin] = {}

@export_group("Cards")
@export var paper: Color = Color("fdf9ee")
@export var rim: Color = Color("b9ae93")
@export var card_gold: Color = Color("d9b566")
## One colour for each suit, so a deck can have two or four.
@export var clubs: Color = Color("20232b")
@export var diamonds: Color = Color("b3261e")
@export var spades: Color = Color("20232b")
@export var hearts: Color = Color("b3261e")
@export var back_color: Color = Color("7a2230")
@export var back_mark: Color = Color(0.851, 0.71, 0.4, 0.62)
## A picture of the whole back, 96 by 134 or a multiple of it. It covers the
## colours above.
@export var back: Texture2D
## Pictures of whole faces by card ID, such as "QS" or "TH". They cover all
## that is printed here, the corner too. Cards without one are drawn.
@export var faces: Dictionary[StringName, Texture2D] = {}
## A folder with whole faces named for the card IDs, such as QS.png. A
## picture in [member faces] wins over the folder.
@export_dir var face_folder: String = ""
## Pictures for the middle of a court or any other card by card ID, 50 by
## 108 or a multiple of it. The corner is still printed.
@export var middles: Dictionary[StringName, Texture2D] = {}

@export_group("Characters")
## Those who look or are called different. The others stay as they are.
@export var characters: Array[CharacterSkin] = []
## What the characters say. A line missing from a file is said by the table
## in the words of the rules. An empty place keeps the usual file.
@export var hand_lines: DialogueResource
@export var trick_lines: DialogueResource
@export var duel_lines: DialogueResource
@export var table_talk: DialogueResource

@export_group("Room")
## A picture behind the table instead of the wall and its window.
@export var backdrop: Texture2D
## Laid over the picture, so that pale text can be read on a bright one.
@export var backdrop_shade: Color = Color(0.04, 0.07, 0.12, 0.5)
## No wall at all: what the host has behind the table shows.
@export var open_room: bool = false
@export var wall: Color = Color("3b2a35")
@export var window_frame: Color = Color("6d4629")
@export var night: Color = Color("24365c")
@export var moon: Color = Color("f6e7b0")
## The cloth of each game, so a glance tells which one is on the table.
@export var cloths: Dictionary[StringName, Color] = {
	&"hearts": Color("1f6a4b"),
	&"cassino": Color("1f5566"),
	&"cribbage": Color("6a3a2c"),
	&"gin": Color("40386b"),
}

@export_group("Panels and text")
@export var interface_font: Font = preload(
	"res://examples/fonts/atkinson-hyperlegible-next/AtkinsonHyperlegibleNext-Regular.ttf"
)
@export var interface_bold_font: Font = preload(
	"res://examples/fonts/atkinson-hyperlegible-next/AtkinsonHyperlegibleNext-Bold.ttf"
)
@export
var dialogue_font: Font = preload("res://examples/fonts/source-serif-4/SourceSerif4-Regular.ttf")
@export var felt: Color = Color("1f5c42")
@export var felt_dark: Color = Color("17452f")
@export var text: Color = Color("f4f1e6")
@export var text_muted: Color = Color("b9cdbf")
@export var title: Color = Color("ffe9b8")
@export var panel: Color = Color(0.05, 0.07, 0.09, 0.94)
@export var ink_panel: Color = Color("17231f")
@export var panel_border: Color = Color("cdb374")
@export var button: Color = Color("17332a")
@export var button_hover: Color = Color("24493d")
@export var button_pressed: Color = Color("0f231c")
## Marks what the learner may act on now, and nothing else.
@export var accent: Color = Color("f2b705")
## The quiet gold of rims, rings and titles.
@export var gold: Color = Color("e0bd6a")
@export var focus: Color = Color("3fa9ff")


## The skin in use. The first call loads the one the project names.
static func worn() -> TableSkin:
	if _worn == null:
		var path: String = str(ProjectSettings.get_setting(SETTING, ""))
		var named: TableSkin = null
		if not path.is_empty():
			named = load(path) as TableSkin
			if named == null:
				push_error("%s names no TableSkin: %s" % [SETTING, path])
		wear(named)
	return _worn


## Puts a skin on every table built from now on, with its names. Null is the
## look of the examples.
static func wear(skin: TableSkin) -> void:
	_worn = skin if skin != null else TableSkin.new()
	_cast.clear()
	CastNames.reset()
	for each: CharacterSkin in _worn.characters:
		if each == null:
			continue
		_cast[StringName(each.key)] = each
		if not each.shown_name.is_empty() and not CastNames.rename(each.key, each.shown_name):
			push_error("the name %s cannot be used for %s" % [each.shown_name, each.key])


## The look of a character by name, usual or shown. Null for anybody else.
static func character(who: String) -> CharacterSkin:
	worn()
	var key: StringName = CastNames.key_of(who)
	if key == &"":
		return null
	if not _cast.has(key):
		_cast[key] = CharacterSkin.usual(key)
	return _cast[key]


func ink(suit: PlayingCard.Suit) -> Color:
	match suit:
		PlayingCard.Suit.CLUBS:
			return clubs
		PlayingCard.Suit.DIAMONDS:
			return diamonds
		PlayingCard.Suit.SPADES:
			return spades
	return hearts


## The picture of a whole face, or null when the face is to be drawn.
func face_of(card: PlayingCard) -> Texture2D:
	if faces.has(card.id):
		return faces[card.id]
	if face_folder.is_empty():
		return null
	for ending: String in ["png", "webp", "svg"]:
		var path: String = face_folder.path_join("%s.%s" % [card.id, ending])
		if ResourceLoader.exists(path):
			faces[card.id] = load(path) as Texture2D
			return faces[card.id]
	return null
