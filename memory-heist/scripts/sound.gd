extends Node
## Every sound is synthesised at startup, so the project ships no audio files.

const RATE := 22050
var _bank := {}
var _foot := 0
## The ears: at the player, turned the way the camera looks.
var _ears: AudioListener3D
var _ambient: AudioStreamPlayer
var _tension: AudioStreamPlayer
var _music: AudioStreamPlayer


func _ready() -> void:
	_ears = AudioListener3D.new()
	add_child(_ears)
	_ears.make_current()
	# Stereo cannot tell front from back, so sounds behind you lose their highs.
	if AudioServer.get_bus_index("Behind") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Behind")
		AudioServer.set_bus_volume_db(AudioServer.bus_count - 1, 4.0)
		var muffle := AudioEffectLowPassFilter.new()
		muffle.cutoff_hz = 900.0
		AudioServer.add_bus_effect(AudioServer.bus_count - 1, muffle)
	_bank = {
		"step0": _footstep(74.0, 420.0),
		"step1": _footstep(69.0, 360.0),
		"step2": _footstep(79.0, 480.0),
		"whisper": _make(0.45, func(t): return _noise() * sin(PI * t / 0.45) * (0.5 + 0.5 * sin(TAU * 17.0 * t)) * 0.22),
		"rasp": _make(0.34, func(t): return (_noise() * (0.45 + 0.55 * absf(sin(TAU * 21.0 * t))) * 0.55 + sin(TAU * 92.0 * t) * 0.35) * sin(PI * t / 0.34) * 0.6),
		"forget": _make(0.9, func(t): return (sin(TAU * (620.0 - 420.0 * t) * t) * 0.35 + _noise() * 0.12) * exp(-t * 3.5)),
		"dive": _make(2.0, func(t): return (_noise() * 0.20 + sin(TAU * (60.0 + 90.0 * t) * t) * 0.45) * smoothstep(0.0, 1.5, t) * smoothstep(2.0, 1.7, t)),
		"place": _make(1.8, func(t): return _arpeggio(t, [523.3, 659.3, 784.0]) * 0.30),
		"splash": _make(0.55, func(t): return _noise() * exp(-t * 7.0) * (0.55 + 0.45 * sin(TAU * (520.0 - 500.0 * t) * t)) * 0.7),
		"tick": _make(0.07, func(t): return sin(TAU * 880.0 * t) * exp(-t * 60.0) * 0.35),
		"scan": _make(0.6, func(t): return (sin(TAU * (260.0 + 700.0 * t) * t) + 0.4 * sin(TAU * (523.0 + 700.0 * t) * t)) * exp(-t * 5.0) * 0.32),
		"hit": _make(0.55, func(t): return (sin(TAU * 1244.0 * t) + sin(TAU * 1661.0 * maxf(0.0, t - 0.08))) * exp(-t * 7.0) * 0.32),
		"spotted": _make(0.5, func(t): return (sin(TAU * 311.0 * t) + sin(TAU * 466.0 * t) + sin(TAU * 659.0 * t)) * exp(-t * 6.0) * 0.27),
		"stolen": _make(1.4, func(t): return signf(sin(TAU * (440.0 if fmod(t, 0.35) < 0.175 else 330.0) * t)) * 0.13 * minf(1.0, (1.4 - t) * 3.0)),
		"caught": _make(1.5, func(t): return _arpeggio(t, [261.6, 329.6, 392.0, 523.3, 784.0]) * 0.30),
		"escaped": _make(1.6, func(t): return _arpeggio(t, [392.0, 311.1, 233.1, 155.6]) * 0.32),
		"denied": _make(0.18, func(t): return signf(sin(TAU * 130.0 * t)) * exp(-t * 14.0) * 0.2),
	}
	# Whole cycles over eight seconds, so the loop has no click.
	_ambient = _loop(func(t): return (sin(TAU * 55.0 * t) * 0.5 + sin(TAU * 82.5 * t) * 0.25 + sin(TAU * 110.25 * t) * 0.16) * (0.75 + 0.25 * sin(TAU * 0.125 * t)) * 0.30, 8.0)
	_tension = _loop(func(t):
		var beat := fmod(t, 0.5)
		return sin(TAU * 62.0 * beat) * exp(-beat * 11.0) * 0.8 + sin(TAU * 196.0 * t) * 0.05 * (1.0 + sin(TAU * 4.0 * t)), 2.0)
	# A music box. It plays quietly under the story scenes.
	_music = _loop(_music_box, 8.0)
	_music.volume_db = -60.0
	_music.play()
	_ambient.volume_db = -8.0
	_tension.volume_db = -60.0
	_ambient.play()
	_tension.play()


