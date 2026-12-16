"""Create the game's original mono PCM loops and transients. Run from the project root."""
import math, random, wave, struct
from pathlib import Path

RATE = 24000
TAU = math.tau
rng = random.Random(1207)
out = Path('audio')
out.mkdir(exist_ok=True)


def bake(name, seconds, render, loop=False):
    frames = round(RATE * seconds)
    data = [render(i / RATE) for i in range(frames)]
    if loop:
        # Crossfade a short lead-in for a seamless filtered noise bed.
        n = 1200
        tail = [render((frames + i) / RATE) for i in range(n)]
        for i in range(n):
            data[i] = tail[i]*(1-i/n) + data[i]*(i/n)
    else:
        for i in range(96):
            data[i] *= i/96
            data[-1-i] *= i/96
    gain = 28000 / max(abs(v) for v in data)
    with wave.open(str(out / (name + '.wav')), 'wb') as w:
        w.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        w.writeframes(struct.pack('<%dh' % frames, *(int(v * gain) for v in data)))


def noise(a, b):
    low = high = 0
    def band():
        nonlocal low, high
        x = rng.uniform(-1, 1)
        high += a * (x-high)
        low += b * (x-low)
        return high-low
    return band


sin = math.sin
exp = math.exp
rumble, hiss, air = noise(.072, .015), noise(.34, .042), noise(.021, .006)


def engine(t):
    x = TAU * 40 * t + .037*sin(TAU*3*t) + .014*sin(TAU*7*t)
    return (.43*sin(2*x) + .20*sin(3*x+.12) + .18*sin(4*x) + .1*sin(5*x+.4)
            + .06*sin(6*x) + .045*sin(9*x) + .03*sin(13*x) + rumble()*.27) * (1+.09*sin(x*.5))


bake('powertrain', 2, engine, True)
bake('asphalt', 3, lambda t: rumble()*.86 + hiss()*.17 + air()*.45, True)
bake('air', 4, lambda t: air()*.8 + hiss()*.08 + rumble()*.14, True)
bake('pass', 2, lambda t: rumble()*.63 + hiss()*.18 + .037*sin(TAU*118*t+.16*sin(TAU*6*t)), True)
bake('relay', .105, lambda t: (.52*hiss()+.32*sin(7500*t)+.28*sin(3800*t))*exp(-147*t)
     + (0 if t<.025 else .26*sin(5000*t)*exp(-120*(t-.025))))
bake('impact', .83, lambda t: (sin(TAU*(91*t-52*t*t))*.6 + rumble()*3)*exp(-9*t)
     + hiss()*exp(-12*t) + (0 if t<.08 else .3*(hiss()*2+sin(651*t))*exp(-12*(t-.08))))
bake('abs', .5, lambda t: (.5*hiss()+rumble()+.09*sin(2960*t+5*sin(43*t)))*(.68+.31*sin(89*t)), True)
bake('shift', .21, lambda t: (.55*rumble()+.22*sin(810*t)+.2*hiss())*exp(-28*t))
bake('horn', .53, lambda t: (.47*sin(TAU*410*t)+.34*sin(TAU*507*t)+.22*sin(TAU*820*t)) * min(1,t*40,(.53-t)*12))
