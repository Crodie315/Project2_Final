"""Synthesizes placeholder voices with formant synthesis (no recordings):
cries of "help!" for a child, a woman and a man, screams for falling people,
plus boss-fight sounds (laugh, roar, hits, glass, mutation).
Usage: python make_voices.py <audio folder>"""
import struct, sys, numpy as np
from scipy.signal import lfilter
SR = 22050
rng = np.random.default_rng(42)
OUT = sys.argv[1]

def write(name, x):
    x = np.clip(x / (np.max(np.abs(x)) + 1e-9) * 0.85, -1, 1)
    data = (x * 32767).astype('<i2').tobytes()
    chunks = b'fmt ' + struct.pack('<IHHIIHH', 16, 1, 1, SR, SR * 2, 2, 16) + b'data' + struct.pack('<I', len(data)) + data
    with open(f'{OUT}/{name}.wav', 'wb') as f:
        f.write(b'RIFF' + struct.pack('<I', 4 + len(chunks)) + b'WAVE' + chunks)

def resonator(x, f, bw):
    r = np.exp(-np.pi * bw / SR); c = -2 * r * np.cos(2 * np.pi * f / SR)
    return lfilter([1 - r], [1, c, r * r], x)

def glottal(f0_curve, breath=0.05):
    ph = np.cumsum(f0_curve / SR) % 1.0
    pulse = np.where(ph < 0.6, np.sin(np.pi * ph / 0.6) ** 2, 0.0)   # Rosenberg-like
    src = np.diff(np.concatenate([[0], pulse]))
    return src + breath * rng.standard_normal(len(src)) * 0.02

def vowel(src, formants, scale=1.0):
    out = np.zeros_like(src)
    for (f, bw, g) in formants:
        out += g * resonator(src, f * scale, bw * scale)
    return out

# Vowel formant sets (F, bandwidth, gain)
EH = [(560, 80, 1.0), (1800, 100, 0.6), (2500, 140, 0.3)]
AH = [(780, 90, 1.0), (1250, 110, 0.7), (2600, 150, 0.25)]
EL = [(380, 80, 1.0), (1100, 120, 0.4), (2600, 160, 0.15)]

def env_adsr(n, a, r):
    e = np.ones(n); A = max(1, int(a * SR)); R = max(1, int(r * SR))
    e[:A] = np.linspace(0, 1, A); e[-R:] *= np.linspace(1, 0, R); return e

def help_cry(f0, scale, length=0.65):
    """ "HEL-P!" : breathy h, shouted eh (pitch falls), l, then a p burst. """
    n_h, n_v, n_l = int(0.07 * SR), int(length * SR), int(0.08 * SR)
    h = resonator(rng.standard_normal(n_h), 1600 * scale, 900) * np.linspace(0.1, 0.6, n_h)
    t = np.arange(n_v) / SR
    f = f0 * (1.25 - 0.35 * t / length) * (1 + 0.025 * np.sin(2 * np.pi * 6 * t))  # falling shout + vibrato
    v = vowel(glottal(f), EH, scale) * env_adsr(n_v, 0.03, 0.08)
    tl = np.arange(n_l) / SR
    l = vowel(glottal(np.full(n_l, f0 * 0.85)), EL, scale) * np.linspace(0.8, 0.0, n_l)
    gap = np.zeros(int(0.05 * SR))
    p = rng.standard_normal(int(0.03 * SR)) * np.linspace(0.5, 0, int(0.03 * SR))
    return np.concatenate([h, v * 1.0, l * 0.6, gap, p * 0.3])

def scream(f0, scale, length=1.4):
    n = int(length * SR); t = np.arange(n) / SR
    f = f0 * (1.0 + 0.6 * np.sin(np.pi * t / length)) * (1 + 0.04 * np.sin(2 * np.pi * 7 * t))
    v = vowel(glottal(f, 0.2), AH, scale) * env_adsr(n, 0.05, 0.4)
    return v + 0.02 * rng.standard_normal(n) * env_adsr(n, 0.05, 0.4)

def shout(x, drive=3.0):
    """Overdrive: a shouted, strained voice instead of a calm one."""
    return np.tanh(x / (np.max(np.abs(x)) + 1e-9) * drive)

