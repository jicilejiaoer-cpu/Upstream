"""Synthesize the desk's paper, bamboo and seal sounds. Requires Python 3."""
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


def stamp_on_paper():
    """One hand presses the wooden seal onto a sheet over a wooden board."""
    rng = Random(304)
    samples = array("h")
    low = mid = 0.
    for i in range(round(.27 * RATE)):
        age = i / RATE - .012
        if age < 0:
            samples.extend((0, 0))
            continue
        noise = rng.uniform(-1, 1)
        low += .10 * (noise - low)
        mid += .51 * (noise - mid)
        attack = min(1., age / .0013)
        # Brief compression against the paper, with a lower, longer desk resonance.
        body = .24 * sin(tau * 142 * age) * exp(-51 * age)
        body += .16 * sin(tau * 337 * age) * exp(-83 * age)
        body += .065 * sin(tau * 711 * age) * exp(-149 * age)
        body += (.32 * mid + .13 * (noise - mid)) * exp(-94 * age)
        settle = max(0., age - .014)
        body += .043 * sin(tau * 254 * settle) * exp(-112 * settle)
        # A little drag of the paper fibres as the face lifts.
        paper = (mid - low) * .036 * exp(-((age - .087) / .021) ** 2)
        sample = round(32760 * (attack * body + paper))
        samples.extend((sample, round(.95 * sample)))
    return samples


if __name__ == "__main__":
    DEST.mkdir(exist_ok=True, parents=True)
    write_wav("winter_bamboo", stereo(13.6, 2014))
    write_wav("turn_sheet", stereo(.42, 109, paper=True))
    write_wav("registry_stamp", stamp_on_paper())
