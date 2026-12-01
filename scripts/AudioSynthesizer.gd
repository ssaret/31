extends Node
## Процедурный звук на AudioStreamGenerator: ни одного аудиофайла в проекте.

const RATE := 11025.0
const MAX_VOICES := 14
# индексы полей голоса: [t, len, f0, f1, wave, vol, phase]
const T := 0
const LEN := 1
const F0 := 2
const F1 := 3
const W := 4
const VOL := 5
const PH := 6
const SINE := 0
const SQUARE := 1
const SAW := 2
const NOISE := 3

const PATTERNS := [
	[0, 2, 4, 2, 3, 2, 1, 2, 0, 2, 4, 5, 4, 3, 2, 1],
	[0, 4, 2, 4, 5, 4, 2, 4, 0, 4, 2, 4, 6, 5, 4, 2],
	[4, 2, 0, 2, 4, 5, 4, 2, 3, 1, 0, 1, 3, 4, 3, 1],
	[0, 2, 4, 5, 7, 5, 4, 2, 0, 2, 4, 5, 6, 5, 4, 2],
]
const SCALE := [0, 3, 5, 7, 10, 12, 15, 17]
const ROOTS := [220.0, 293.66, 261.63, 329.63]
const STEP_SAMPLES := 2756

var player: AudioStreamPlayer
var pb: AudioStreamGeneratorPlayback
var voices: Array = []
var muted := false
var _mus_left := 0
var _mus_step := 0


func _ready() -> void:
	muted = GameState.muted
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.2
	player = AudioStreamPlayer.new()
	player.stream = gen
	add_child(player)
	player.play()
	pb = player.get_stream_playback() as AudioStreamGeneratorPlayback


func set_muted(m: bool) -> void:
	muted = m
	GameState.muted = m
	voices.clear()


func _add(f0: float, f1: float, dur: float, wave: int, vol: float, delay: float = 0.0) -> void:
	if voices.size() >= MAX_VOICES:
		voices.pop_front()
	voices.append([-delay * RATE, dur * RATE, f0, f1, float(wave), vol, 0.0])


func _process(_d: float) -> void:
	if pb == null:
		return
	var n := pb.get_frames_available()
	if n <= 0:
		return
	var buf := PackedVector2Array()
	buf.resize(n)
	if muted:
		pb.push_buffer(buf)
		return
	for i in n:
		_music_tick()
		var s := 0.0
		for v in voices:
			if v[T] < 0.0:
				v[T] += 1.0
				continue
			var k: float = v[T] / v[LEN]
			if k >= 1.0:
				continue
			var f: float = v[F0] + (v[F1] - v[F0]) * k
			v[PH] += TAU * f / RATE
			var w: int = int(v[W])
			var x := 0.0
			if w == SINE:
				x = sin(v[PH])
			elif w == SQUARE:
				x = 1.0 if sin(v[PH]) > 0.0 else -1.0
			elif w == SAW:
				x = fmod(v[PH] / TAU, 1.0) * 2.0 - 1.0
			else:
				x = randf() * 2.0 - 1.0
			var env: float = minf(1.0, v[T] / 60.0) * (1.0 - k) * (1.0 - k)
			s += x * env * v[VOL]
			v[T] += 1.0
		buf[i] = Vector2(s, s) * 0.5
	pb.push_buffer(buf)
	var j := voices.size() - 1
	while j >= 0:
		if voices[j][T] >= voices[j][LEN]:
			voices.remove_at(j)
		j -= 1


func _music_tick() -> void:
	_mus_left -= 1
	if _mus_left > 0:
		return
	_mus_left = STEP_SAMPLES
	var lv := clampi(GameState.level - 1, 0, 3)
	var pat: Array = PATTERNS[lv]
	var root: float = ROOTS[lv]
	var idx: int = pat[_mus_step % pat.size()]
	var semi: int = SCALE[idx % SCALE.size()]
	var f := root * pow(2.0, semi / 12.0)
	_add(f, f, 0.22, SINE if lv != 1 else SAW, 0.045)
	if _mus_step % 4 == 0:
		_add(root * 0.5, root * 0.5, 0.45, SINE, 0.08)
	_mus_step += 1


func sfx(n: String) -> void:
	if muted:
		return
	match n:
		"click":
			_add(1200, 800, 0.03, SQUARE, 0.12)
		"tick":
			_add(900, 700, 0.025, SQUARE, 0.10)
		"chip":
			_add(2200, 2200, 0.05, SINE, 0.25)
			_add(3100, 3100, 0.08, SINE, 0.2, 0.04)
		"coin":
			_add(1500, 1900, 0.12, SINE, 0.25)
			_add(2300, 2300, 0.18, SINE, 0.2, 0.07)
		"stop":
			_add(170, 90, 0.12, SINE, 0.5)
			_add(0, 0, 0.05, NOISE, 0.15)
		"reel":
			_add(0, 0, 0.04, NOISE, 0.12)
		"win":
			_add(523, 523, 0.12, SINE, 0.3)
			_add(659, 659, 0.12, SINE, 0.3, 0.1)
			_add(784, 784, 0.2, SINE, 0.3, 0.2)
		"bigwin":
			for i in 6:
				_add(523 * pow(1.26, i % 4), 523 * pow(1.26, i % 4), 0.14, SQUARE, 0.14, i * 0.09)
			_add(1047, 1047, 0.5, SINE, 0.3, 0.55)
		"jackpot":
			for i in 10:
				var f := 440.0 * pow(1.122, i)
				_add(f, f * 1.01, 0.16, SQUARE, 0.12, i * 0.08)
			_add(1568, 1568, 0.9, SINE, 0.3, 0.85)
			_add(0, 0, 0.6, NOISE, 0.1, 0.8)
		"lose":
			_add(300, 140, 0.35, SAW, 0.22)
		"whoosh":
			_add(0, 0, 0.5, NOISE, 0.18)
			_add(200, 900, 0.5, SINE, 0.1)
		"rocket":
			_add(300, 1500, 0.8, SAW, 0.12)
		"explode":
			_add(0, 0, 0.55, NOISE, 0.5)
			_add(130, 35, 0.5, SINE, 0.6)
		"flip":
			_add(600, 900, 0.1, SINE, 0.2)
		"card":
			_add(0, 0, 0.05, NOISE, 0.2)
			_add(320, 260, 0.05, SINE, 0.2)
		"ball":
			_add(1500, 1200, 0.03, SINE, 0.15)
		"gem":
			_add(1000, 2000, 0.12, SINE, 0.22)
		"levelup":
			for i in 5:
				_add(392 * pow(1.26, i), 392 * pow(1.26, i), 0.2, SQUARE, 0.14, i * 0.12)
		_:
			_add(800, 800, 0.05, SINE, 0.15)
