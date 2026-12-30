#!/usr/bin/env python3
"""A quiet audible second-by-second workout cue track, no music."""
import math
import struct
import sys
import wave

rate = 22050
workout_duration = 39
duration = 40
samples = [0.0] * (rate * duration)

def cue(start, frequency, length, volume):
    at = round(start * rate)
    count = min(round(length * rate), len(samples) - at)
    for i in range(count):
        envelope = math.sin(math.pi * i / max(1, count)) ** 2
        samples[at + i] += volume * envelope * math.sin(2 * math.pi * frequency * i / rate)

for second in range(workout_duration):
    if second in (0, 3, 16, 29):
        cue(second, 740, 0.18, 0.37)
    elif second in (13, 26):
        cue(second, 440, 0.18, 0.37)
    else:
        cue(second, 560, 0.045, 0.126)
# Distinct, audible two-pulse end signal, starting exactly at timer zero.
# Leave a small tail so the final pulse can finish before audio deactivation.
cue(39.0, 880, 0.30, 0.95)
cue(39.4, 880, 0.42, 0.95)
with wave.open(sys.argv[1], "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(rate)
    w.writeframes(b"".join(struct.pack("<h", round(max(-1, min(1, x)) * 32767)) for x in samples))
