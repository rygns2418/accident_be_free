"""Bake the original cabin, road, indicator and chime sounds. No audio input."""
from math import exp, pi, sin, sqrt, tanh
from pathlib import Path
from random import Random
import struct
import wave

RATE = 24000
TAU = 2 * pi
rng = Random(2418)
folder = Path(__file__).resolve().parent.parent / "audio" / "byeongjeom"
folder.mkdir(parents=True, exist_ok=True)


def filtered_noise(low, high):
    a = exp(-TAU * low / RATE)
    b = exp(-TAU * high / RATE)
    lo = hi = 0.

    def sample():
        nonlocal lo, hi
        n = rng.uniform(-1., 1.)
        hi = hi * b + n * (1 - b)
        lo = lo * a + n * (1 - a)
        return hi - lo

    return sample


def bake(name, seconds, synth, level, repeat=False):
    count = int(seconds * RATE)
    fade = int(.3 * RATE) if repeat else 0
    data = [synth(i / RATE) for i in range(count + fade)]
    for i in range(fade):
        x = i / fade
        data[i] = data[i] * x + data[count+i] * (1-x)
    data = data[:count]
    gain = level / sqrt(sum(v*v for v in data) / count)
    pcm = [round(31000 * tanh(gain * v)) for v in data]
    with wave.open(str(folder / (name + ".wav")), "wb") as f:
        f.setparams((1, 2, RATE, count, "NONE", "PCM"))
        f.writeframes(struct.pack(f"<{count}h", *pcm))


fan = filtered_noise(90, 740)
body = filtered_noise(30, 103)
tread = filtered_noise(80, 630)
air = filtered_noise(570, 2050)


def cabin(t):
    # Low fan wash, idle harmonics and the body resonance.
    phase = TAU * 41 * t + .11*sin(TAU*2*t)
    return .068*sin(phase) + .036*sin(2*phase) + .046*sin(TAU*56*t) + body()*1.7 + fan()*.82


def motor(t):
    # A four-cylinder firing cycle plus intake and gearbox harmonics.
    phase = TAU*44.5*t + .046*sin(TAU*5*t) + .014*sin(TAU*17*t)
    pressure = .53*sin(2*phase) + .18*sin(phase+.2) + .11*sin(4*phase+.53)
    return pressure*(1+.07*sin(TAU*7*t)) + .044*sin(6*phase) + .015*sin(9*phase) + body()*1.35


def roll(t):
    patch = 1 + .055*sin(TAU*1.4*t) + .045*sin(TAU*6.6*t)
    return patch*(body()*2.35 + tread()*.52 + air()*.088) + .023*sin(TAU*120*t)


def relay(t):
    contact = sin(TAU*1150*t) + .32*sin(TAU*1630*t) + air()
    return contact*exp(-102*t) + .39*sin(TAU*540*t)*exp(-63*t)


def bell(t):
    return (1-exp(-80*t)) * exp(-8*t) * (sin(TAU*826*t)+.2*sin(TAU*1652*t))


bake("cabin", 5, cabin, .14, True)
bake("motor", 4, motor, .18, True)
bake("roll", 5, roll, .16, True)
bake("tick", .106, relay, .17)
bake("chime", .82, lambda t: bell(t)+(.76*bell((t-.16)*1.26) if t>.16 else 0), .158)
