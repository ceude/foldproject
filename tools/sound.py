"""Music and noises for the films. All made here from sines and noise, so there is nothing to license."""
import wave
import numpy as np

R = 48000; rng = np.random.default_rng(11)
def ts(s): return np.arange(int(s * R)) / R
def band(x, lo, hi):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / R); g = 1 / (1 + (lo / np.maximum(f, 1)) ** 6) / (1 + (f / hi) ** 6); return np.fft.irfft(X * np.sqrt(g), len(x))
def noise(s, lo, hi): x = band(rng.standard_normal(int(s * R)), lo, hi); return x / (np.abs(x).max() + 1e-9)
def thud(p=1.0, f=95): t = ts(.26); return (np.sin(2 * np.pi * (f * t + 26 * (1 - np.exp(-t * 34)) / 34 * 3)) * np.exp(-t * 19) * .9 + noise(.26, 160, 1500) * np.exp(-t * 60) * .75) * p
def knock(p=1.0, f=230): t = ts(.12); return (np.sin(2 * np.pi * f * t) * np.exp(-t * 46) * .5 + noise(.12, 400, 3200) * np.exp(-t * 95) * .8) * p
def tick(p=.3): t = ts(.03); return (np.sin(2 * np.pi * 2300 * t) * .6 + noise(.03, 2000, 9000) * .7) * np.exp(-t * 260) * p
def swish(s, lo=700, hi=5000, p=.3): t = ts(s); return noise(s, lo, hi) * np.sin(np.pi * np.minimum(1, t / s)) ** 1.6 * p
def paper(s, p=.4):
    t = ts(s); g = np.zeros(len(t))
    for a in rng.uniform(0, s * .9, int(s * 60)): i = int(a * R); m = min(len(g) - i, int(.012 * R)); g[i:i + m] += np.exp(-np.arange(m) / (.0025 * R)) * rng.uniform(.2, 1)
    return (noise(s, 1400, 9000) * (g * .8 + .16) * np.sin(np.pi * t / s) ** .7) * p
def knife(s, p=.35):
    """A blade drawn through card along a ruler."""
    t = ts(s); e = np.minimum(1, np.minimum(t / .05, (s - t) / .07)); return noise(s, 2300, 8500) * (.7 + .3 * np.sin(2 * np.pi * 23 * t + 2 * np.sin(9 * t))) * e * p

def key(m): return 440 * 2 ** ((m - 69) / 12)
def pluck(m, p=.3, s=1.1):
    """A small wooden bar, struck."""
    f = key(m); t = ts(s); return (np.sin(2 * np.pi * f * t) * np.exp(-t * 5.2) + .32 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t * 19) + .1 * np.sin(2 * np.pi * f * 9.2 * t) * np.exp(-t * 46) + noise(s, 900, 4500) * np.exp(-t * 230) * .22) * p
def low(m, p=.4, s=.5): f = key(m); t = ts(s); return np.tanh((np.sin(2 * np.pi * f * t) + .28 * np.sin(4 * np.pi * f * t)) * 1.3) * np.minimum(1, t / .006) * np.exp(-t * 5) * np.minimum(1, (s - t) / .03) * p
def kick(p=.8): t = ts(.3); return np.sin(2 * np.pi * (46 * t + 92 * (1 - np.exp(-t * 32)) / 32)) * np.exp(-t * 11) * p
def clap(p=.35):
    t = ts(.24); e = sum(np.where(t > d, np.exp(-(t - d) * k), 0) for d, k in ((0, 170), (.011, 170), (.023, 24))); return noise(.24, 850, 5200) * e * p
def shake(p=.08): t = ts(.07); return noise(.07, 5200, 13000) * np.sin(np.pi * np.minimum(1, t / .07)) ** 2 * p

class Track:
    def __init__(self, seconds): self.long = seconds; self.x = np.zeros((int((seconds + 2) * R), 2))
    def put(self, t, x, pan=0.0):
        i = int(round(t * R))
        if i < 0: x, i = x[-i:], 0
        x = x[:max(0, len(self.x) - i)]; self.x[i:i + len(x), 0] += x * (1 - max(0, pan)); self.x[i:i + len(x), 1] += x * (1 + min(0, pan))
    def bed(self, beat, beats, parts, root=62, p=1.0):
        """Four chords that go round: wooden bars, a bass, a kick and claps. `parts` says from which beat on which of them play."""
        chords = [(0, (0, 4, 7, 11)), (9 - 12, (0, 3, 7, 10)), (5 - 12, (0, 4, 7, 9)), (7 - 12, (0, 5, 7, 10))]; line = (0, 2, 1, 3, 2, 1, 3, 2)
        for b in range(beats):
            on = next(v for a, v in reversed(parts) if b >= a); base, chord = chords[b // 4 % 4]
            for h in range(2):
                t = (b + h / 2) * beat; n = line[(b * 2 + h) % 8]; m = root + 12 + base + chord[n] + (12 if n == 0 and b % 4 == 2 else 0)
                if "p" in on and not (b % 4 == 3 and h == 0): self.put(t, pluck(m, (.2 if h else .25) * p), .35 if (b * 2 + h) % 3 == 0 else -.25)
                if "s" in on: self.put(t + (beat / 2 * .08 if h else 0), shake((.09 if h else .05) * p), .3)
            if "b" in on: self.put(b * beat, low(root - 24 + base + (0 if b % 4 < 2 else 7 if b % 4 == 2 else 0), .34 * p, beat * .8))
            if "k" in on and b % 2 == 0: self.put(b * beat, kick(.62 * p))
            if "k" in on and b % 4 == 2: self.put((b + .5) * beat, kick(.4 * p))
            if "c" in on and b % 2 == 1: self.put(b * beat, clap(.24 * p), .1)
    def write(self, path, fade=.6):
        x = self.x[:int(self.long * R)].copy(); f = int(fade * R); x[-f:] *= np.linspace(1, 0, f)[:, None] ** 1.5; x = np.tanh(x * 1.1) * .88
        with wave.open(path, "wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes(np.int16(np.clip(x, -1, 1) * 32767).tobytes())
