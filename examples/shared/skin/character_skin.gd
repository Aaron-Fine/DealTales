# SPDX-License-Identifier: MPL-2.0
class_name CharacterSkin
extends Resource
## How one of the three characters looks and what it is called. Everything
## has a default, so a skin says only what is different.

## Whose place this is: william, emily or james. The key decides how the
## character plays and which lines it says.
@export_enum("william", "emily", "james") var key: String = "william"
## The name on screen. Empty keeps the usual one.
@export var shown_name: String = ""
## The colour of the name and of the mark beside it. It needs a contrast of
## 4.5 to 1 on the panels.
@export var color: Color = Color("e8e2cf")
@export var mark: SpeakerStyle.Shape = SpeakerStyle.Shape.CIRCLE

@export_group("Pictures")
## The face in a round frame, seen as a square. Without one the character is
## drawn from shapes. A mood without a picture of its own uses this one.
@export var face: Texture2D
@export var face_pleased: Texture2D
@export var face_rueful: Texture2D
## The character behind the table, cut off below by its edge. Without one
## the face is used.
@export var figure: Texture2D
@export var figure_pleased: Texture2D
@export var figure_rueful: Texture2D
## How tall the figure is, where the drawn head and shoulders are 60, and
## how far down it goes. The drawn chin is at 9.
@export_range(20.0, 200.0) var figure_height: float = 66.0
@export var figure_bottom: float = 46.0

@export_group("Drawn from shapes")
@export var skin: Color = Color("f0c9a0")
@export var hair: Color = Color("d9d4c8")


## One character with its usual look.
static func usual(who: StringName) -> CharacterSkin:
	var made: CharacterSkin = CharacterSkin.new()
	made.key = who
	match who:
		&"william":
			made.color = Color("f6b26b")
		&"emily":
			made.color = Color("7fd6e8")
			made.mark = SpeakerStyle.Shape.DIAMOND
			made.hair = Color("6b3626")
		&"james":
			made.color = Color("c5e06a")
			made.mark = SpeakerStyle.Shape.TRIANGLE
			made.skin = Color("a86f4a")
			made.hair = Color("2b2320")
	return made


func face_for(mood: CharacterArt.Mood) -> Texture2D:
	return _with_mood(face, face_pleased, face_rueful, mood)


func figure_for(mood: CharacterArt.Mood) -> Texture2D:
	var found: Texture2D = _with_mood(figure, figure_pleased, figure_rueful, mood)
	return found if found != null else face_for(mood)


static func _with_mood(
	calm: Texture2D, pleased: Texture2D, rueful: Texture2D, mood: CharacterArt.Mood
) -> Texture2D:
	if mood == CharacterArt.Mood.PLEASED and pleased != null:
		return pleased
	if mood == CharacterArt.Mood.RUEFUL and rueful != null:
		return rueful
	return calm