# ---- "HELP!" with real articulation: formants glide between the sounds h-E-L-P,
# the h is breath shaped by the vowel, and the p is a closure followed by a burst.
def speak(segments, f0, scale, drive=1.1):
    """segments: (seconds, voiced, noise, (F1, F2, F3), pitch multiplier). Formants and
    pitch glide smoothly from each segment to the next."""
    n_total = sum(int(d * SR) for d, *_ in segments)
    fv = np.zeros((n_total, 3)); voiced = np.zeros(n_total); noise = np.zeros(n_total); pitch = np.zeros(n_total)
    i = 0
    for k, (d, v, nz, F, pm) in enumerate(segments):
        n = int(d * SR)
        nxt = segments[k + 1] if k + 1 < len(segments) else segments[k]
        w = np.linspace(0, 1, n)[:, None]
        fv[i:i + n] = (1 - w) * np.array(F) + w * np.array(nxt[3]) if k + 1 < len(segments) else np.array(F)
        ramp = np.linspace(0, 1, n)
        voiced[i:i + n] = v + (nxt[1] - v) * ramp ** 3
        noise[i:i + n] = nz + (nxt[2] - nz) * ramp ** 3
        pitch[i:i + n] = pm + (nxt[4] - pm) * ramp
        i += n
    f0c = f0 * pitch * (1 + 0.02 * np.sin(2 * np.pi * 5.5 * np.arange(n_total) / SR))
    ph = np.cumsum(f0c / SR) % 1.0
    glot = np.diff(np.concatenate([[0], np.where(ph < 0.55, np.sin(np.pi * ph / 0.55) ** 2, 0.0)]))
    src = glot * voiced + rng.standard_normal(n_total) * 0.06 * noise
    out = np.zeros(n_total)
    gains = (1.0, 0.7, 0.35); bws = (90.0, 110.0, 150.0)
    for j in range(3):   # time-varying resonators, one per formant
        y1 = y2 = 0.0; f = fv[:, j] * scale; bw = bws[j] * scale
        r = np.exp(-np.pi * bw / SR); c1 = 2 * r * np.cos(2 * np.pi * f / SR); c2 = r * r; a = 1 - r
        y = np.empty(n_total)
        for t_ in range(n_total):
            yt = a * src[t_] + c1[t_] * y1 - c2 * y2
            y[t_] = yt; y2 = y1; y1 = yt
        out += gains[j] * y
    return np.tanh(out / (np.max(np.abs(out)) + 1e-9) * drive)

H_ = (600, 1800, 2500); E_ = (620, 1820, 2550); L_ = (380, 1050, 2650); SIL = (380, 1050, 2650)
def help_word(f0, scale, vowel_len=0.32, rise=1.0):
    return speak([
        (0.08, 0.0, 1.0, H_, 1.15 * rise),    # h: breath through the e shape
        (vowel_len, 1.0, 0.08, E_, 1.25 * rise),  # E: the shouted vowel
        (0.06, 0.9, 0.0, E_, 1.05),
        (0.07, 0.6, 0.0, L_, 0.9),          # L
        (0.06, 0.0, 0.0, SIL, 0.85),        # p closure (silence)
        (0.025, 0.0, 1.6, (1500, 2500, 3500), 0.85),  # p burst
        (0.05, 0.0, 0.3, (1200, 2400, 3300), 0.85),   # breath after the p
    ], f0, scale)

voices = {'child': (400, 1.28), 'woman': (310, 1.15), 'man': (190, 1.0)}   # shouting pitch
for name, (f0, sc) in voices.items():
    j = rng.uniform(0.97, 1.03)
    write(f'help_{name}_1', help_word(f0 * j, sc))                                   # "HELP!"
    write(f'help_{name}_2', np.concatenate([help_word(f0 * j, sc, 0.22), np.zeros(int(0.12 * SR)),
                                            help_word(f0 * j * 1.08, sc, 0.3)]))    # "HELP! HELP!"
    write(f'help_{name}_3', help_word(f0 * j * 1.05, sc, 0.75, 1.1))                # "HEEEELP!"
    write(f'scream_{name}', np.tanh(scream(f0 * 1.35, sc, 1.6) * 4.0))

# Isaac's voice: gibberish syllables (like game "talk" sounds) for his cutscene lines.
VOWELS = [EH, AH, EL, [(300, 70, 1.0), (2300, 120, 0.5), (3000, 160, 0.2)], [(450, 80, 1.0), (900, 100, 0.7), (2400, 150, 0.2)]]
def babble(f0, sc, syllables, robot=False):
    out = []
    for k in range(syllables):
        n = int(rng.uniform(0.09, 0.17) * SR)
        f = f0 * rng.uniform(0.85, 1.25) * np.ones(n)
        v = vowel(glottal(f), VOWELS[rng.integers(len(VOWELS))], sc) * env_adsr(n, 0.01, 0.03)
        cons = resonator(rng.standard_normal(int(0.025 * SR)), rng.uniform(1500, 4000), 800) * 0.3
        out += [cons, v, np.zeros(int(rng.uniform(0.01, 0.05) * SR))]
    x = np.concatenate(out)
    if robot:  # ring modulation + crunch for the cyborg
        t = np.arange(len(x)) / SR
        x = shout(x * np.sin(2 * np.pi * 55 * t) + 0.5 * x, 2.5)
    return x
