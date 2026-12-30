#!/usr/bin/env python3
"""Verify the bundled audible completion cue survives past timer zero."""
import math
import struct
import sys
import wave

with wave.open(sys.argv[1], "rb") as wav:
    assert wav.getnchannels() == 1
    assert wav.getsampwidth() == 2
    rate = wav.getframerate()
    assert wav.getnframes() == 40 * rate
    samples = struct.unpack(f"<{wav.getnframes()}h", wav.readframes(wav.getnframes()))

def rms(start, end):
    section = samples[round(start * rate):round(end * rate)]
    return math.sqrt(sum(x * x for x in section) / len(section))

assert rms(39.0, 39.3) > 10000, "first completion pulse missing"
assert rms(39.4, 39.82) > 10000, "second completion pulse missing"
assert rms(39.3, 39.4) == 0, "missing pause between completion pulses"
assert rms(39.82, 40.0) == 0, "missing cleanup tail"
assert rms(39.0, 39.3) > 2 * rms(3.0, 3.18), "completion cue must be clearly distinct"
print("Completion waveform verified: two clear pulses after 39 seconds.")
