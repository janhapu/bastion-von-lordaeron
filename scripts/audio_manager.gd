class_name AudioManager
extends Node

var muted := false
var master_volume := 0.85

# Each SFX key maps to an Array[AudioStreamWAV] of distinct synthesized variations.
var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx := 0
var _last_variant: Dictionary = {}
var _last_play_ms: Dictionary = {}

const POOL_SIZE := 20
const SAMPLE_RATE := 22050

const MIN_INTERVAL_MS := {
	"arrow": 55,
	"sniper": 75,
	"flak": 60,
	"cannon": 85,
	"fire": 75,
	"arcane": 60,
	"frost": 70,
	"lightning": 65,
	"banish": 65,
	"holy": 75,
	"gold": 75,
	"death_mech": 80,
	"death_ghost": 80,
	"leak": 180,
	"ui_click": 40,
	"crit": 140,
	"impact_boom": 120,
	"rune_claim": 80,
}


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
	_build_sounds()


func play(sfx_name: String, volume_db: float = -8.0, pitch: float = 1.0) -> void:
	if muted or master_volume <= 0.01 or not _sounds.has(sfx_name):
		return
	var now_ms := Time.get_ticks_msec()
	var min_gap := int(MIN_INTERVAL_MS.get(sfx_name, 0))
	if min_gap > 0:
		var prev_ms := int(_last_play_ms.get(sfx_name, -99999))
		if now_ms - prev_ms < min_gap:
			return
	_last_play_ms[sfx_name] = now_ms

	var variants: Array = _sounds[sfx_name]
	if variants.is_empty():
		return
	var v_idx := 0
	if variants.size() > 1:
		var last_idx := int(_last_variant.get(sfx_name, -1))
		v_idx = (last_idx + 1 + (randi() % (variants.size() - 1))) % variants.size()
		_last_variant[sfx_name] = v_idx

	var p := _players[_next_idx]
	_next_idx = (_next_idx + 1) % POOL_SIZE
	p.stream = variants[v_idx]
	p.volume_db = volume_db + linear_to_db(clampf(master_volume, 0.01, 1.0))
	p.pitch_scale = clampf(pitch * randf_range(0.94, 1.06), 0.55, 1.8)
	p.play()


