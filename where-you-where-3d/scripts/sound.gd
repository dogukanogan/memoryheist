extends Node
## Every sound is synthesised at startup, so the project ships no audio files.

const RATE := 22050
var _bank := {}
var _ambient: AudioStreamPlayer
var _tension: AudioStreamPlayer


func _ready() -> void:
	_bank = {
		"step": _make(0.09, func(t): return (sin(TAU * 95.0 * t) + _noise() * 0.5) * exp(-t * 55.0) * 0.5),
		"thief_step": _make(0.07, func(t): return (_noise() * 0.6 + sin(TAU * 240.0 * t) * 0.4) * exp(-t * 70.0) * 0.5),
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
	_ambient.volume_db = -8.0
	_tension.volume_db = -60.0
	_ambient.play()
	_tension.play()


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
	player.unit_size = 9.0
	player.max_distance = 60.0
	add_child(player)
	player.global_position = spot
	player.finished.connect(player.queue_free)
	player.play()


## 0 is calm, 1 is a full chase.
func tension(amount: float, delta: float) -> void:
	_tension.volume_db = lerpf(_tension.volume_db, lerpf(-45.0, -9.0, amount), 1.0 - exp(-delta * 4.0))