const MELODY := [659.3, 784.0, 1046.5, 784.0, 880.0, 784.0, 659.3, 523.3, 587.3, 659.3, 784.0, 659.3, 587.3, 523.3, 440.0, 523.3]


func _music_box(t: float) -> float:
	var value := 0.0
	var beat := int(t * 2.0)
	for back in 3:
		var local := t - (beat - back) * 0.5
		var note: float = MELODY[posmod(beat - back, 16)]
		value += (sin(TAU * note * local) + 0.35 * sin(TAU * note * 3.0 * local) * exp(-local * 6.0)) * exp(-local * 3.2)
	return value * 0.22


## A muffled thud: a low tone that drops as the heel lands, then a softer toe.
## The noise goes through a low-pass filter, so it sounds like a sole on stone and not like a hiss.
func _footstep(tone: float, softness: float) -> AudioStreamWAV:
	var smooth := [0.0, 0.0]
	var amount := 1.0 - exp(-TAU * softness / RATE)
	return _make(0.24, func(t):
		smooth[0] += (_noise() - smooth[0]) * amount
		smooth[1] += (smooth[0] - smooth[1]) * amount
		var value := 0.0
		for hit in [[0.0, 1.0], [0.055, 0.35]]:
			var local: float = t - hit[0]
			if local > 0.0:
				var turn := TAU * (tone * local + 1.9 * (1.0 - exp(-local * 38.0)))
				var body := sin(turn) * exp(-local * 24.0) + 0.35 * sin(turn * 2.0) * exp(-local * 34.0)
				value += hit[1] * minf(1.0, local / 0.003) * (body * 0.62 + smooth[1] * 1.6 * exp(-local * 42.0))
		return value * minf(1.0, (0.24 - t) / 0.03))


## Three takes in turn, so walking does not sound like one sample on repeat.
func _next_step() -> String:
	_foot = (_foot + 1) % 3
	return "step%d" % _foot


func step(volume := 0.0) -> void:
	play(_next_step(), randf_range(0.94, 1.06), volume)


## Call every frame before the shades move.
func listen(spot: Vector3, view: Basis) -> void:
	var right := Vector3(view.x.x, 0, view.x.z).normalized()
	_ears.global_transform = Transform3D(Basis(right, Vector3.UP, right.cross(Vector3.UP)), spot + Vector3.UP * 1.6)


func _noise() -> float:
	return randf() * 2.0 - 1.0


func _arpeggio(t: float, notes: Array) -> float:
	var value := 0.0
	for i in notes.size():
		var local := t - i * 0.11
		if local > 0.0:
			value += sin(TAU * notes[i] * local) * exp(-local * 3.5)
	return value


func _make(seconds: float, wave: Callable) -> AudioStreamWAV:
	var count := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(wave.call(float(i) / RATE), -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream


func _loop(wave: Callable, seconds: float) -> AudioStreamPlayer:
	var stream := _make(seconds, wave)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(seconds * RATE)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	return player


func play(sound: String, pitch := 1.0, volume := 0.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = _bank[sound]
	player.pitch_scale = pitch
	player.volume_db = volume
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func play_at(sound: String, spot: Vector3, volume := 0.0, pitch := 1.0) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = _bank[sound]
	player.volume_db = volume
	player.pitch_scale = pitch
	player.unit_size = 5.0
	player.max_distance = 60.0
	# Clearly left or right, but the far ear still hears a little.
	player.panning_strength = 1.6
	if (spot - _ears.global_position).dot(_ears.global_basis.z) > 1.0:
		player.bus = "Behind"
	add_child(player)
	player.global_position = spot
	player.finished.connect(player.queue_free)
	player.play()


## 0 is calm, 1 is a full chase.
func tension(amount: float, delta: float) -> void:
	_tension.volume_db = lerpf(_tension.volume_db, lerpf(-45.0, -9.0, amount), 1.0 - exp(-delta * 4.0))


func music(amount: float, delta: float) -> void:
	_music.volume_db = lerpf(_music.volume_db, lerpf(-60.0, -9.0, amount), 1.0 - exp(-delta * 2.5))
