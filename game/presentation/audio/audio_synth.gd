class_name AudioSynth
extends RefCounted
## V14 procedural sound design. Every sound is computed from code (sines, exponential envelopes,
## one-pole filtered noise); there are no samples, recordings or third-party assets. Rendering
## is deterministic: noise comes from a RandomNumberGenerator seeded from the sound name.
## Mono 16-bit PCM. Effects 22050 Hz, ambient beds 11025 Hz (content below ~2 kHz).
## Each effect is normalised to PEAK_SFX (-6 dBFS) or PEAK_AMBIENT (-9 dBFS); the director
## applies the real loudness balance in dB. Fades: 2 ms in, 6 ms out (loops: none, seamless).

const RATE: int = 22050
const AMBIENT_RATE: int = 11025
const PEAK_SFX: float = 0.5
const PEAK_AMBIENT: float = 0.35
const FADE_IN: float = 0.002
const FADE_OUT: float = 0.006
const NAMES: Array[StringName] = [
	&"sword_slash", &"mage_bolt", &"claw", &"hit_soft", &"enemy_death", &"boss_death", &"player_hurt",
	&"player_down", &"exp_chime", &"loot_chime", &"level_up", &"boss_enrage",
	&"ui_click", &"ui_focus", &"ui_confirm", &"ambient_combat", &"ambient_menu",
]
const LOOPS: Array[StringName] = [&"ambient_combat", &"ambient_menu"]

static var _streams: Dictionary = {}


static func is_loop(sound: StringName) -> bool:
	return LOOPS.has(sound)


static func rate_of(sound: StringName) -> int:
	return AMBIENT_RATE if is_loop(sound) else RATE


## Cached AudioStreamWAV for `sound`, or null for an unknown name.
static func stream(sound: StringName) -> AudioStreamWAV:
	if not NAMES.has(sound):
		return null
	if not _streams.has(sound):
		_streams[sound] = make_stream(sound)
	return _streams[sound]


## Renders every cached stream once (idempotent). Called at scene load so the first reward/hit/
## death cue in combat does not synthesize on the frame it plays. Returns streams newly rendered.
static func prewarm() -> int:
	var rendered: int = 0
	for sound: StringName in NAMES:
		if not _streams.has(sound):
			stream(sound)
			rendered += 1
	return rendered


static func make_stream(sound: StringName) -> AudioStreamWAV:
	var samples: PackedFloat32Array = render(sound)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate_of(sound)
	wav.stereo = false
	wav.data = to_pcm16(samples)
	if is_loop(sound):
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


static func to_pcm16(samples: PackedFloat32Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, int(roundf(clampf(samples[i], -1.0, 1.0) * 32767.0)))
	return bytes


static func render(sound: StringName) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = String(sound).hash()
	match sound:
		&"sword_slash":
			return _sword_slash(rng)
		&"mage_bolt":
			return _mage_bolt(rng)
		&"claw":
			return _claw(rng)
		&"hit_soft":
			return _hit_soft(rng)
		&"enemy_death":
			return _enemy_death(rng)
		&"boss_death":
			return _boss_death(rng)
		&"player_hurt":
			return _player_hurt(rng)
		&"player_down":
			return _player_down(rng)
		&"exp_chime":
			return _exp_chime()
		&"loot_chime":
			return _loot_chime()
		&"level_up":
			return _level_up()
		&"boss_enrage":
			return _boss_enrage(rng)
		&"ui_click":
			return _ui_click(rng)
		&"ui_focus":
			return _ui_focus()
		&"ui_confirm":
			return _ui_confirm()
		&"ambient_combat":
			return _ambient_combat(rng)
		&"ambient_menu":
			return _ambient_menu()
	return PackedFloat32Array()


## Measurements used by tests and the render script. `loop` adds the wrap discontinuity.
static func analyze(samples: PackedFloat32Array, rate: int, loop: bool) -> Dictionary:
	var n: int = samples.size()
	var peak: float = 0.0
	var sum: float = 0.0
	var sq: float = 0.0
	var clipped: int = 0
	var max_step: float = 0.0
	var finite: bool = true
	for i: int in n:
		var s: float = samples[i]
		if not is_finite(s):
			finite = false
			continue
		peak = maxf(peak, absf(s))
		sum += s
		sq += s * s
		if absf(s) >= 0.999:
			clipped += 1
		if i > 0:
			max_step = maxf(max_step, absf(s - samples[i - 1]))
	var count: float = maxf(1.0, float(n))
	return {
		"samples": n, "duration": float(n) / float(rate), "peak": peak,
		"peak_dbfs": 20.0 * log(maxf(peak, 1e-9)) / log(10.0),
		"rms_dbfs": 20.0 * log(maxf(sqrt(sq / count), 1e-9)) / log(10.0),
		"dc": sum / count, "clipped": clipped, "finite": finite,
		"first": absf(samples[0]) if n > 0 else 0.0, "last": absf(samples[n - 1]) if n > 0 else 0.0,
		"max_step": max_step,
		"wrap_step": absf(samples[0] - samples[n - 1]) if loop and n > 0 else 0.0,
	}


