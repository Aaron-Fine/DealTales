# SPDX-License-Identifier: MPL-2.0
class_name TableSound
extends Node
## A few voices on a bus of their own for the table's clips.
##
## [method halt] stops every voice and refuses new ones until
## [method resume]. The table halts when its session closes or its motion
## is cancelled and resumes when it is dealt again, so a listener that runs
## after the close in the same signal dispatch cannot start a sound.

const SLIDE: AudioStream = preload("res://examples/shared/casino/card-slide-2.ogg")
const PLACE: AudioStream = preload("res://examples/shared/casino/card-place-1.ogg")
const FAN: AudioStream = preload("res://examples/shared/casino/card-fan-1.ogg")
const TICK: AudioStream = preload("res://examples/shared/casino/chip-lay-1.ogg")
const QUEEN: AudioStream = preload("res://examples/shared/casino/chips-collide-1.ogg")
const REFUSE: AudioStream = preload("res://examples/shared/casino/card-shove-2.ogg")

var muted: bool = false:
	set(value):
		muted = value
		if is_inside_tree():
			AudioServer.set_bus_mute(AudioServer.get_bus_index(_bus), muted)
## How many clips were started since this node was made. Bookkeeping for
## tests: it does not depend on the audio driver.
var started: int = 0
## True between [method halt] and [method resume].
var halted: bool = false
var _bus: StringName
var _voices: Array[AudioStreamPlayer] = []


func _ready() -> void:
	_bus = StringName("DealTales %d" % get_instance_id())
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, _bus)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(_bus), muted)
	for index: int in range(5):
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(voice)
		voice.bus = _bus
		_voices.append(voice)


func _exit_tree() -> void:
	stop()
	AudioServer.remove_bus(AudioServer.get_bus_index(_bus))


func stop() -> void:
	for voice: AudioStreamPlayer in _voices:
		voice.stop()


func halt() -> void:
	halted = true
	stop()


func resume() -> void:
	halted = false


## Voices that are sounding now.
func active_voices() -> int:
	var count: int = 0
	for voice: AudioStreamPlayer in _voices:
		if voice.playing:
			count += 1
	return count


func click() -> void:
	play(TICK, -20.0, 1.45)


func play(clip: AudioStream, db: float = -10.0, pitch: float = 1.0) -> void:
	if muted or halted or not is_inside_tree():
		return
	for voice: AudioStreamPlayer in _voices:
		if not voice.playing:
			voice.stream = clip
			voice.volume_db = db
			voice.pitch_scale = pitch
			voice.play()
			started += 1
			return
