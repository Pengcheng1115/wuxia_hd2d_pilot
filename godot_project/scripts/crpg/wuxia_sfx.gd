extends Node

## 《青溪寒刃》M4-B 零外部依赖程序化武侠战斗与 UI 音效合成引擎
## 在内存中按 22050Hz 16-bit Mono 合成真实声学包络 WAV（无需外部素材，0 版权风险，即开即响！）
## 涵盖：拔刀挥斩、重掌震击、碎酒坛泼酒、烈酒燃火海、寒冰银针、弩箭破空、破势金钟震裂、
##      步履轻踩、玉石点击、选招共鸣、回合更迭战鼓、疗伤清音。

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 10

var _bank: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _cursor: int = 0
var _enabled: bool = true


func setup(silent_headless: bool = false) -> void:
	_enabled = not silent_headless
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "WuxiaSfxPlayer_%d" % i
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)
	_build_sound_bank()


func play(sfx_id: String, pitch_jitter: float = 0.06, vol_offset_db: float = 0.0) -> void:
	if not _enabled or not _bank.has(sfx_id) or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_cursor % _players.size()]
	_cursor = (_cursor + 1) % _players.size()
	p.stream = _bank[sfx_id] as AudioStreamWAV
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.volume_db = -5.5 + vol_offset_db
	p.play()


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var n := samples.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var v := clampi(int(round(samples[i] * 32760.0)), -32767, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _build_sound_bank() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261130

	# 1. ui_click: Crisp celadon-jade tap (short resonant bell transient)
	_bank["ui_click"] = _synth_tone_burst(0.065, 1180.0, 1420.0, 42.0, 0.28, 0.08, rng)
	# 2. skill_select: Deep jade-bronze chime
	_bank["skill_select"] = _synth_dual_chime(0.14, 528.0, 792.0, 20.0, 0.34)
	# 3. ui_cancel: Low muted wood clack
	_bank["ui_cancel"] = _synth_tone_burst(0.07, 310.0, 190.0, 46.0, 0.30, 0.14, rng)
	# 4. turn_start: Deep war drum + subtle bronze chime
	_bank["turn_start"] = _synth_turn_drum(0.32, rng)
	# 5. step: Soft stone boot tap
	_bank["step"] = _synth_tone_burst(0.055, 165.0, 95.0, 58.0, 0.22, 0.45, rng)
	# 6. blade_slash: Metallic whoosh + bright steel ring
	_bank["blade_slash"] = _synth_blade_slash(0.24, 1.0, rng)
	# 7. heavy_execute: Deep ripping cross-slash + steel resonance
	_bank["heavy_execute"] = _synth_blade_slash(0.34, 0.72, rng)
	# 8. palm_hit: Low bass shockwave thump + air blast
	_bank["palm_hit"] = _synth_palm_thump(0.30, rng)
	# 9. crossbow_shot: Sharp bowstring snap + fast whistling bolt
	_bank["crossbow_shot"] = _synth_crossbow(0.20, rng)
	# 10. ice_needle: Crystalline high shimmer ping
	_bank["ice_needle"] = _synth_dual_chime(0.22, 1680.0, 2520.0, 14.0, 0.34)
	# 11. jar_shatter: Crisp ceramic crackle + splash noise
	_bank["jar_shatter"] = _synth_jar_shatter(0.28, rng)
	# 12. fire_burst: Roaring low-mid flame ignition whoosh
	_bank["fire_burst"] = _synth_fire_roar(0.42, rng)
	# 13. poise_break: Iconic martial bronze-gong shatter impact!
	_bank["poise_break"] = _synth_poise_break(0.45, rng)
	# 14. heal_chime: Warm pentatonic jade arpeggio
	_bank["heal_chime"] = _synth_heal_chime(0.32)
	# 15. qinggong: Airy silk-wind lift whoosh
	_bank["qinggong"] = _synth_wind_whoosh(0.26, rng)


func _synth_tone_burst(dur: float, f0: float, f1: float, decay: float, amp: float, noise_mix: float, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / maxf(0.001, dur)
		var f := lerpf(f0, f1, u)
		ph += TAU * f / float(SAMPLE_RATE)
		var env := exp(-t * decay) * minf(1.0, t * 280.0)
		var sig := sin(ph) * (1.0 - noise_mix) + rng.randf_range(-1.0, 1.0) * noise_mix
		buf[i] = sig * env * amp
	return _make_wav(buf)


func _synth_dual_chime(dur: float, f1: float, f2: float, decay: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * decay) * minf(1.0, t * 220.0)
		var sig := sin(TAU * f1 * t) * 0.62 + sin(TAU * f2 * t) * 0.38
		buf[i] = sig * env * amp
	return _make_wav(buf)


func _synth_turn_drum(dur: float, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var f := lerpf(138.0, 62.0, minf(1.0, t * 5.0))
		ph += TAU * f / float(SAMPLE_RATE)
		var drum := sin(ph) * exp(-t * 9.5) * 0.52
		var bell := sin(TAU * 660.0 * t) * exp(-t * 14.0) * 0.14
		var snap := rng.randf_range(-1.0, 1.0) * exp(-t * 75.0) * 0.16
		buf[i] = clampf((drum + bell + snap) * minf(1.0, t * 260.0), -0.95, 0.95)
	return _make_wav(buf)


func _synth_blade_slash(dur: float, pitch_m: float, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var prev_n := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / maxf(0.001, dur)
		var raw := rng.randf_range(-1.0, 1.0)
		var hp := raw - prev_n * 0.65
		prev_n = raw
		var whoosh := hp * sin(minf(1.0, u * 1.4) * PI) * exp(-t * 9.0) * 0.42
		var ring := (sin(TAU * 1340.0 * pitch_m * t) * 0.55 + sin(TAU * 2180.0 * pitch_m * t) * 0.30) * exp(-t * 18.0) * 0.28
		buf[i] = clampf(whoosh + ring, -0.95, 0.95)
	return _make_wav(buf)


func _synth_palm_thump(dur: float, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var f := lerpf(165.0, 42.0, minf(1.0, t * 6.5))
		ph += TAU * f / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		var sub := sin(ph) * exp(-t * 10.5) * 0.68
		var blast := lp * exp(-t * 13.0) * 0.38
		buf[i] = clampf((sub + blast) * minf(1.0, t * 320.0), -0.95, 0.95)
	return _make_wav(buf)


func _synth_crossbow(dur: float, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var twang := sin(TAU * 360.0 * t) * exp(-t * 26.0) * 0.36
		var f_z := lerpf(2400.0, 920.0, minf(1.0, t * 5.0))
		ph += TAU * f_z / float(SAMPLE_RATE)
		var zip := (sin(ph) * 0.3 + rng.randf_range(-1.0, 1.0) * 0.5) * exp(-t * 18.0) * 0.28
		buf[i] = clampf(twang + zip, -0.95, 0.95)
	return _make_wav(buf)


func _synth_jar_shatter(dur: float, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var clink := (sin(TAU * 1820.0 * t) + sin(TAU * 2790.0 * t) * 0.6) * exp(-t * 28.0) * 0.26
		var splash := rng.randf_range(-1.0, 1.0) * exp(-t * 11.0) * 0.34
		buf[i] = clampf(clink + splash, -0.95, 0.95)
	return _make_wav(buf)


func _synth_fire_roar(dur: float, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / maxf(0.001, dur)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.14)
		var env := sin(minf(1.0, u * 1.15) * PI) * exp(-t * 3.8)
		var low := sin(TAU * 96.0 * t) * exp(-t * 8.0) * 0.32
		buf[i] = clampf(lp * env * 0.72 + low, -0.95, 0.95)
	return _make_wav(buf)


func _synth_poise_break(dur: float, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		# Heavy gong + metallic crack harmonics
		var gong := (sin(TAU * 220.0 * t) * 0.45 + sin(TAU * 338.0 * t) * 0.30 + sin(TAU * 585.0 * t) * 0.22 + sin(TAU * 1140.0 * t) * 0.14) * exp(-t * 6.2)
		var crack := rng.randf_range(-1.0, 1.0) * exp(-t * 44.0) * 0.40
		buf[i] = clampf((gong + crack) * minf(1.0, t * 300.0) * 0.62, -0.95, 0.95)
	return _make_wav(buf)


func _synth_heal_chime(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var f := 587.3 if t < 0.08 else (784.0 if t < 0.16 else 1046.5)
		var env := exp(-t * 7.5) * minf(1.0, t * 180.0)
		buf[i] = (sin(TAU * f * t) * 0.65 + sin(TAU * f * 2.0 * t) * 0.20) * env * 0.32
	return _make_wav(buf)


func _synth_wind_whoosh(dur: float, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / maxf(0.001, dur)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.10 + 0.16 * u)
		var env := sin(u * PI)
		buf[i] = clampf(lp * env * 0.44, -0.95, 0.95)
	return _make_wav(buf)