for i in range(4):
    write(f'talk_isaac_{i + 1}', babble(125, 1.0, 7 + i))
for i in range(2):
    write(f'talk_cyborg_{i + 1}', babble(85, 0.9, 6 + i, robot=True))

# Boss: villain laugh "ha-ha-ha-HA"
parts = []
for k, f in enumerate([130, 125, 120, 150]):
    n = int((0.16 if k < 3 else 0.35) * SR)
    h = resonator(rng.standard_normal(int(0.04 * SR)), 1300, 900) * 0.4
    v = vowel(glottal(np.full(n, f) * (1 + 0.03 * np.sin(np.arange(n) / SR * 40))), AH) * env_adsr(n, 0.01, 0.05)
    parts += [h, v, np.zeros(int(0.05 * SR))]
write('laugh', np.concatenate(parts))

# Kong roar: low growl with rough noise, two formants
n = int(1.8 * SR); t = np.arange(n) / SR
f = 70 + 30 * np.sin(np.pi * t / 1.8)
growl = vowel(glottal(f, 1.0) + 0.6 * resonator(rng.standard_normal(n), 300, 400) * 0.05, AH, 0.55)
write('roar', growl * env_adsr(n, 0.15, 0.6))

# Punch / hit: low thump + click
n = int(0.35 * SR); t = np.arange(n) / SR
write('hit', np.sin(2 * np.pi * 90 * t * (1 - 0.5 * t)) * np.exp(-t * 14) + 0.4 * rng.standard_normal(n) * np.exp(-t * 60))

# Glass flask shattering
n = int(0.6 * SR); t = np.arange(n) / SR
glass = sum(np.sin(2 * np.pi * rng.uniform(2500, 6000) * t + rng.uniform(0, 6)) * np.exp(-t * rng.uniform(8, 25)) for _ in range(12))
write('shatter', glass * 0.3 + np.diff(np.concatenate([[0], rng.standard_normal(n)])) * np.exp(-t * 18))

# Mutation: rising sweep + electric buzz
n = int(1.6 * SR); t = np.arange(n) / SR
sweep = np.sin(2 * np.pi * np.cumsum(80 + 900 * (t / 1.6) ** 2) / SR)
buzz = np.sign(np.sin(2 * np.pi * 60 * t)) * 0.3 * (0.5 + 0.5 * np.sin(2 * np.pi * 9 * t))
write('mutate', (sweep * 0.6 + buzz) * env_adsr(n, 0.1, 0.3))

# Pickup blip
n = int(0.25 * SR); t = np.arange(n) / SR
write('pickup', np.sin(2 * np.pi * (600 + 900 * t / 0.25) * t) * env_adsr(n, 0.005, 0.1))
# Explosion: noise burst through a falling low-pass plus a deep thump
n = int(1.6 * SR); t = np.arange(n) / SR
boom = resonator(rng.standard_normal(n), 120, 300) * np.exp(-t * 3.0) * 3.0
boom += resonator(rng.standard_normal(n), 900, 1500) * np.exp(-t * 9.0)
boom += np.sin(2 * np.pi * 45 * t * (1 - 0.3 * t)) * np.exp(-t * 4.0) * 1.5
write('boom', np.tanh(boom / np.max(np.abs(boom)) * 2.0))

# Whoosh (dash / throw): band-passed noise sweeping up then down
n = int(0.45 * SR); t = np.arange(n) / SR
w = np.zeros(n); x = rng.standard_normal(n)
for i in range(0, n, 256):
    f = 300 + 2200 * np.sin(np.pi * i / n)
    w[i:i + 256] = resonator(x[i:i + 256], f, 600)
write('whoosh', w * np.sin(np.pi * t / 0.45) ** 2)

# Plane engine loop: radial-engine drone with propeller beat (2 s, whole cycles)
n = int(2.0 * SR); t = np.arange(n) / SR
drone = sum(np.sin(2 * np.pi * f * t) / k for k, f in enumerate([55, 110, 165, 220, 330], 1))
drone *= 0.7 + 0.3 * np.sin(2 * np.pi * 14 * t)
drone += 0.15 * resonator(rng.standard_normal(n), 400, 500)
write('plane', drone)
print("ok")
