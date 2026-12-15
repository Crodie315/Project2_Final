class_name Sfx
extends Node
## Plays the sound effects in res://audio/. Missing files are skipped quietly,
## so you can delete or replace any .wav with your own sound of the same name
## (for example, record real "Help!" cries and save them over help_*.wav).

const DIR := "res://audio/"

static var _cache := {}


## Loads (once) and returns a sound, or null if the file doesn't exist.
static func get_stream(sound_name: String) -> AudioStream:
	if _cache.has(sound_name):
		return _cache[sound_name]
	var path := DIR + sound_name + ".wav"
	var stream: AudioStream = load(path) if ResourceLoader.exists(path) else null
	_cache[sound_name] = stream
	return stream


func play(sound_name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := get_stream(sound_name)
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Plays a sound at a place in the world, so you hear which direction it comes from.
static func play_at(parent: Node3D, sound_name: String, volume_db: float = 0.0, pitch: float = 1.0, unit_size: float = 25.0, max_db: float = 3.0) -> void:
	var stream := get_stream(sound_name)
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.unit_size = unit_size
	p.max_db = max_db
	p.max_distance = 400.0
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Loads a sound set to loop forever (fire, rotor). Returns null if the file is missing.
static func load_loop(sound_name: String) -> AudioStream:
	var path := DIR + sound_name + ".wav"
	if not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path)
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return stream
