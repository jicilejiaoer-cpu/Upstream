"""Synthesize the small splash and rising bubble as the bamboo leaf's drop lands."""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
DESTINATION = Path(__file__).resolve().parents[1] / "assets" / "spring_drop.wav"


def main():
    random_samples = random.Random(2035)
    samples = bytearray()
    phase = 0.0
    overtone = 0.0
    noise = 0.0
    for index in range(round(RATE * 0.72)):
        t = index / RATE
        pitch = 610 + 890 * (1 - math.exp(-t / 0.033))
        phase += math.tau * pitch / RATE
        overtone += math.tau * (pitch * 1.71) / RATE
        ring = math.sin(phase) * math.exp(-t / 0.065)
        ring += 0.18 * math.sin(overtone) * math.exp(-t / 0.047)
        noise += 0.38 * (random_samples.uniform(-1, 1) - noise)
        splash = 0.32 * noise * math.exp(-t / 0.020)
        attack = 1 - math.exp(-t / 0.002)
        echo = 0.12 * math.sin(math.tau * 981 * t) * math.exp(-t / 0.14)
        samples.extend(struct.pack("<h", round(18800 * attack * (ring + splash + echo))))
    with wave.open(str(DESTINATION), "wb") as output:
        output.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        output.writeframes(samples)


if __name__ == "__main__":
    main()