# --- building blocks -----------------------------------------------------------------------

static func _buf(seconds: float, rate: int) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(ceilf(seconds * float(rate))))
	return b


## Sine with exponential glide f0 -> f1 over `dur`, attack ramp, exponential decay (time constant
## `tau`), optional vibrato, and a 6 ms release so the note never ends on a step.
static func _tone(buf: PackedFloat32Array, rate: int, start: float, dur: float, f0: float, f1: float, amp: float, attack: float, tau: float, vib_hz: float = 0.0, vib_depth: float = 0.0) -> void:
	var first: int = int(start * float(rate))
	var count: int = int(dur * float(rate))
	var phase: float = 0.0
	var ratio: float = f1 / f0
	for i: int in count:
		var idx: int = first + i
		if idx >= buf.size():
			break
		var t: float = float(i) / float(rate)
		var f: float = f0 * pow(ratio, t / dur)
		if vib_depth > 0.0:
			f *= 1.0 + vib_depth * sin(TAU * vib_hz * t)
		phase += TAU * f / float(rate)
		var env: float = minf(t / maxf(attack, 1e-4), 1.0) * exp(-t / tau) * minf(1.0, (dur - t) / 0.006)
		buf[idx] += sin(phase) * amp * env


## Noise through a one-pole low-pass sweeping hi0 -> hi1 Hz; if `lo_hz` > 0 a slower low-pass is
## subtracted so the band is roughly lo_hz..cutoff. Soft attack and exponential decay.
static func _noise(buf: PackedFloat32Array, rate: int, rng: RandomNumberGenerator, start: float, dur: float, amp: float, hi0: float, hi1: float, lo_hz: float, attack: float, tau: float) -> void:
	var first: int = int(start * float(rate))
	var count: int = int(dur * float(rate))
	var lp_hi: float = 0.0
	var lp_lo: float = 0.0
	var a_lo: float = 1.0 - exp(-TAU * lo_hz / float(rate))
	for i: int in count:
		var idx: int = first + i
		if idx >= buf.size():
			break
		var t: float = float(i) / float(rate)
		var cutoff: float = hi0 * pow(hi1 / hi0, t / dur)
		var a_hi: float = 1.0 - exp(-TAU * cutoff / float(rate))
		var x: float = rng.randf() * 2.0 - 1.0
		lp_hi += a_hi * (x - lp_hi)
		var y: float = lp_hi
		if lo_hz > 0.0:
			lp_lo += a_lo * (x - lp_lo)
			y -= lp_lo
		var env: float = minf(t / maxf(attack, 1e-4), 1.0) * exp(-t / tau) * minf(1.0, (dur - t) / 0.006)
		buf[idx] += y * amp * env * 2.0


## Removes DC, applies edge fades (not for loops) and normalises to `peak`.
static func _finish(buf: PackedFloat32Array, rate: int, peak: float, loop: bool) -> PackedFloat32Array:
	var n: int = buf.size()
	var mean: float = 0.0
	for i: int in n:
		mean += buf[i]
	mean /= maxf(1.0, float(n))
	var top: float = 1e-6
	var fade_in: int = int(FADE_IN * float(rate))
	var fade_out: int = int(FADE_OUT * float(rate))
	for i: int in n:
		var s: float = buf[i] - mean
		if not loop:
			if i < fade_in:
				s *= float(i) / float(fade_in)
			if i >= n - fade_out:
				s *= float(n - 1 - i) / float(fade_out)
		buf[i] = s
		top = maxf(top, absf(s))
	var gain: float = peak / top
	for i: int in n:
		buf[i] *= gain
	return buf


# --- effects (frequencies in Hz, times in seconds) ------------------------------------------

