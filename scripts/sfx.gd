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
	_make("rain", 3.0, 0.5, [], 0.0, 0.55)
	_sounds.rain.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_sounds.rain.loop_end = 3 * RATE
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
	p.pitch_scale = randf_range(0.92, 1.08)
	p.play()
