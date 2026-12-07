#!/usr/bin/env python3
import math
import random
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 22050
OUTPUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "battle"
RNG = random.Random(7319)


def buffer(duration):
    return [0.0] * round(duration * SAMPLE_RATE)


def tone(samples, frequency, start, duration, volume, decay=4.0, attack=0.006, harmonic=0.0):
    offset = round(start * SAMPLE_RATE)
    count = round(duration * SAMPLE_RATE)
    for index in range(count):
        position = offset + index
        if position >= len(samples):
            break
        t = index / SAMPLE_RATE
        envelope = min(1.0, t / max(attack, 0.0001)) * math.exp(-decay * t / duration)
        value = math.sin(math.tau * frequency * t)
        value += harmonic * math.sin(math.tau * frequency * 2.01 * t)
        samples[position] += volume * envelope * value


def sweep(samples, first_frequency, last_frequency, duration, volume, decay=3.0):
    phase = 0.0
    for index in range(len(samples)):
        t = index / SAMPLE_RATE
        progress = index / max(1, len(samples) - 1)
        frequency = first_frequency + (last_frequency - first_frequency) * progress
        phase += math.tau * frequency / SAMPLE_RATE
        envelope = min(1.0, t / 0.012) * math.exp(-decay * progress)
        samples[index] += volume * envelope * math.sin(phase)


def noise(samples, start, duration, volume, decay=5.0, color=0.35, whoosh=False):
    offset = round(start * SAMPLE_RATE)
    count = round(duration * SAMPLE_RATE)
    filtered = 0.0
    for index in range(count):
        position = offset + index
        if position >= len(samples):
            break
        progress = index / max(1, count - 1)
        filtered += color * (RNG.uniform(-1.0, 1.0) - filtered)
        envelope = math.exp(-decay * progress)
        if whoosh:
            envelope *= math.sin(math.pi * progress) ** 1.5
        else:
            envelope *= min(1.0, index / 24.0)
        samples[position] += volume * envelope * filtered