## Sword slash: airy band-noise swish sweeping 1.5 -> 6 kHz (8 ms attack, tau 70 ms), a bell-like
## ring on 1245 + 1866 Hz (tau 90/60 ms) and a 150 -> 90 Hz body thump. 0.30 s.
static func _sword_slash(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(0.30, RATE)
	_noise(b, RATE, rng, 0.0, 0.22, 1.0, 1500.0, 6000.0, 400.0, 0.008, 0.07)
	_tone(b, RATE, 0.0, 0.30, 1244.5, 1244.5, 0.18, 0.002, 0.09)
	_tone(b, RATE, 0.0, 0.20, 1866.0, 1866.0, 0.10, 0.002, 0.06)
	_tone(b, RATE, 0.0, 0.08, 150.0, 90.0, 0.35, 0.003, 0.03)
	return _finish(b, RATE, PEAK_SFX, false)


## Mage bolt: rising glide 520 -> 900 Hz with a 7 Hz shimmer, a fifth above (780 -> 1350 Hz),
## sparkle at 1760 -> 2200 Hz from 50 ms and faint 1-5 kHz hiss. Soft 20 ms attack. 0.40 s.
static func _mage_bolt(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(0.40, RATE)
	_tone(b, RATE, 0.0, 0.32, 520.0, 900.0, 0.6, 0.02, 0.18, 7.0, 0.01)
	_tone(b, RATE, 0.0, 0.32, 780.0, 1350.0, 0.25, 0.02, 0.15)
	_tone(b, RATE, 0.05, 0.30, 1760.0, 2200.0, 0.08, 0.02, 0.12)
	_noise(b, RATE, rng, 0.0, 0.25, 0.06, 2000.0, 5000.0, 1000.0, 0.02, 0.1)
	return _finish(b, RATE, PEAK_SFX, false)


## Enemy claw: two quick scratch bursts (1.5-3.5 kHz band noise, 70 ms apart, tau 25 ms), a
## 190 -> 110 Hz thud and a dim 2400 Hz edge. 0.26 s.
static func _claw(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(0.26, RATE)
	_noise(b, RATE, rng, 0.0, 0.07, 0.7, 3500.0, 3500.0, 1500.0, 0.003, 0.025)
	_noise(b, RATE, rng, 0.075, 0.08, 0.6, 3500.0, 3500.0, 1500.0, 0.003, 0.025)
	_tone(b, RATE, 0.0, 0.15, 190.0, 110.0, 0.35, 0.004, 0.05)
	_tone(b, RATE, 0.0, 0.18, 2400.0, 1800.0, 0.05, 0.003, 0.05)
	return _finish(b, RATE, PEAK_SFX, false)


## Soft generic hit (no bound player): 220 -> 120 Hz thump (tau 35 ms) plus a short low-passed tick. 0.12 s.
static func _hit_soft(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(0.12, RATE)
	_tone(b, RATE, 0.0, 0.1, 220.0, 120.0, 0.6, 0.003, 0.035)
	_noise(b, RATE, rng, 0.0, 0.06, 0.3, 1500.0, 500.0, 0.0, 0.002, 0.02)
	return _finish(b, RATE, PEAK_SFX, false)


## Enemy death: falling glide 330 -> 95 Hz with an octave-down layer 165 -> 48 Hz (tau 220 ms)
## and a 1200 -> 300 Hz breath of noise. 0.60 s.
static func _enemy_death(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(0.60, RATE)
	_tone(b, RATE, 0.0, 0.5, 330.0, 95.0, 0.6, 0.01, 0.22)
	_tone(b, RATE, 0.0, 0.5, 165.0, 48.0, 0.35, 0.01, 0.22)
	_noise(b, RATE, rng, 0.0, 0.4, 0.25, 1200.0, 300.0, 0.0, 0.01, 0.15)
	return _finish(b, RATE, PEAK_SFX, false)


## Boss death: slower, deeper fall 200 -> 45 Hz plus 100 -> 32 Hz and 400 -> 120 Hz layers
## (tau 300-500 ms) with a 900 -> 150 Hz rumble. 1.10 s.
static func _boss_death(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(1.10, RATE)
	_tone(b, RATE, 0.0, 1.0, 200.0, 45.0, 0.6, 0.015, 0.5)
	_tone(b, RATE, 0.0, 1.0, 100.0, 32.0, 0.5, 0.015, 0.5)
	_tone(b, RATE, 0.0, 0.6, 400.0, 120.0, 0.25, 0.015, 0.3)
	_noise(b, RATE, rng, 0.0, 0.9, 0.3, 900.0, 150.0, 0.0, 0.02, 0.35)
	return _finish(b, RATE, PEAK_SFX, false)


## Player hurt: dull 130 -> 70 Hz thud with a 262 -> 196 Hz grunt tone (tau 70-80 ms) and a
## little 800 -> 300 Hz noise. 0.30 s.
static func _player_hurt(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(0.30, RATE)
	_tone(b, RATE, 0.0, 0.22, 130.0, 70.0, 0.7, 0.004, 0.08)
	_tone(b, RATE, 0.0, 0.2, 262.0, 196.0, 0.25, 0.004, 0.07)
	_noise(b, RATE, rng, 0.0, 0.12, 0.2, 800.0, 300.0, 0.0, 0.003, 0.04)
	return _finish(b, RATE, PEAK_SFX, false)


## Player down: slow sag 392 -> 185 Hz with a minor-third layer 466 -> 220 Hz (20 ms attack,
## tau 350 ms) over a muffled 600 Hz breath. 0.80 s.
static func _player_down(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(0.80, RATE)
	_tone(b, RATE, 0.0, 0.7, 392.0, 185.0, 0.5, 0.02, 0.35)
	_tone(b, RATE, 0.0, 0.7, 466.0, 220.0, 0.3, 0.02, 0.3)
	_noise(b, RATE, rng, 0.0, 0.5, 0.1, 600.0, 300.0, 0.0, 0.03, 0.2)
	return _finish(b, RATE, PEAK_SFX, false)


## EXP chime: E6 1318.5 Hz with soft partials at 2637 and 3951 Hz, 3 ms attack, tau 90 ms. 0.35 s.
static func _exp_chime() -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(0.35, RATE)
	_tone(b, RATE, 0.0, 0.3, 1318.5, 1318.5, 1.0, 0.003, 0.09)
	_tone(b, RATE, 0.0, 0.2, 2637.0, 2637.0, 0.2, 0.003, 0.05)
	_tone(b, RATE, 0.0, 0.12, 3951.0, 3951.0, 0.06, 0.003, 0.03)
	return _finish(b, RATE, PEAK_SFX, false)


## Loot chime: C6 1046.5, G6 1568 (+80 ms), C7 2093 (+160 ms), each tau 100-120 ms, with a
## quiet octave partial for glitter. 0.55 s.
static func _loot_chime() -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(0.55, RATE)
	_tone(b, RATE, 0.0, 0.35, 1046.5, 1046.5, 1.0, 0.003, 0.1)
	_tone(b, RATE, 0.08, 0.4, 1568.0, 1568.0, 0.9, 0.003, 0.12)
	_tone(b, RATE, 0.16, 0.38, 2093.0, 2093.0, 0.7, 0.003, 0.12)
	_tone(b, RATE, 0.16, 0.25, 4186.0, 4186.0, 0.1, 0.003, 0.06)
	return _finish(b, RATE, PEAK_SFX, false)


## Level up: C major arpeggio C5 523.25, E5 659.25, G5 784, C6 1046.5 at 100 ms steps (tau 250 ms,
## octave partial) closing on a held C-E-G chord (tau 400 ms). 1.20 s.
static func _level_up() -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(1.20, RATE)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
	var amps: Array[float] = [0.7, 0.7, 0.75, 1.0]
	for i: int in 4:
		var at: float = 0.1 * float(i)
		_tone(b, RATE, at, 0.7, notes[i], notes[i], amps[i], 0.004, 0.25)
		_tone(b, RATE, at, 0.4, notes[i] * 2.0, notes[i] * 2.0, amps[i] * 0.25, 0.004, 0.12)
	for f: float in [523.25, 659.25, 783.99]:
		_tone(b, RATE, 0.3, 0.9, f, f, 0.35, 0.01, 0.4)
	return _finish(b, RATE, PEAK_SFX, false)


## Boss enrage: sub boom 62 -> 34 Hz (tau 450 ms) with a 124 -> 68 Hz harmonic for small
## speakers, a growl 110 -> 85 Hz with 22 Hz wobble, and a swelling 500 -> 200 Hz rumble. 1.50 s.
static func _boss_enrage(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(1.50, RATE)
	_tone(b, RATE, 0.0, 1.2, 62.0, 34.0, 1.0, 0.01, 0.45)
	_tone(b, RATE, 0.0, 1.2, 124.0, 68.0, 0.4, 0.01, 0.4)
	_tone(b, RATE, 0.0, 1.2, 110.0, 85.0, 0.4, 0.08, 0.5, 22.0, 0.06)
	_noise(b, RATE, rng, 0.0, 1.3, 0.5, 500.0, 200.0, 0.0, 0.15, 0.6)
	return _finish(b, RATE, PEAK_SFX, false)


## UI click: 1900 -> 1500 Hz blip (tau 12 ms) with a 20 ms high tick. 0.07 s.
static func _ui_click(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(0.07, RATE)
	_tone(b, RATE, 0.0, 0.06, 1900.0, 1500.0, 0.8, 0.001, 0.012)
	_noise(b, RATE, rng, 0.0, 0.02, 0.15, 5000.0, 5000.0, 2000.0, 0.001, 0.006)
	return _finish(b, RATE, PEAK_SFX, false)


## UI focus: very soft 1250 -> 1350 Hz tick (3 ms attack, tau 18 ms). 0.06 s.
static func _ui_focus() -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(0.06, RATE)
	_tone(b, RATE, 0.0, 0.05, 1250.0, 1350.0, 0.6, 0.003, 0.018)
	return _finish(b, RATE, PEAK_SFX, false)


## UI confirm: rising pair A5 880 then E6 1318.5 (+70 ms) with a faint 2637 Hz sheen. 0.25 s.
static func _ui_confirm() -> PackedFloat32Array:
	var b: PackedFloat32Array = _buf(0.25, RATE)
	_tone(b, RATE, 0.0, 0.12, 880.0, 880.0, 0.7, 0.003, 0.05)
	_tone(b, RATE, 0.07, 0.18, 1318.5, 1318.5, 1.0, 0.003, 0.07)
	_tone(b, RATE, 0.07, 0.12, 2637.0, 2637.0, 0.12, 0.003, 0.04)
	return _finish(b, RATE, PEAK_SFX, false)


# --- ambient beds (seamless loops: integer cycle counts, circular filtering) -----------------

## Combat bed, 6 s at 11025 Hz: drones 55 / 82.5 / 110.5 Hz (330 / 495 / 663 whole cycles per
## loop), amplitude swells at 1/6 and 2/6 Hz and a circularly low-passed (~400 Hz) wind layer.
static func _ambient_combat(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var seconds: float = 6.0
	var n: int = int(seconds * float(AMBIENT_RATE))
	var b: PackedFloat32Array = _buf(seconds, AMBIENT_RATE)
	for i: int in n:
		var t: float = float(i) / float(AMBIENT_RATE)
		var swell: float = 0.75 + 0.25 * sin(TAU * t / seconds)
		var swell2: float = 0.6 + 0.4 * sin(TAU * 2.0 * t / seconds + 1.3)
		b[i] = sin(TAU * 330.0 * t / seconds) * 0.5 * swell + sin(TAU * 495.0 * t / seconds) * 0.3 * swell2 + sin(TAU * 663.0 * t / seconds) * 0.15 * swell
	var wind: PackedFloat32Array = _circular_noise(n, AMBIENT_RATE, rng, 400.0)
	for i: int in n:
		var t: float = float(i) / float(AMBIENT_RATE)
		b[i] += wind[i] * 1.2 * (0.6 + 0.4 * sin(TAU * t / seconds + 0.5))
	return _finish(b, AMBIENT_RATE, PEAK_AMBIENT, true)


## Menu bed, 8 s at 11025 Hz: a calm open pad on A2 110, E3 165, A3 220 and E4 329.625 Hz (whole
## cycles per loop) with slow 1/8 and 2/8 Hz amplitude drifts; no noise.
static func _ambient_menu() -> PackedFloat32Array:
	var seconds: float = 8.0
	var n: int = int(seconds * float(AMBIENT_RATE))
	var b: PackedFloat32Array = _buf(seconds, AMBIENT_RATE)
	for i: int in n:
		var t: float = float(i) / float(AMBIENT_RATE)
		var d1: float = 0.7 + 0.3 * sin(TAU * t / seconds)
		var d2: float = 0.6 + 0.4 * sin(TAU * 2.0 * t / seconds + 0.9)
		b[i] = sin(TAU * 880.0 * t / seconds) * 0.5 * d1 + sin(TAU * 1320.0 * t / seconds) * 0.35 * d2 + sin(TAU * 1760.0 * t / seconds) * 0.25 * d1 + sin(TAU * 2637.0 * t / seconds) * 0.1 * d2
	return _finish(b, AMBIENT_RATE, PEAK_AMBIENT, true)


## Noise low-passed over two laps and the second lap kept, so the filter state at the loop seam is settled.
static func _circular_noise(n: int, rate: int, rng: RandomNumberGenerator, cutoff: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var raw := PackedFloat32Array()
	raw.resize(n)
	for i: int in n:
		raw[i] = rng.randf() * 2.0 - 1.0
	var a: float = 1.0 - exp(-TAU * cutoff / float(rate))
	var y: float = 0.0
	for lap: int in 2:
		for i: int in n:
			y += a * (raw[i] - y)
			if lap == 1:
				out[i] = y
	return out