func _build_sounds() -> void:
	# Weapons (3 distinct variations each for natural combat texture)
	_sounds["arrow"] = [
		_synth_arrow(560.0, 210.0, 0.095, 0.28),
		_synth_arrow(620.0, 240.0, 0.088, 0.27),
		_synth_arrow(510.0, 190.0, 0.105, 0.29),
	]
	_sounds["sniper"] = [
		_synth_sniper(920.0, 145.0, 0.17, 0.42),
		_synth_sniper(980.0, 160.0, 0.16, 0.40),
		_synth_sniper(860.0, 130.0, 0.18, 0.43),
	]
	_sounds["flak"] = [
		_synth_flak(380.0, 95.0, 0.14, 0.40),
		_synth_flak(420.0, 110.0, 0.13, 0.39),
		_synth_flak(350.0, 88.0, 0.15, 0.41),
	]
	_sounds["cannon"] = [
		_synth_cannon(135.0, 34.0, 0.32, 0.56),
		_synth_cannon(122.0, 31.0, 0.35, 0.58),
		_synth_cannon(148.0, 38.0, 0.30, 0.54),
	]
	_sounds["fire"] = [
		_synth_fire_whoosh(0.26, 0.42, 0.18),
		_synth_fire_whoosh(0.28, 0.40, 0.24),
		_synth_fire_whoosh(0.24, 0.44, 0.14),
	]
	_sounds["arcane"] = [
		_synth_fm_chime([523.25, 783.99, 1046.5], 0.20, 0.26, 2.0, 0.28),
		_synth_fm_chime([587.33, 880.00, 1174.6], 0.19, 0.25, 2.0, 0.32),
		_synth_fm_chime([493.88, 739.99, 987.77], 0.21, 0.26, 2.0, 0.25),
	]
	_sounds["frost"] = [
		_synth_frost_shatter([1046.5, 1318.5, 1760.0], 0.25, 0.26),
		_synth_frost_shatter([1174.6, 1567.9, 2093.0], 0.24, 0.25),
		_synth_frost_shatter([987.77, 1396.9, 1975.5], 0.26, 0.27),
	]
	_sounds["lightning"] = [
		_synth_zap(0.18, 0.38, 1750.0),
		_synth_zap(0.16, 0.36, 1980.0),
		_synth_zap(0.20, 0.39, 1540.0),
	]
	_sounds["banish"] = [
		_synth_fm_chime([392.0, 587.33, 932.33], 0.23, 0.29, 1.5, 0.52),
		_synth_fm_chime([415.30, 622.25, 987.77], 0.22, 0.28, 1.5, 0.48),
		_synth_fm_chime([369.99, 554.37, 880.00], 0.24, 0.30, 1.5, 0.56),
	]
	_sounds["holy"] = [
		_synth_fm_chime([440.0, 554.37, 659.25, 880.0], 0.26, 0.28, 3.0, 0.18),
		_synth_fm_chime([493.88, 622.25, 739.99, 987.77], 0.25, 0.27, 3.0, 0.18),
		_synth_fm_chime([523.25, 659.25, 783.99, 1046.5], 0.26, 0.28, 3.0, 0.18),
	]

	# Construction, Economy, Waves & Combat Feedback
	_sounds["build"] = [
		_synth_build(210.0, 0.20, 0.45),
		_synth_build(235.0, 0.19, 0.43),
	]
	_sounds["evolve"] = [
		_synth_brass_fanfare([392.0, 493.88, 587.33, 783.99], 0.54, 0.38),
		_synth_brass_fanfare([440.0, 554.37, 659.25, 880.00], 0.52, 0.36),
	]
	_sounds["sell"] = [
		_synth_coin_cascade([1046.5, 880.0, 698.46], 0.24, 0.30),
		_synth_coin_cascade([987.77, 830.61, 659.25], 0.23, 0.29),
	]
	_sounds["gold"] = [
		_synth_coin_cascade([1318.51, 1760.0], 0.15, 0.22),
		_synth_coin_cascade([1396.91, 1864.66], 0.14, 0.21),
		_synth_coin_cascade([1174.66, 1567.98], 0.15, 0.22),
	]
	_sounds["rune_claim"] = [
		_synth_fm_chime([587.33, 880.0, 1174.66, 1760.0], 0.34, 0.32, 2.0, 0.22),
		_synth_fm_chime([659.25, 987.77, 1318.51, 1975.53], 0.32, 0.31, 2.0, 0.22),
	]
	_sounds["crit"] = [
		_synth_fm_chime([1174.66, 1760.0], 0.13, 0.28, 2.5, 0.30),
		_synth_fm_chime([1318.51, 1975.53], 0.12, 0.27, 2.5, 0.30),
	]
	_sounds["impact_boom"] = [
		_synth_cannon(95.0, 28.0, 0.24, 0.40),
		_synth_cannon(86.0, 25.0, 0.26, 0.42),
	]
	_sounds["bank_deposit"] = [
		_synth_vault_deposit(),
	]
	_sounds["bank_payout"] = [
		_synth_coin_cascade([783.99, 987.77, 1174.66, 1567.98, 1975.53], 0.52, 0.36),
	]
	_sounds["wave"] = [
		_synth_war_horn(130.81, 0.62, 0.44, false),
		_synth_war_horn(146.83, 0.60, 0.42, false),
	]
	_sounds["wave_boss"] = [
		_synth_war_horn(98.00, 0.78, 0.50, true),
		_synth_war_horn(92.50, 0.80, 0.52, true),
	]
	_sounds["wave_clear"] = [
		_synth_brass_fanfare([329.63, 392.0, 523.25], 0.38, 0.32),
		_synth_brass_fanfare([349.23, 440.0, 587.33], 0.38, 0.31),
	]
	_sounds["death_mech"] = [
		_synth_mech_crunch(0.20, 0.36),
		_synth_mech_crunch(0.22, 0.34),
	]
	_sounds["death_ghost"] = [
		_synth_ghost_dissolve(0.24, 0.28),
		_synth_ghost_dissolve(0.22, 0.27),
	]
	_sounds["leak"] = [
		_synth_alarm_horn(0.36, 0.42),
		_synth_alarm_horn(0.34, 0.40),
	]
	_sounds["victory"] = [
		_synth_brass_fanfare([392.0, 493.88, 587.33, 783.99, 987.77], 0.85, 0.42),
	]
	_sounds["defeat"] = [
		_synth_brass_fanfare([261.63, 233.08, 196.00, 146.83], 0.80, 0.40),
	]
	_sounds["ui_click"] = [
		_synth_click(740.0, 0.04, 0.20),
		_synth_click(820.0, 0.04, 0.19),
		_synth_click(690.0, 0.04, 0.20),
	]


