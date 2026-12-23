extends Node

const SAMPLE_RATE := 22050
const POOL_SIZE := 12

var muted: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _last_played: Dictionary = {}

func _ready() -> void:
	for _i in range(POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
	_build_sfx_bank()

func toggle_mute() -> bool:
	muted = not muted
	return muted

func play(sfx_name: String, vol_db: float = -10.0, pitch_var: float = 0.08, min_interval: float = 0.045) -> void:
	if muted or not _streams.has(sfx_name):
		return
	var now_s: float = float(Time.get_ticks_msec()) * 0.001
	var prev_s: float = float(_last_played.get(sfx_name, -10.0))
	if now_s - prev_s < min_interval:
		return
	_last_played[sfx_name] = now_s

	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	p.stream = _streams[sfx_name]
	p.volume_db = vol_db
	p.pitch_scale = randf_range(1.0 - pitch_var, 1.0 + pitch_var)
	p.play()

func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var n: int = samples.size()
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var v: int = clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

func _build_sfx_bank() -> void:
	# 1. Crossbow bolt snap
	_streams["bolt"] = _synth_bolt()
	# 2. Melee sword/halberd slash
	_streams["slash"] = _synth_slash()
	# 3. Tesla chain lightning zap
	_streams["tesla"] = _synth_tesla()
	# 4. Fireball / Mortar explosion boom
	_streams["blast"] = _synth_blast()
	# 5. Wet impact / hit thud
	_streams["hit"] = _synth_hit()
	# 6. Heavy critical / gore burst
	_streams["crit"] = _synth_crit()
	# 7. RNG Loot drop chime
	_streams["loot"] = _synth_loot()
	# 8. Warhorn Rally / Skill activation
	_streams["horn"] = _synth_horn()
	# 9. Rift Portal teleport shimmer
	_streams["portal"] = _synth_portal()

func _synth_bolt() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.08)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var ph: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = pow(1.0 - t, 2.4)
		var freq: float = lerpf(620.0, 190.0, t)
		ph += TAU * freq / float(SAMPLE_RATE)
		buf[i] = (sin(ph) * 0.55 + randf_range(-0.35, 0.35) * (1.0 - t)) * env * 0.55
	return _make_wav(buf)

func _synth_slash() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.13)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var ph: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = sin(t * PI) * (1.0 - t * 0.4)
		var freq: float = lerpf(880.0, 220.0, t)
		ph += TAU * freq / float(SAMPLE_RATE)
		buf[i] = (randf_range(-0.6, 0.6) * 0.65 + sin(ph) * 0.35) * env * 0.48
	return _make_wav(buf)

func _synth_tesla() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.18)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var ph: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = pow(1.0 - t, 1.5)
		var freq: float = 420.0 + sin(t * 75.0) * 260.0 + randf_range(-80.0, 80.0)
		ph += TAU * freq / float(SAMPLE_RATE)
		var sq: float = 1.0 if sin(ph) >= 0.0 else -1.0
		buf[i] = (sq * 0.35 + randf_range(-0.5, 0.5) * 0.45) * env * 0.48
	return _make_wav(buf)

func _synth_blast() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.32)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var ph: float = 0.0
	var lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = pow(1.0 - t, 1.8)
		var freq: float = lerpf(135.0, 38.0, t)
		ph += TAU * freq / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.18)
		buf[i] = (sin(ph) * 0.65 + lp * 0.55) * env * 0.72
	return _make_wav(buf)

func _synth_hit() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.07)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var ph: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = pow(1.0 - t, 2.6)
		ph += TAU * lerpf(210.0, 65.0, t) / float(SAMPLE_RATE)
		buf[i] = (sin(ph) * 0.7 + randf_range(-0.3, 0.3)) * env * 0.50
	return _make_wav(buf)

func _synth_crit() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.14)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var ph1: float = 0.0
	var ph2: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = pow(1.0 - t, 2.0)
		ph1 += TAU * lerpf(320.0, 72.0, t) / float(SAMPLE_RATE)
		ph2 += TAU * lerpf(980.0, 440.0, t) / float(SAMPLE_RATE)
		buf[i] = (sin(ph1) * 0.6 + sin(ph2) * 0.25 + randf_range(-0.4, 0.4) * 0.35) * env * 0.62
	return _make_wav(buf)

func _synth_loot() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.28)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var ph: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var freq: float = 659.25 if t < 0.35 else (880.0 if t < 0.65 else 1174.66)
		var env: float = pow(1.0 - t, 1.3)
		ph += TAU * freq / float(SAMPLE_RATE)
		buf[i] = (sin(ph) * 0.7 + sin(ph * 2.0) * 0.25) * env * 0.45
	return _make_wav(buf)

func _synth_horn() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.48)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var ph: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = minf(1.0, t * 8.0) * pow(1.0 - t, 0.9)
		var freq: float = lerpf(165.0, 196.0, minf(1.0, t * 2.5))
		ph += TAU * freq / float(SAMPLE_RATE)
		buf[i] = (sin(ph) * 0.55 + sin(ph * 2.0) * 0.28 + sin(ph * 3.0) * 0.14) * env * 0.52
	return _make_wav(buf)

func _synth_portal() -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * 0.55)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var ph1: float = 0.0
	var ph2: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = sin(t * PI)
		ph1 += TAU * lerpf(140.0, 520.0, t) / float(SAMPLE_RATE)
		ph2 += TAU * lerpf(280.0, 780.0, t) / float(SAMPLE_RATE)
		buf[i] = (sin(ph1) * 0.5 + sin(ph2) * 0.35) * env * 0.50
	return _make_wav(buf)
