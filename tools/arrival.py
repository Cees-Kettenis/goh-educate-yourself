"""Render the short marimba phrase used at the airport."""
import math
import struct
import wave

rate = 44100
notes = [(0, 62), (.14, 66), (.28, 69), (.42, 71), (.56, 74), (.70, 78),
         (1.14, 76), (1.42, 71), (1.70, 69), (1.98, 62), (1.98, 74)]
samples = [0.] * (rate * 3)
for start, midi in notes:
    hz = 440 * 2 ** ((midi - 69) / 12)
    for i in range(rate):
        t = i / rate
        a = math.tau * hz * t
        tone = math.sin(a) + .29 * math.sin(a * 2) + .12 * math.sin(a * 4.01)
        samples[round(start * rate) + i] += tone * min(1., 260 * t) * math.exp(-7 * t)
with wave.open("art/audio/arrival.wav", "wb") as f:
    f.setparams((1, 2, rate, 0, "NONE", ""))
    f.writeframes(struct.pack(f"<{len(samples)}h", *(int(x * 11300) for x in samples)))
