"""Render the original, deterministic soundtrack and sound effects as PCM WAV."""
from array import array
from math import exp, pi, sin, tau
from pathlib import Path
from random import Random
import sys
import wave

RATE = 22050
OUTPUT = Path(__file__).resolve().parents[1] / "assets" / "audio"


def write(name, samples):
    pcm = array("h", (round(max(-1.0, min(1.0, value)) * 32767) for value in samples))
    if sys.byteorder != "little":
        pcm.byteswap()
    with wave.open(str(OUTPUT / f"{name}.wav"), "wb") as stream:
        stream.setparams((1, 2, RATE, 0, "NONE", "PCM"))
        stream.writeframes(pcm.tobytes())


def pluck(song, start, note, length, amount):
    beginning = round(start * RATE)
    frequency = 440 * 2 ** ((note - 69) / 12)
    for index in range(round(length * RATE)):
        seconds = index / RATE
        fade = min(1.0, seconds / 0.022, (length - seconds) / 0.16)
        phase = tau * frequency * seconds
        tone = (
            0.63 * exp(-seconds * 2.6) * sin(phase)
            + 0.20 * exp(-seconds * 4.2) * sin(phase * 2.003)
            + 0.12 * exp(-seconds * 6.5) * sin(phase * 3.008)
            + 0.05 * exp(-seconds * 10.7) * sin(phase * 4.12)
        )
        song[(beginning + index) % len(song)] += amount * fade * tone


def harbor_theme():
    measure = 3.2
    chords = (
        ((48, 55, 59, 62), (64, 67, 74)),
        ((45, 52, 55, 60), (72, 67, 69)),
        ((41, 48, 52, 55), (64, 67, 72)),
        ((43, 50, 57, 62), (71, 69, 62)),
        ((48, 55, 59, 64), (67, 74, 76)),
        ((40, 47, 55, 59), (74, 71, 67)),
        ((41, 48, 52, 57), (69, 72, 67)),
        ((43, 50, 53, 59), (65, 62, 67)),
    )
    song = [0.0] * round(RATE * measure * len(chords))
    for count, (chord, melody) in enumerate(chords):
        origin = count * measure
        for offset, index in ((0, 0), (0.4, 2), (0.8, 1), (1.2, 3), (2, 2), (2.4, 1)):
            pluck(song, origin + offset, chord[index], 1.8, 0.105)
        for offset, note in zip((0.83, 1.63, 2.43), melody):
            pluck(song, origin + offset, note, 1.6, 0.12)
    return song


def ambience(kind):
    duration = 12.0
    random = Random(703 if kind == "tide" else 101)
    slow = 0.0
    smooth = 0.0
    for index in range(round(duration * RATE)):
        time = index / RATE
        raw = random.uniform(-1, 1)
        slow += 0.009 * (raw - slow)
        smooth += 0.19 * (raw - smooth)
        edge = min(1.0, time * 3, (duration - time) * 3)
        if kind == "tide":
            swell = 0.48 + 0.40 * sin(tau * time / 6 + 1.0) + 0.12 * sin(tau * time / 3)
            yield edge * (slow * 0.63 + smooth * 0.065) * swell
        else:
            yield edge * (smooth * 0.19 + (raw - smooth) * 0.026)


def effect(seconds, frequency, rise, gain, tremolo=0):
    for index in range(round(seconds * RATE)):
        time = index / RATE
        fade = min(time / 0.012, 1.0, (seconds - time) / 0.033)
        phase = tau * (frequency * time + rise * time ** 2 / 2)
        pulse = 0.76 + 0.24 * sin(tau * tremolo * time) if tremolo else 1.0
        yield fade * gain * pulse * exp(-5 * time) * (0.8 * sin(phase) + 0.2 * sin(2 * phase))


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    write("harbor_theme", harbor_theme())
    for kind in ("tide", "rain"):
        write(kind, ambience(kind))
    for name, notes in {
        "tap": (0.11, 540, -1250, 0.13),
        "bite": (0.38, 330, 1350, 0.23),
        "pet": (0.53, 255, -275, 0.26, 23),
        "sail": (0.34, 195, 280, 0.18),
    }.items():
        write(name, effect(*notes))
    reward = [0.0] * round(RATE * 0.85)
    for offset, note in ((0.0, 72), (0.12, 76), (0.25, 79)):
        pluck(reward, offset, note, 0.59, 0.27)
    write("catch", reward)


if __name__ == "__main__":
    main()
