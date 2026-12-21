class_name VoiceCodec
## Sprache für das Netz: 16 kHz, IMA-ADPCM mit 4 Bit pro Wert, also 8 kB pro Sekunde.
## Jedes Paket trägt seinen Startzustand selbst, verlorene Pakete stören die nächsten nicht.

const RATE := 16000
const FRAME := 640                      ## Werte pro Paket, 40 ms
const BYTES := 3 + FRAME / 2

const INDEX: PackedInt32Array = [-1, -1, -1, -1, 2, 4, 6, 8]
const STEPS: PackedInt32Array = [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45,
	50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371,
	408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272,
	2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487,
	12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]

var _index := 0


## Verpackt genau FRAME Werte von -1 bis 1.
func encode(samples: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(BYTES)
	var guess := clampi(int(samples[0] * 32767.0), -32768, 32767)
	var index := _index
	out.encode_s16(0, guess)
	out[2] = index
	for i in FRAME:
		var diff := clampi(int(samples[i] * 32767.0), -32768, 32767) - guess
		var code := 0
		if diff < 0:
			code = 8
			diff = -diff
		var step := STEPS[index]
		var change := step >> 3
		if diff >= step:
			code |= 4
			diff -= step
			change += step
		if diff >= step >> 1:
			code |= 2
			diff -= step >> 1
			change += step >> 1
		if diff >= step >> 2:
			code |= 1
			change += step >> 2
		guess = clampi(guess - change if code & 8 else guess + change, -32768, 32767)
		index = clampi(index + INDEX[code & 7], 0, 88)
		out[3 + (i >> 1)] |= code << (4 * (i & 1))
	_index = index
	return out


## Liefert FRAME Werte oder nichts, wenn das Paket nicht stimmt.
static func decode(data: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if data.size() != BYTES or data[2] > 88:
		return out
	out.resize(FRAME)
	var guess := data.decode_s16(0)
	var index := data[2]
	for i in FRAME:
		var code := (data[3 + (i >> 1)] >> (4 * (i & 1))) & 15
		var step := STEPS[index]
		var change := step >> 3
		if code & 4:
			change += step
		if code & 2:
			change += step >> 1
		if code & 1:
			change += step >> 2
		guess = clampi(guess - change if code & 8 else guess + change, -32768, 32767)
		index = clampi(index + INDEX[code & 7], 0, 88)
		out[i] = guess / 32768.0
	return out
