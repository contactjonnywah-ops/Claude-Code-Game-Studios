"""The battle song and the cues of Paper Crane, written note by note.

Run from anywhere:  python design/audio/make_music.py <godot executable>
Writes battle, shamisen, taikobeat, bowed and breath (.wav) into assets/audio. Same result every time.

Recordings (read only, from the browser version's bake/music; makers and licences in assets/audio/CREDITS.md):
biwa, shami, kaya, tom, taiko, flute. The tsuzumi and the bowed string are calculated here.
All tunes stand in the miyako-bushi scale on G: G Ab C D Eb. The song is 64 beats at 100 a minute, a circle.
"""
import os, subprocess, sys, tempfile, wave
import numpy as np

SR, BPM, BEATS = 32000, 100, 64
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE))
MUSIC = os.path.join(ROOT, 'prototypes', 'paper-crane-black-and-white-2026-12-29', 'bake', 'music')
OUT = os.path.join(ROOT, 'assets', 'audio')
feel = np.random.default_rng(11)          # a hand is never quite the same; the seed makes it the same hand

DECODE = '''extends SceneTree
func _initialize() -> void:
	for f in OS.get_cmdline_user_args():
		var s := AudioStreamMP3.load_from_file(f); var b := s.instantiate_playback(); b.start(0.0); var o := PackedVector2Array(); var n := int(s.get_length() * AudioServer.get_mix_rate())
		while o.size() < n:
			var q := b.mix_audio(1.0, mini(4096, n - o.size()))
			if q.is_empty(): break
			o.append_array(q)
		var w := FileAccess.open("res://" + f.get_file().get_basename() + ".raw", FileAccess.WRITE); w.store_32(int(AudioServer.get_mix_rate())); w.store_buffer(o.to_byte_array()); w.close()
	quit()
'''


def recordings(godot, names):
    """There is no ffmpeg here, so Godot decodes the mp3 files"""
    got = {}
    with tempfile.TemporaryDirectory() as d:
        open(os.path.join(d, 'project.godot'), 'w').write('config_version=5\n'); open(os.path.join(d, 'decode.gd'), 'w').write(DECODE)
        subprocess.run([godot, '--headless', '--path', d, '-s', 'res://decode.gd', '--'] + [os.path.join(MUSIC, n + '.mp3').replace('\\', '/') for n in names], capture_output=True, timeout=60)
        for n in names:
            b = open(os.path.join(d, n + '.raw'), 'rb').read(); rate = int.from_bytes(b[:4], 'little'); x = np.frombuffer(b[4:], np.float32).reshape(-1, 2).mean(1).astype(float)
            m = int(len(x) * SR / rate); got[n] = np.interp(np.arange(m) * rate / SR, np.arange(len(x)), tone(x, 20, SR * .45, rate))
    return got


def tone(x, hp=40, lp=15000, rate=SR):
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / rate), 1)
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt((1 + (hp / f) ** 6) * (1 + (f / lp) ** 4)), len(x))


NAMES = {n: i for i, n in enumerate('C Db D Eb E F Gb G Ab A Bb B'.split())}
midi = lambda n: NAMES[n[:-1]] + 12 * (int(n[-1]) + 1)
hz = lambda n: 440 * 2 ** ((midi(n) - 69) / 12)
peak = lambda x: x / abs(x).max()


def at_speed(x, v):
    return np.interp(np.arange(int(len(x) / v)) * v, np.arange(len(x)), x)


def ends(x, rise=.001, fade=.1):
    x = x.copy(); r, f = max(1, int(rise * SR)), min(len(x), int(fade * SR)); x[:r] *= np.linspace(0, 1, r); x[-f:] *= np.linspace(1, 0, f) ** 2; return x


def start(x):
    """a note has to sound on its beat, not after it"""
    i = max(0, int(np.argmax(abs(x) > .18 * abs(x).max())) - int(.003 * SR)); return x[i:]


# ---- the players ------------------------------------------------------------------------------------
def biwa(n, v=1.0, T=1.5):
    """One pluck of the recorded biwa (G2), tuned; high notes ring shorter, as they do on it"""
    s = hz(n) / hz('G2'); x = tone(at_speed(REC['biwa'], s), 60, 2200 + 7000 * v); return peak(ends(start(x)[:int(min(T, 2.3 / s) * SR)], .001, .35 / max(1, s ** .5))) * v


def sweep(notes, v=1.0, apart=.022):
    """The plectrum across several strings"""
    ns = notes.split(); parts = [(int(i * apart * SR), biwa(n, v * (.7 + .3 * i / max(1, len(ns) - 1)))) for i, n in enumerate(ns)]
    x = np.zeros(max(a + len(p) for a, p in parts))
    for a, p in parts: x[a:a + len(p)] += p
    return x


