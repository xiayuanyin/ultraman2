extends Node

const CLIPS := {
	"ready": preload("res://assets/kenney/audio/forceField_000.ogg"),
	"pickup": preload("res://assets/kenney/audio/laserRetro_000.ogg"),
}
const GATE_NOTES := [
	[0, 4, 7, 9], [2, 5, 9, 7], [0, 7, 5, 4],
	[4, 7, 9, 12], [9, 7, 5, 2], [5, 9, 12, 9],
	[7, 12, 14, 12], [4, 9, 7, 4], [0, 7, 12, 16],
]
var voices: Array[AudioStreamPlayer] = []
var next_voice := 0
var volume := 0.45
var impacts: Dictionary = {}

func _ready() -> void:
	impacts["swing"] = _make_sound(0.13, 30, 580, 0.04, 0.68, 0.0)
	impacts["straight"] = _make_sound(0.13, 113, 760, 0.75, 0.30, 0.17)
	impacts["hook"] = _make_sound(0.19, 83, 370, 0.84, 0.45, 0.22)
	impacts["edge"] = _make_sound(0.18, 123, 1730, 0.35, 0.54, 0.52)
	impacts["cross"] = _make_sound(0.29, 62, 960, 0.94, 0.57, 0.62)
	impacts["crack"] = _make_sound(0.16, 245, 2480, 0.22, 0.82, 0.74)
	impacts["pulse"] = _make_sound(0.36, 74, 420, 0.75, 0.15, 0.41)
	impacts["dash"] = _make_sound(0.17, 96, 1320, 0.66, 0.36, 0.35)
	impacts["land"] = _make_sound(0.20, 67, 250, 0.70, 0.47, 0.0)
	impacts["charge"] = _make_sound(0.47, 140, 540, 0.42, 0.07, 0.55)
	impacts["star"] = _star_chime()
	impacts["gate_note"] = _gate_melody([0], 0.19)
	for i in 8:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	set_volume(volume)

func play(clip: String, pitch := 1.0) -> void:
	if volume <= 0 or DisplayServer.get_name() == "headless":
		return
	_play_stream(impacts[clip] if impacts.has(clip) else CLIPS[clip], pitch)

func play_gate_note(chapter: int, slot: int) -> void:
	if chapter > 0:
		play("gate_note", pow(2.0, GATE_NOTES[chapter][slot] / 12.0))

func play_gate_chime(chapter: int) -> void:
	if chapter == 0 or volume <= 0 or DisplayServer.get_name() == "headless":
		return
	var notes: Array = []
	if chapter == GATE_NOTES.size() - 1:
		for phrase in GATE_NOTES:
			notes.append_array(phrase)
	else:
		notes.assign(GATE_NOTES[chapter])
	_play_stream(_gate_melody(notes, 0.105 if notes.size() > 4 else 0.19), 1.0)

func _play_stream(stream: AudioStream, pitch: float) -> void:
	var voice := voices[next_voice]
	next_voice = (next_voice + 1) % voices.size()
	voice.stop()
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.play()

func set_volume(value: float) -> void:
	volume = clampf(value, 0, 1)
	for voice in voices:
		voice.volume_db = linear_to_db(maxf(0.00001, volume * 0.74))

func _star_chime() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 24000
	var samples := PackedByteArray()
	samples.resize(stream.mix_rate)
	for frame in stream.mix_rate / 2:
		var value := 0.0
		for note in 3:
			var time := maxf(0, float(frame) / stream.mix_rate - note * 0.075)
			value += sin(TAU * [659.25, 830.61, 987.77][note] * time) * exp(-time * 16) * smoothstep(0, 0.008, time)
		samples.encode_s16(frame * 2, int(value * 11000))
	stream.data = samples
	return stream

func _gate_melody(notes: Array, spacing: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 24000
	var frames := roundi((notes.size() * spacing + 0.3) * stream.mix_rate)
	var samples := PackedByteArray()
	samples.resize(frames * 2)
	for frame in frames:
		var t := float(frame) / stream.mix_rate
		var index := mini(notes.size() - 1, floori(t / spacing))
		var value := 0.0
		for note in range(maxi(0, index - 3), index + 1):
			var age := t - note * spacing
			var tone := TAU * 523.25 * pow(2.0, notes[note] / 12.0) * age
			value += (sin(tone) + 0.20 * sin(tone * 2.0)) * exp(-age * 10.0) * smoothstep(0.0, 0.007, age)
		samples.encode_s16(frame * 2, int(value * 8500.0))
	stream.data = samples
	return stream
func _make_sound(length: float, bass: float, high: float, weight: float, grit: float, ring: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 24000
	var frames := int(length * stream.mix_rate)
	var samples := PackedByteArray()
	samples.resize(frames * 2)
	var random := RandomNumberGenerator.new()
	random.seed = int(high)
	var filtered := 0.0
	for i in frames:
		var t := float(i) / stream.mix_rate
		var phase := t / length
		var noise := random.randf_range(-1, 1)
		filtered = lerpf(filtered, noise, 0.21)
		var charge := length > 0.4
		var envelope := sin(phase * PI) if weight < 0.1 or charge else minf(1.0, t * 930.0) * exp(-phase * 5.2)
		var low := sin(TAU * bass * t * (1.0 - phase * 0.36)) * weight
		var strike := (filtered + (noise - filtered) * (0.32 if high > 500 else 0.06)) * grit
		if weight >= 0.1 and not charge:
			strike += noise * 0.55 * exp(-t * 220.0)
			if length >= 0.19:
				var tail := maxf(0.0, t - 0.026)
				low += sin(TAU * 54.0 * tail) * weight * 0.6 * exp(-tail * 8.0)
		var tone := sin(TAU * high * t * (1.0 + phase * (1.45 if charge else -0.15))) * ring
		var sample := (low + strike + tone) * envelope * 0.87
		if absf(sample) > 0.72:
			sample = signf(sample) * (0.72 + 0.24 * tanh((absf(sample) - 0.72) / 0.24))
		samples.encode_s16(i * 2, int(sample * 32767))
	stream.data = samples
	return stream

func set_paused(value: bool) -> void:
	for voice in voices:
		voice.stream_paused = value

func _exit_tree() -> void:
	for voice in voices:
		voice.stop()
		voice.stream = null