func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(tanh(samples[i]) * 32000.0), -32768, 32767)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _synth_arrow(f0: float, f1: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(f0, f1, pow(t, 0.7))
		phase += TAU * freq / SAMPLE_RATE
		lp = lp * 0.65 + randf_range(-1.0, 1.0) * 0.35
		var twang := sin(phase) * 0.65 + sin(phase * 2.0) * 0.25
		var air := lp * pow(1.0 - t, 1.2) * 0.55
		var env := pow(1.0 - t, 1.9)
		buf[i] = (twang * pow(1.0 - t, 2.4) + air) * env * amp
	return _to_wav(buf)


func _synth_sniper(f0: float, f1: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(f0, f1, minf(1.0, t * 2.8))
		phase += TAU * freq / SAMPLE_RATE
		var crack := (randf_range(-1.0, 1.0) * pow(1.0 - minf(1.0, t * 9.0), 2.0)) * 0.65
		var body := (sin(phase) + sin(phase * 2.0) * 0.35) * pow(1.0 - t, 1.8)
		buf[i] = (crack + body) * amp
	return _to_wav(buf)


func _synth_flak(f0: float, f1: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(f0, f1, minf(1.0, t * 3.2))
		phase += TAU * freq / SAMPLE_RATE
		lp = lp * 0.45 + randf_range(-1.0, 1.0) * 0.55
		var punch := sin(phase) * 0.60 + signf(sin(phase * 1.5)) * 0.22 + lp * 0.48
		buf[i] = punch * pow(1.0 - t, 1.85) * amp
	return _to_wav(buf)


func _synth_cannon(f0: float, f1: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(f0, f1, minf(t * 2.5, 1.0))
		phase += TAU * freq / SAMPLE_RATE
		lp = lp * 0.78 + randf_range(-1.0, 1.0) * 0.22
		var thump := sin(phase) * 0.72 + sin(phase * 0.5) * 0.35
		var rumble := lp * pow(1.0 - t, 1.4) * 0.65
		buf[i] = (thump * pow(1.0 - t, 2.1) + rumble * 0.55) * amp
	return _to_wav(buf)


func _synth_fire_whoosh(dur: float, amp: float, mod_bias: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var hp := 0.0
	var prev_x := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var x := randf_range(-1.0, 1.0)
		lp = lp * (0.70 + mod_bias * 0.25) + x * (0.30 - mod_bias * 0.25)
		hp = (hp + lp - prev_x) * 0.68
		prev_x = lp
		var crackle := 0.35 if randf() < 0.035 else 0.0
		var env := sin(minf(t * 4.5, 1.0) * PI * 0.5) * pow(1.0 - t, 1.35)
		buf[i] = (lp * 0.75 + hp * 0.45 + crackle * randf_range(-1.0, 1.0)) * env * amp
	return _to_wav(buf)


func _synth_fm_chime(freqs: Array, dur: float, amp: float, ratio: float, mod_idx: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / SAMPLE_RATE
		var env := sin(minf(t * 14.0, 1.0) * PI * 0.5) * pow(1.0 - t, 1.5)
		var mod_env := pow(1.0 - t, 2.5) * mod_idx
		var s := 0.0
		for f in freqs:
			var ff := float(f)
			s += sin(TAU * ff * sec + sin(TAU * ff * ratio * sec) * mod_env)
		buf[i] = (s / maxf(1.0, float(freqs.size()))) * env * amp
	return _to_wav(buf)


func _synth_frost_shatter(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / SAMPLE_RATE
		var s := 0.0
		for k in range(freqs.size()):
			var onset := float(k) * 0.09
			if t >= onset:
				var lt := (t - onset) / maxf(0.1, 1.0 - onset)
				s += sin(TAU * float(freqs[k]) * sec) * pow(1.0 - lt, 1.8)
		var ice_crisp := randf_range(-1.0, 1.0) * pow(1.0 - t, 3.2) * 0.35
		buf[i] = ((s / float(freqs.size())) + ice_crisp) * amp
	return _to_wav(buf)


func _synth_zap(dur: float, amp: float, start_freq: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(start_freq, 210.0, t) + sin(t * 120.0) * 320.0
		phase += TAU * freq / SAMPLE_RATE
		var env := pow(1.0 - t, 1.55)
		var val := signf(sin(phase)) * 0.45 + sin(phase * 1.5) * 0.30 + randf_range(-1.0, 1.0) * 0.25
		buf[i] = val * env * amp
	return _to_wav(buf)


func _synth_build(base_f: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / SAMPLE_RATE
		var freq := lerpf(base_f, 72.0, minf(1.0, t * 3.0))
		ph += TAU * freq / SAMPLE_RATE
		var thud := sin(ph) * pow(1.0 - t, 2.2)
		var hammer := 0.0
		if t > 0.28:
			var ht := (t - 0.28) / 0.72
			hammer = sin(TAU * 680.0 * sec) * pow(1.0 - ht, 3.0) * 0.45
		buf[i] = (thud * 0.75 + hammer) * amp
	return _to_wav(buf)


func _synth_brass_fanfare(notes: Array, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var count := notes.size()
	for i in range(n):
		var t := float(i) / float(n)
		var note_idx := mini(int(t * count), count - 1)
		var local_t := (t * count) - float(note_idx)
		var freq := float(notes[note_idx])
		var env := sin(minf(local_t * 8.0, 1.0) * PI * 0.5) * pow(1.0 - t, 0.85)
		var sec := float(i) / SAMPLE_RATE
		var brass := sin(TAU * freq * sec) * 0.60 + sin(TAU * freq * 2.0 * sec) * 0.28 + sin(TAU * freq * 3.0 * sec) * 0.12
		buf[i] = brass * env * amp
	return _to_wav(buf)


func _synth_coin_cascade(notes: Array, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var count := notes.size()
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / SAMPLE_RATE
		var s := 0.0
		for k in range(count):
			var onset := float(k) / float(count + 1)
			if t >= onset:
				var lt := (t - onset) / maxf(0.15, 1.0 - onset)
				var f := float(notes[k])
				s += (sin(TAU * f * sec) + sin(TAU * f * 2.41 * sec) * 0.35) * pow(1.0 - lt, 2.1)
		buf[i] = (s / maxf(1.0, float(count) * 0.55)) * amp
	return _to_wav(buf)


func _synth_vault_deposit() -> AudioStreamWAV:
	var dur := 0.36
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / SAMPLE_RATE
		var latch := sin(TAU * 135.0 * sec) * pow(1.0 - minf(1.0, t * 3.0), 2.0) * 0.45
		var chime := 0.0
		if t > 0.25:
			var ct := (t - 0.25) / 0.75
			chime = (sin(TAU * 783.99 * sec) + sin(TAU * 1174.66 * sec) * 0.6) * pow(1.0 - ct, 1.6) * 0.32
		buf[i] = (latch + chime) * 0.85
	return _to_wav(buf)


func _synth_war_horn(root_freq: float, dur: float, amp: float, is_boss: bool) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / SAMPLE_RATE
		var swell := sin(minf(t * 3.5, 1.0) * PI * 0.5) * pow(1.0 - t, 0.75)
		var fifth := root_freq * 1.498
		var h1 := sin(TAU * root_freq * sec) * 0.55 + sin(TAU * root_freq * 2.0 * sec) * 0.26 + sin(TAU * root_freq * 3.0 * sec) * 0.14
		var h2 := sin(TAU * fifth * sec) * 0.40 + sin(TAU * fifth * 2.0 * sec) * 0.16
		var drum := 0.0
		if t < 0.22:
			drum = sin(TAU * lerpf(95.0, 42.0, t / 0.22) * sec) * pow(1.0 - t / 0.22, 2.0) * (0.65 if is_boss else 0.42)
		elif is_boss and t > 0.28 and t < 0.52:
			var dt := (t - 0.28) / 0.24
			drum = sin(TAU * lerpf(90.0, 38.0, dt) * sec) * pow(1.0 - dt, 2.0) * 0.58
		buf[i] = ((h1 + h2) * swell * 0.75 + drum) * amp
	return _to_wav(buf)


func _synth_mech_crunch(dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / SAMPLE_RATE
		var clang := sin(TAU * 310.0 * sec) * sin(TAU * 467.0 * sec) * pow(1.0 - t, 2.2)
		var steam := randf_range(-1.0, 1.0) * pow(1.0 - t, 1.4) * 0.42
		buf[i] = (clang * 0.75 + steam) * amp
	return _to_wav(buf)


func _synth_ghost_dissolve(dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		phase += TAU * lerpf(780.0, 340.0, t) / SAMPLE_RATE
		var wail := sin(phase) * sin(phase * 0.51)
		buf[i] = wail * pow(1.0 - t, 1.6) * amp
	return _to_wav(buf)


func _synth_alarm_horn(dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / SAMPLE_RATE
		var pulse := 1.0 if (fmod(t, 0.5) < 0.38) else 0.35
		var s := sin(TAU * 220.0 * sec) * 0.65 + sin(TAU * 311.13 * sec) * 0.45
		buf[i] = s * pulse * pow(1.0 - t, 0.9) * amp
	return _to_wav(buf)


func _synth_click(freq: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / SAMPLE_RATE
		buf[i] = sin(TAU * freq * sec) * pow(1.0 - t, 3.0) * amp
	return _to_wav(buf)
