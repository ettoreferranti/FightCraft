extends Node
## All sounds are synthesised at startup, so there are no audio files.

const RATE := 22050
var _sounds := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _background := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	add_child(_background)
	# name: length, noise amount, tones, decay, low-pass (0..1, lower = duller)
	_make("swing", 0.16, 0.5, [], 14.0, 0.12)
	_make("hit", 0.22, 0.8, [95.0, 140.0], 16.0, 0.35)
	_make("clang", 0.5, 0.25, [820.0, 1310.0, 2140.0], 9.0, 0.9)
	_make("clink", 0.15, 0.2, [1900.0, 2700.0], 30.0, 0.9)
	_make("smash", 0.9, 1.0, [55.0, 80.0], 5.0, 0.22)
	_make("thud", 0.3, 0.6, [60.0], 12.0, 0.15)
	_make("step", 0.09, 0.7, [70.0], 45.0, 0.2)
	_make("creak", 0.45, 0.5, [173.0, 231.0, 310.0], 5.0, 0.3)
	_make("arrow", 0.2, 0.3, [420.0], 22.0, 0.5)
	_make("win", 1.2, 0.0, [392.0, 494.0, 587.0], 2.5, 1.0)
	_make("tick", 0.12, 0.0, [660.0], 25.0, 1.0)
	_make("parry", 0.8, 0.12, [1175.0, 1760.0, 2637.0, 3520.0], 5.5, 0.9)
	_make("boom", 1.6, 1.4, [36.0, 52.0], 3.0, 0.1)
	_make("hiss", 1.5, 0.5, [], 0.6, 0.95)
	_make("skate", 0.32, 0.5, [], 9.0, 0.8)
	_make("rustle", 0.55, 0.9, [], 6.0, 0.6)
	_make("sizzle", 0.4, 0.5, [], 7.0, 0.7)
	_make("thunder", 2.2, 1.3, [41.0], 1.8, 0.16)
	_make("rumble", 5.5, 1.5, [27.0, 34.0, 41.0], 0.25, 0.05)
	_tune("ho", 0.9, [[0.0, 0.22, 98.0, 1.0], [0.28, 0.22, 92.0, 1.0], [0.56, 0.3, 82.0, 1.0]])
	_tune("boing", 0.4, [[0.0, 0.12, 130.0, 0.9], [0.05, 0.14, 196.0, 0.8], [0.12, 0.26, 294.0, 0.7]])
	_make("roar", 1.7, 1.3, [62.0, 91.0, 118.0, 171.0], 1.7, 0.2)
	_make("growl", 0.9, 0.9, [48.0, 73.0, 97.0], 3.0, 0.12)
	_make("breath", 1.5, 1.3, [], 1.6, 0.3)
	_make("snap", 0.3, 0.9, [130.0, 410.0], 18.0, 0.6)
	_make("flap", 0.4, 1.4, [], 9.0, 0.07)
	_make("rain", 3.0, 0.5, [], 0.0, 0.55)
	_sounds.rain.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_sounds.rain.loop_end = 3 * RATE
	# a drum, a low bell and a falling phrase for the defeated; a fanfare for the champion
	_tune("defeat", 1.7, [[0.0, 0.5, 55.0, 1.0], [0.0, 1.6, 98.0, 0.5], [0.05, 0.28, 293.7, 0.45], [0.3, 0.28, 233.1, 0.45], [0.55, 1.1, 146.8, 0.6]])
	_tune("champion", 3.6, [[0.0, 0.16, 392.0, 0.5], [0.18, 0.16, 392.0, 0.5], [0.36, 0.16, 392.0, 0.5],
		[0.54, 0.5, 523.3, 0.5], [0.54, 0.5, 329.6, 0.3], [1.08, 0.24, 659.3, 0.5], [1.34, 0.24, 587.3, 0.5],
		[1.6, 0.24, 659.3, 0.5], [1.86, 1.7, 784.0, 0.5], [1.86, 1.7, 523.3, 0.35], [1.86, 1.7, 659.3, 0.3], [1.86, 1.7, 130.8, 0.45]])
	_tune("crown", 1.0, [[0.0, 0.12, 784.0, 0.4], [0.09, 0.12, 987.8, 0.4], [0.18, 0.12, 1174.7, 0.4], [0.27, 0.6, 1568.0, 0.45]])
	_make("go", 0.5, 0.0, [880.0, 1320.0], 6.0, 1.0)


func _make(id: String, length: float, noise: float, tones: Array, decay: float, lowpass: float) -> void:
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		low += (randf_range(-1.0, 1.0) - low) * lowpass
		var v := low * noise * (1.0 + (1.0 - lowpass) * 2.0)
		for f in tones:
			v += sin(TAU * f * t) * 0.5 / tones.size()
		v *= exp(-t * decay) * minf(1.0, i / 60.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	_sounds[id] = s


## A melody on something like a trumpet. Notes: [start, length, pitch, loudness]
func _tune(id: String, length: float, notes: Array) -> void:
	var n := int(length * RATE)
	var mix := PackedFloat32Array()
	mix.resize(n)
	for note in notes:
		var from := int(note[0] * RATE)
		var count := mini(int(note[1] * RATE), n - from)
		var turn: float = TAU * note[2] / RATE
		for i in count:
			var p := i * turn
			var left := 1.0 - float(i) / count
			mix[from + i] += (sin(p) + 0.5 * sin(p * 2.0) + 0.3 * sin(p * 3.0) + 0.15 * sin(p * 4.0)) * note[3] * 0.4 * minf(1.0, i / 400.0) * minf(1.0, left * 5.0) * (0.45 + 0.55 * left)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(mix[i], -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	_sounds[id] = s


func ambience(id: String) -> void:
	_background.stop()
	if id:
		_background.stream = _sounds[id]
		_background.volume_db = -22.0
		_background.play()


func play(id: String, db := -6.0) -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _sounds[id]
	p.volume_db = db
	p.pitch_scale = 1.0 if id in ["defeat", "champion"] else randf_range(0.92, 1.08)
	p.play()