def skin(f, T, ring, bend, snap, v):
    """A struck skin: the partials of a round membrane, the pitch pulled by the cords, and the slap of the fingers.
    f: Hz, ring: seconds it sounds, bend: how far the cords pull the pitch, snap: how hard the slap is"""
    t = np.arange(int(T * SR)) / SR; x = np.zeros(len(t)); pull = 1 + bend * (1 - np.exp(-t / .07)) + .10 * np.exp(-t / .008)
    for m, a, d in ((1, 1, 1), (1.593, .55, .62), (2.136, .38, .5), (2.295, .25, .45), (2.653, .2, .36), (2.917, .15, .3), (3.5, .1, .22), (4.06, .07, .18)):
        x += a * np.sin(2 * np.pi * np.cumsum(f * m * pull * feel.uniform(.997, 1.003)) / SR) * np.exp(-t / (ring * d))
    slap = tone(feel.standard_normal(len(t)), 900, 7000) * np.exp(-t / .006); body = tone(feel.standard_normal(len(t)), 300, 1800) * np.exp(-t / .022)
    return ends(peak(np.tanh(1.6 * peak(x + snap * (slap * .5 + body * .35)))), .0006, .03) * v


def pon(v):
    """ko-tsuzumi, the open stroke: the cords are squeezed after it and the note climbs"""
    x = skin(feel.uniform(.985, 1.015) * 262, .55, .15, .13, .30, 1); y = at_speed(start(REC['tom']), 1.35)[:len(x)]; x[:len(y)] += .28 * peak(y); return peak(x) * v


ta = lambda v: skin(feel.uniform(.98, 1.02) * 540, .16, .030, .02, .9, v)          # the dry stroke with one finger
kan = lambda v: skin(feel.uniform(.985, 1.015) * 690, .30, .060, .01, 1.15, v)     # o-tsuzumi, the hard one


