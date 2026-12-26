extends Node
## Procedural audio synthesizer so Ridge Sniper has crisp SFX with zero external audio files.

const SAMPLE_RATE := 22050

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0

func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_build_sounds()

func play(sound_name: String, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not GameState.sound_enabled:
		return
	var stream: AudioStreamWAV = _streams.get(sound_name)
	if stream == null:
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()

func _build_sounds() -> void:
	_streams["sniper"] = _gen_shot(0.32, 0.95, 110.0, 22.0)
	_streams["carbine"] = _gen_shot(0.11, 0.65, 180.0, 40.0)
	_streams["enemy_shot"] = _gen_shot(0.14, 0.45, 160.0, 34.0)
	_streams["explosion"] = _gen_shot(0.65, 1.0, 65.0, 8.0)
	_streams["hit"] = _gen_tone(0.06, 1400.0, 600.0, 0.35)
	_streams["headshot"] = _gen_tone(0.11, 1850.0, 920.0, 0.5)
	_streams["pickup"] = _gen_tone(0.18, 520.0, 1040.0, 0.4)
	_streams["reload"] = _gen_click(0.14)
	_streams["knife"] = _gen_shot(0.09, 0.35, 900.0, 28.0)
	_streams["damage"] = _gen_tone(0.14, 180.0, 90.0, 0.45)

func _gen_shot(duration: float, gain: float, low_hz: float, decay: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(low_hz * 100.0)
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * decay)
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.72 + noise * 0.28
		var punch := sin(TAU * low_hz * t * exp(-t * 6.0)) * exp(-t * 14.0)
		var s := clampf((noise * 0.55 + lp * 0.45 + punch * 0.7) * env * gain, -1.0, 1.0)
		var pcm := int(s * 32767.0)
		data.encode_s16(i * 2, pcm)
	return _make_wav(data)

func _gen_tone(duration: float, f0: float, f1: float, gain: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / duration
		var freq := lerpf(f0, f1, u)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := (1.0 - u) * minf(1.0, t * 80.0)
		var s := clampf(sin(phase) * env * gain, -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32767.0))
	return _make_wav(data)

func _gen_click(duration: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var hit1 := exp(-absf(t - 0.02) * 180.0)
		var hit2 := exp(-absf(t - 0.09) * 160.0)
		var env := hit1 + hit2 * 0.8
		var s := clampf((rng.randf_range(-1.0, 1.0) * 0.6 + sin(TAU * 480.0 * t) * 0.4) * env * 0.45, -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32767.0))
	return _make_wav(data)

func _make_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

