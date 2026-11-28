"""Render an original double strike of the courtyard bell. Requires ffmpeg."""

from array import array
import math
from pathlib import Path
import random
import subprocess
import sys

RATE = 32000
DURATION = 4.6
# Each casting mode has its own frequency, initial level and decay time.
MODES = [
    (324, 0.34, 1.50),
    (651, 0.68, 1.20),
    (785, 0.34, 0.93),
    (977, 0.13, 0.86),
    (1294, 0.45, 0.79),
    (1721, 0.17, 0.45),
    (2150, 0.10, 0.37),
    (2771, 0.10, 0.24),
    (3614, 0.06, 0.12),
]
STRIKES = [(0.055, 1.0), (0.78, 0.70)]


def ring():
    signal = [0.0] * round(RATE * DURATION)
    noise = random.Random(2019)
    for offset, strength in STRIKES:
        start = round(RATE * offset)
        for i in range(start, len(signal)):
            t = (i - start) / RATE
            body = 0.0
            for frequency, level, decay in MODES:
                phase = math.tau * frequency * t
                # Unequal walls split each mode and slowly colour the decay.
                body += (
                    level
                    * math.exp(-t / decay)
                    * (0.73 * math.sin(phase) + 0.27 * math.sin(phase * 1.0027))
                )
            attack = 1 - math.exp(-t / 0.0018)
            clapper = 0.14 * math.exp(-t / 0.012) * noise.uniform(-1, 1)
            signal[i] += strength * attack * (body + clapper)
    dry = signal.copy()
    for seconds, amount in [(0.038, 0.12), (0.082, 0.07), (0.133, 0.04)]:
        delay = round(seconds * RATE)
        for i in range(delay, len(signal)):
            signal[i] += dry[i - delay] * amount
    gain = 0.82 * 32767 / max(map(abs, signal))
    fade = round(0.25 * RATE)
    pcm = array("h", (round(gain * v * min(1, (len(signal) - 1 - i) / fade)) for i, v in enumerate(signal)))
    if sys.byteorder != "little":
        pcm.byteswap()
    return pcm


if __name__ == "__main__":
    path = Path(__file__).resolve().parents[1] / "assets" / "school_bell.ogg"
    subprocess.run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-f",
            "s16le",
            "-ar",
            str(RATE),
            "-ac",
            "1",
            "-i",
            "pipe:0",
            "-ac",
            "2",
            "-c:a",
            "vorbis",
            "-strict",
            "experimental",
            "-b:a",
            "96k",
            str(path),
        ],
        input=ring().tobytes(),
        check=True,
    )
