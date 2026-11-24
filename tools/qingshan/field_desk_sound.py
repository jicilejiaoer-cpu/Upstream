"""Synthesize the desk's paper and bamboo sounds. Requires Python 3."""
from array import array
from math import cos, exp, pi, sin, tau
from pathlib import Path
from random import Random
import wave

RATE = 24000
DEST = Path(__file__).resolve().parents[2] / "game/assets/field_desk/sound"


def write_wav(name, samples):
    with wave.open(str(DEST / (name + ".wav")), "wb") as wav:
        wav.setparams((2, 2, RATE, 0, "NONE", ""))
        wav.writeframes(samples.tobytes())


def stereo(seconds, seed, paper=False):
    rng = Random(seed)
    samples = array("h")
    low = [0., 0.]
    mid = [0., 0.]
    for i in range(round(seconds * RATE)):
        t = i / RATE
        # Taper the ends of the wind loop before the next quiet intake.
        edge = min(1., t * 3., (seconds - t) * 3.)
        breath = .65 - .29 * cos(tau * t / seconds) + .09 * sin(tau * t * 3 / seconds)
        shared = rng.uniform(-1, 1)
        for ch in range(2):
            noise = shared * .65 + rng.uniform(-.35, .35)
            low[ch] += .028 * (noise - low[ch])
            mid[ch] += .32 * (noise - mid[ch])
            if paper:
                # The sheet lifts, runs over a thumb, and settles against the desk.
                swipe = sin(pi * t / seconds) ** 2
                fold = exp(-((t - .24) / .026) ** 2) + .55 * exp(-((t - .33) / .018) ** 2)
                value = (mid[ch] - low[ch]) * swipe * (.74 + .32 * sin(62 * t + 23 * t * t))
                value += (noise - mid[ch]) * fold * .29
            else:
                value = breath * (.86 * low[ch] + .08 * mid[ch])
                # Hollow, lightly pitched strikes of dry bamboo in the breeze.
                for at, pitch, side in ((2.41, 575, 0), (2.59, 677, 0), (7.63, 423, 1), (10.82, 633, 1)):
                    age = t - at
                    if 0 < age < .24:
                        ring = sin(tau * pitch * age) + .42 * sin(tau * pitch * 2.34 * age)
                        value += (.105 if ch == side else .067) * min(1., age * 550) * exp(-age * 30) * ring
            samples.append(round(32760 * max(-1., min(1., value * edge))))
    return samples


if __name__ == "__main__":
    DEST.mkdir(exist_ok=True, parents=True)
    write_wav("winter_bamboo", stereo(13.6, 2014))
    write_wav("turn_sheet", stereo(.42, 109, paper=True))
