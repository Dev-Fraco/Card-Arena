class_name Sfx
extends Node
## Sons gerados em código (sem arquivos de áudio): tons com varredura de frequência e envelope.

const RATE := 22050
const MAX_VOICES := 8
## nome: [frequência inicial, frequência final, duração em segundos, volume]
const SOUNDS := {
	"deploy": [440.0, 660.0, 0.12, 0.25],
	"shot": [880.0, 440.0, 0.08, 0.15],
	"hit": [260.0, 180.0, 0.05, 0.2],
	"spell": [160.0, 60.0, 0.35, 0.4],
	"tower": [90.0, 40.0, 0.6, 0.45],
	"win": [660.0, 990.0, 0.5, 0.35],
	"lose": [300.0, 150.0, 0.6, 0.35],
}

static var _cache: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []


static func tone_stream(freq_start: float, freq_end: float, duration: float, volume: float) -> AudioStreamWAV:
	var n := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		phase += TAU * lerpf(freq_start, freq_end, t) / RATE
		var fade_in := minf(1.0, float(i) / (RATE * 0.01))
		var env := (1.0 - t) * fade_in
		data.encode_s16(i * 2, int(sin(phase) * env * volume * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	return stream


static func stream_for(kind: String) -> AudioStreamWAV:
	if not _cache.has(kind):
		var p: Array = SOUNDS.get(kind, [440.0, 440.0, 0.1, 0.0])
		_cache[kind] = tone_stream(float(p[0]), float(p[1]), float(p[2]), float(p[3]))
	return _cache[kind]


func play(kind: String) -> void:
	var player: AudioStreamPlayer = null
	for v in _voices:
		if not v.playing:
			player = v
			break
	if player == null:
		if _voices.size() >= MAX_VOICES:
			return
		player = AudioStreamPlayer.new()
		add_child(player)
		_voices.append(player)
	player.stream = stream_for(kind)
	player.play()
