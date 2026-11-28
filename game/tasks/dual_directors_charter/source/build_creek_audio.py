"""Synthesize an original seamless night creek and a pair of answering frogs."""

import math
from pathlib import Path
import random
import struct
import subprocess
import tempfile
import wave

RATE = 22050
DURATION = 12
CALLS = (
    (1.1, 360, 0.26),
    (1.63, 375, 0.18),
    (3.7, 518, 0.23),
    (5.02, 342, 0.27),
    (5.54, 360, 0.21),
    (8.35, 485, 0.23),
    (8.71, 515, 0.18),
    (10.13, 354, 0.28),
)


def main():
    rng = random.Random(5800)
    fast = slow = 0.0
    frames = bytearray()
    for i in range(RATE * DURATION):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        fast += 0.37 * (noise - fast)
        slow += 0.08 * (noise - slow)
        ripple = 0.82 + 0.18 * math.sin(math.tau * t / 4)
        water = (fast - slow) * ripple * 0.22 + slow * 0.14
        # Ease only the water across the seam. Neither frog calls near it.
        value = water * min(1.0, t * 60, (DURATION - t) * 60)
        for onset, hz, length in CALLS:
            u = t - onset
            if 0 <= u < length:
                envelope = math.sin(math.pi * u / length) ** 1.3
                reed = math.tau * (hz * u + 75 * u * u)
                trill = 0.62 + 0.38 * math.cos(math.tau * 35 * u)
                value += (
                    envelope
                    * trill
                    * (0.13 * math.sin(reed) + 0.06 * math.sin(2 * reed))
                )
        frames.extend(struct.pack("<h", round(value * 32767)))

    output = Path(__file__).resolve().parents[1] / "assets" / "night_creek.ogg"
    with tempfile.TemporaryDirectory() as scratch:
        wav = Path(scratch) / "source.wav"
        with wave.open(str(wav), "wb") as stream:
            stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            stream.writeframes(frames)
        subprocess.run(
            [
                "ffmpeg",
                "-v",
                "error",
                "-y",
                "-i",
                str(wav),
                "-ac",
                "2",
                "-c:a",
                "vorbis",
                "-strict",
                "experimental",
                "-b:a",
                "72k",
                str(output),
            ],
            check=True,
        )


if __name__ == "__main__":
    main()