def bow(line, T, v=1.0, press=1.0, tremble=0.0):
    """A bowed string, as on a kokyu: a saw of partials that the small skin body colours, a little hiss of the hair, a hand that shakes.
    line: (second, note, loudness), gliding from one to the next"""
    t = np.arange(int(T * SR)) / SR; ts, ns, vs = [np.array(q, float) for q in zip(*[(s, midi(n), w) for s, n, w in line])]
    m = ns[np.clip(np.searchsorted(ts, t, 'right') - 1, 0, len(ns) - 1)]; k = int(.07 * SR); g = np.hanning(k); m = np.convolve(np.pad(m, (k // 2, k - k // 2 - 1), 'edge'), g / g.sum(), 'valid')
    since = t - ts[np.clip(np.searchsorted(ts, t, 'right') - 1, 0, len(ts) - 1)]; shake = np.sin(2 * np.pi * 5.6 * t + .5 * np.sin(2 * np.pi * .7 * t)) * np.clip((since - .15) / .5, 0, 1)
    wander = np.convolve(feel.standard_normal(len(t)), np.ones(3200) / 3200 ** .5, 'same') * .03
    f = 440 * 2 ** ((m + .32 * shake + wander - .5 * np.exp(-t / .035) - 69) / 12); ph = 2 * np.pi * np.cumsum(f) / SR; x = np.zeros(len(t))
    room = lambda q: .25 + 1.0 / (1 + ((q - 560) / 210) ** 2) + .9 / (1 + ((q - 1250) / 330) ** 2) + .75 / (1 + ((q - 2700) / 600) ** 2)
    for h in range(1, 46): x += np.sin(h * ph + .3 * h * h) / h ** (.85 / press) * room(h * f) * (h * f < 9000) * (1 + .12 * np.sin(2 * np.pi * (3.1 + h * .37) * t + h))
    loud = np.interp(t, ts, vs) * (1 - np.exp(-t / .018)); loud *= 1 + .12 * shake; loud *= 1 - tremble * (.5 + .5 * np.cos(2 * np.pi * 11 * t))
    hair = tone(feel.standard_normal(len(t)), 1500, 6500); x = peak(x) + .10 * peak(hair) * (1 + 2.2 * np.exp(-t / .05)); return ends(x * loud, .002, .5) * v


def breath(line, T, v=1.0):
    """The recorded shakuhachi note (D4), held for as long as it takes and led along `line` like bow()"""
    x = peak(REC['flute']); a, b = int(.35 * SR), int(1.05 * SR); o = int(.12 * SR); w = np.sin(np.linspace(0, np.pi / 2, o)) ** 2; long = x[:b].copy()
    while len(long) < 9 * SR: q = x[a:b]; long[-o:] = long[-o:] * np.sqrt(1 - w) + q[:o] * np.sqrt(w); long = np.concatenate([long, q[o:]])
    t = np.arange(int(T * SR)) / SR; ts, ns, vs = [np.array(q, float) for q in zip(*[(s, midi(n), w_) for s, n, w_ in line])]; i = np.clip(np.searchsorted(ts, t, 'right') - 1, 0, len(ns) - 1)
    m = ns[i]; k = int(.09 * SR); g = np.hanning(k); m = np.convolve(np.pad(m, (k // 2, k - k // 2 - 1), 'edge'), g / g.sum(), 'valid'); since = t - ts[i]
    shake = np.sin(2 * np.pi * 4.6 * t) * np.clip((since - .3) / .6, 0, 1); v_ = 2 ** ((m + .28 * shake - .7 * np.exp(-t / .06) - midi('D4')) / 12)
    return ends(np.interp(np.cumsum(v_), np.arange(len(long)), long) * np.interp(t, ts, vs) * (1 + .18 * shake), .012, .6) * v


# ---- the page they play from --------------------------------------------------------------------------
class Page:
    def __init__(s, seconds, loop): s.n = int(round(seconds * SR)); s.loop = loop; s.x = np.zeros(s.n); s.far = np.zeros(s.n)

    def put(s, at, x, far=.25):
        """`at` in seconds. In a circle what rings over the end sounds at the beginning"""
        i = int(round(at * SR)) + np.arange(len(x))
        if s.loop: i %= s.n
        else: x, i = x[i < s.n], i[i < s.n]
        np.add.at(s.x, i, x); np.add.at(s.far, i, x * far)

    def done(s, top, loud=None, room=1.5):
        """top: peak in dB. loud: RMS in dB; what would go over the top is bent, not cut"""
        m = int(room * SR); t = np.arange(m) / SR; ir = tone(np.random.default_rng(7).standard_normal(m) * np.exp(-t * 6.9 / room) * np.minimum(1, t / .015), 180, 4200); ir /= np.sqrt((ir ** 2).sum())
        size = s.n if s.loop else s.n + m; x = s.x + np.fft.irfft(np.fft.rfft(s.far, size) * np.fft.rfft(ir, size), size)[:s.n]
        if loud is None: return ends(x / abs(x).max(), .0005, .6) * 10 ** (top / 20)
        x *= 10 ** (loud / 20) / np.sqrt((x ** 2).mean()); u = 10 ** (top / 20); k = u * .6; return np.where(abs(x) > k, np.sign(x) * (k + (u - k) * np.tanh((abs(x) - k) / (u - k))), x)


# sixteen steps a bar: X loud, x half, o hardly. Every beat is struck by one of the big strokes: the blows land on them
PON = ['X.....x.X.....x.', 'X.....x.X...x.x.'] * 3 + ['X.....x.X.....x.', 'X.x.X.x.X.X.XXXX']
KAN = ['....X.......X...', '....X.......X..o'] * 3 + ['....X.......X...', '....X.......X...']
TA = ['o.xo..x.o.xo..x.', 'o.xo..x.o.xo.ox.'] * 3 + ['o.xo..x.o.xo..x.', 'o.xo.ox.o.ox.o.o']
# the biwa: what the plectrum sweeps on the first beat, and its bar in sixteenths, `step:note:loudness`
LOW = { 'G': 'G2 D3 G3', 'Ab': 'Ab2 Eb3 Ab3', 'C': 'C3 G3 C4', 'D': 'D3 G3 D4', 'Eb': 'Eb3 G3 Eb4' }
SONG = ['G|6:G3:.7 8:G2:.8 10:G3:.6 12:Ab3:.8 14:G3:.7', 'G|6:D3:.7 8:G2:.8 10:C4:.7 12:Ab3:.8 14:G3:.7',
        'Ab|6:Ab3:.7 8:Ab2:.8 10:C4:.7 12:Eb4:.85 14:C4:.7', 'G|4:D4:.8 6:C4:.7 8:Ab3:.8 10:G3:.7 12:D3:.8 13:D3:.5 14:D3:.65 15:D3:.8',
        'C|6:C4:.7 8:C3:.8 10:C4:.6 12:D4:.85 14:Eb4:.75', 'C|6:D4:.7 8:C3:.8 10:C4:.65 12:Ab3:.8 14:G3:.7',
        'D|6:D4:.75 8:D3:.8 10:Eb4:.75 12:D4:.8 14:C4:.7', 'G|4:G3:.8 6:G3:.6 8:G3:.7 9:G3:.5 10:G3:.7 11:G3:.6 12:G3:.8 13:G3:.7 14:G3:.9 15:G3:1',
        'G|6:G3:.7 8:G2:.8 10:D4:.75 12:Eb4:.85 14:D4:.7', 'G|6:C4:.7 8:G2:.8 10:Ab3:.7 12:G3:.8 14:D3:.7',
        'Eb|6:Eb4:.7 8:Eb3:.8 10:D4:.7 12:C4:.8 14:Ab3:.7', 'D|4:D4:.8 6:C4:.7 8:D3:.8 10:Ab3:.7 12:G3:.8 14:D3:.7',
        'Ab|6:Ab3:.7 8:Ab2:.8 10:C4:.7 12:Eb4:.85 14:D4:.75', 'C|6:C4:.7 8:C3:.8 10:Eb4:.75 12:D4:.8 14:C4:.7',
        'D|6:D4:.75 8:D3:.8 10:C4:.7 12:Ab3:.8 14:C4:.7', 'D|4:D4:.8 6:D4:.6 8:D3:.8 9:D3:.5 10:D3:.7 11:D3:.55 12:Ab3:.8 13:Ab3:.6 14:G3:.9 15:Ab3:.8']
LEVEL = { 'X': 1, 'x': .62, 'o': .34 }


def battle():
    b = 60 / BPM; p = Page(BEATS * b, True); late = lambda j: max(0, feel.normal() * .004) if j % 4 else 0
    for i in range(BEATS // 4):
        for bars, hand, v in ((PON, pon, .80), (KAN, kan, .52), (TA, ta, .30)):
            for j, c in enumerate(bars[i % 8]):
                if c in LEVEL: p.put((i * 4 + j / 4) * b + late(j), hand(LEVEL[c] * v * feel.uniform(.93, 1.05)), .2)
        low, rest = SONG[i].split('|'); p.put(i * 4 * b, sweep(LOW[low], .95), .22)
        for q in rest.split(): j, n, v = q.split(':'); p.put((i * 4 + int(j) / 4) * b + late(int(j)), biwa(n, .82 * float(v) * feel.uniform(.94, 1.04)), .25)
    return p.done(-1.0, -17.0)


def glory():
    """He dies for all to see: the string cries out, climbs, and falls"""
    p = Page(3.6, False); p.put(0, sweep('G2 D3 G3 D4', .55, .012), .4)
    p.put(0, bow([(0, 'G2', 1), (.35, 'G2', .55), (1.0, 'G2', .8), (1.9, 'G2', .9), (3.5, 'G2', 0)], 3.5, .55, 1.15, .35), .35); p.put(.01, bow([(0, 'D3', 1), (.35, 'D3', .5), (1.9, 'D3', .85), (3.4, 'D3', 0)], 3.4, .42, 1.1, .35), .35)
    p.put(0, bow([(0, 'D4', 1), (.34, 'Eb4', .8), (.68, 'Ab4', .9), (1.02, 'G4', 1), (1.9, 'G4', 1), (2.45, 'Eb4', .75), (2.75, 'D4', .6), (3.5, 'D4', 0)], 3.5, .95, 1.25), .5)
    p.put(.68, bow([(0, 'Ab5', .5), (.34, 'G5', 1), (1.2, 'G5', .9), (2.2, 'G5', 0)], 2.2, .42, 1.1), .55); return p.done(-1.5, None, 2.2)


def quiet():
    """He dies and nobody hears: one breath of the shakuhachi, and the night again"""
    p = Page(3.6, False); t = np.arange(int(.5 * SR)) / SR; gust = tone(feel.standard_normal(len(t)), 500, 3200) * np.exp(-t / .09) * (1 - np.exp(-t / .012)); p.put(0, peak(gust) * .30, .5)
    p.put(0, breath([(0, 'Ab4', .8), (.22, 'G4', 1), (1.15, 'G4', .9), (1.35, 'Ab4', .85), (1.6, 'Eb4', .8), (1.95, 'D4', .85), (2.6, 'D4', .6), (3.5, 'D4', 0)], 3.5, .9), .6)
    p.put(.05, breath([(0, 'G3', .6), (1.6, 'G3', .8), (1.95, 'D3', .8), (3.4, 'D3', 0)], 3.4, .5), .5); return p.done(-1.5, None, 2.6)


def write(name, x):
    w = wave.open(os.path.join(OUT, name + '.wav'), 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(x, -1, 1) * 32767).round().astype('<i2').tobytes()); w.close(); print(name, round(len(x) / SR, 3), 's')


if __name__ == '__main__':
    REC = recordings(sys.argv[1], ['biwa', 'shami', 'tom', 'taiko', 'flute'])
    write('battle', battle())
    write('shamisen', ends(peak(tone(start(REC['shami']), 180, 12000)) * .89, .001, .3))
    write('taikobeat', ends(peak(start(REC['taiko'])[:int(1.7 * SR)]) * .89, .001, .7))
    write('bowed', glory()); write('breath', quiet())