def save(name, samples, peak=0.88):
    fade_in = max(1, round(0.004 * SAMPLE_RATE))
    fade_out = max(1, round(0.025 * SAMPLE_RATE))
    for index in range(fade_in):
        samples[index] *= index / fade_in
    for index in range(fade_out):
        samples[-index - 1] *= index / fade_out
    maximum = max(max(abs(value) for value in samples), 0.001)
    scale = min(1.0, peak / maximum)
    pcm = bytearray()
    for value in samples:
        pcm.extend(struct.pack("<h", round(max(-1.0, min(1.0, value * scale)) * 32767)))
    path = OUTPUT / f"{name}.wav"
    with wave.open(str(path), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(SAMPLE_RATE)
        output.writeframes(pcm)


def generate():
    OUTPUT.mkdir(parents=True, exist_ok=True)

    samples = buffer(0.34)
    noise(samples, 0.0, 0.12, 0.8, 8.0, 0.6)
    for frequency, volume in [(105, 0.42), (690, 0.34), (1130, 0.24), (1740, 0.14)]:
        tone(samples, frequency, 0.0, 0.34, volume, 5.0, harmonic=0.15)
    save("melee", samples)

    samples = buffer(0.3)
    noise(samples, 0.015, 0.28, 0.75, 1.2, 0.48, True)
    tone(samples, 180, 0.0, 0.2, 0.4, 5.0, harmonic=0.35)
    tone(samples, 540, 0.0, 0.16, 0.18, 6.0)
    save("arrow", samples)

    samples = buffer(0.48)
    noise(samples, 0.0, 0.2, 0.95, 5.0, 0.32)
    tone(samples, 68, 0.0, 0.48, 0.8, 4.0, harmonic=0.3)
    tone(samples, 315, 0.0, 0.35, 0.35, 5.0, harmonic=0.2)
    tone(samples, 790, 0.0, 0.3, 0.2, 5.0)
    save("critical", samples)

    samples = buffer(0.48)
    noise(samples, 0.0, 0.28, 0.8, 3.5, 0.12)
    sweep(samples, 145, 52, 0.42, 0.48, 3.0)
    tone(samples, 62, 0.0, 0.48, 0.5, 4.0, harmonic=0.25)
    save("death", samples)

    samples = buffer(0.8)
    for index, frequency in enumerate([523.25, 659.25, 783.99, 1046.5]):
        tone(samples, frequency, index * 0.085, 0.62, 0.3, 3.2, harmonic=0.12)
    save("heal", samples)

    samples = buffer(1.0)
    noise(samples, 0.0, 0.95, 1.15, 3.2, 0.1)
    noise(samples, 0.0, 0.13, 0.75, 5.0, 0.65)
    tone(samples, 52, 0.0, 0.9, 0.9, 3.5, harmonic=0.4)
    save("explosion", samples)

    samples = buffer(0.82)
    noise(samples, 0.0, 0.45, 0.5, 2.8, 0.75)
    for index, frequency in enumerate([1174.7, 1568.0, 2093.0, 2637.0]):
        tone(samples, frequency, index * 0.035, 0.7, 0.2, 3.0, harmonic=0.1)
    save("ice", samples)

    samples = buffer(0.65)
    noise(samples, 0.0, 0.55, 1.1, 3.5, 0.72)
    noise(samples, 0.0, 0.18, 0.65, 1.5, 0.16)
    tone(samples, 92, 0.0, 0.45, 0.45, 4.0, harmonic=0.5)
    save("lightning", samples)

    samples = buffer(0.8)
    sweep(samples, 190, 720, 0.65, 0.36, 2.0)
    tone(samples, 440, 0.08, 0.65, 0.24, 2.5, harmonic=0.3)
    tone(samples, 660, 0.18, 0.55, 0.18, 2.5)
    save("arcane", samples)

    samples = buffer(0.9)
    tone(samples, 110, 0.0, 0.85, 0.38, 2.5, harmonic=0.5)
    for index, frequency in enumerate([220, 330, 440, 660]):
        tone(samples, frequency, index * 0.09, 0.65, 0.23, 2.8, harmonic=0.15)
    save("summon", samples)

    samples = buffer(1.25)
    for frequency, start in [(196, 0.0), (196, 0.32), (246.94, 0.32), (293.66, 0.62), (392, 0.62)]:
        tone(samples, frequency, start, 0.58, 0.28, 2.6, attack=0.04, harmonic=0.45)
    noise(samples, 0.0, 0.18, 0.35, 4.0, 0.14)
    save("start", samples)

    samples = buffer(1.7)
    for index, frequency in enumerate([392, 493.88, 587.33, 783.99]):
        tone(samples, frequency, index * 0.16, 1.15, 0.3, 2.4, attack=0.018, harmonic=0.18)
    for frequency in [392, 493.88, 587.33]:
        tone(samples, frequency, 0.75, 0.9, 0.2, 2.5, attack=0.025)
    save("victory", samples)

    samples = buffer(1.7)
    for index, frequency in enumerate([392, 329.63, 261.63, 196]):
        tone(samples, frequency, index * 0.22, 1.1, 0.3, 2.3, attack=0.025, harmonic=0.28)
    tone(samples, 65.4, 0.65, 1.0, 0.28, 2.2, harmonic=0.35)
    save("defeat", samples)

    samples = buffer(8.0)
    noise(samples, 0.0, 8.0, 0.16, 0.0, 0.06)
    for start in [0.0, 2.0, 4.0, 6.0]:
        tone(samples, 58, start, 0.55, 0.25, 4.5, harmonic=0.4)
        noise(samples, start, 0.2, 0.16, 4.0, 0.12)
    for start, frequency in [(1.1, 710), (3.65, 920), (5.25, 630), (7.1, 810)]:
        tone(samples, frequency, start, 0.35, 0.055, 5.0, harmonic=0.2)
        noise(samples, start, 0.08, 0.07, 4.0, 0.55)
    save("ambience", samples, peak=0.7)


if __name__ == "__main__":
    generate()
