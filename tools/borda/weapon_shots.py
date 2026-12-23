"""RETIRED: players preferred the synthesized set, see borda_gunfire.gd. Running build
overwrites the current sounds.

Builds Borda's gunshots (assets/audio/weapons/shots) from CC0 field recordings.

Source: The Free Firearm Sound Library (Still North Media), CC0, raw master tracks.
  https://opengameart.org/content/the-free-firearm-sound-library
  https://archive.org/details/the-free-firearm-sound-effects-library-by-still-north-media
Only the needed members are read out of the 3.3 GB remote zip with range requests.

  python -I weapon_shots.py fetch <raw folder>
  python -I weapon_shots.py build <raw folder> <game>/assets/audio/weapons/shots [gun ...]
  python -I weapon_shots.py check <game>/assets/audio/weapons/shots
Needs numpy, scipy and ffmpeg on PATH.
"""
import functools, io, os, subprocess, sys, time, urllib.request, zipfile, zlib
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from scipy.io import wavfile
from scipy.ndimage import uniform_filter1d
from scipy.signal import butter, iirpeak, lfilter, resample_poly, sosfilt, sosfiltfilt

ZIP = ("https://archive.org/download/the-free-firearm-sound-effects-library-by-still-north-media/"
       "Raw%20Master%20Tracks.zip")
RATE = 44100

# near: recordings in front of the muzzle, back: behind the shooter, far: down range.
# crack [highpass Hz, decay ms, level], body [low, high Hz, decay ms, level],
# tail [low, high Hz, start ms, decay ms, level],
# ring [[Hz, Q, level]...] excited by the body, mech [[seconds, clip, level, low, high Hz,
# length ms, speed]...], drive, rms = loudest 50 ms in dBFS, delay = fire interval.
GUNS = {
 "p12": dict(near=["X_39","X_41"], back="X_38", far="X_31", delay=.21, rms=-11,
   crack=[2600,4,1.0], body=[230,4200,17,1.0], tail=[350,3800,18,44,.18],
   ring=[[1120,9,.25]], mech=[[.061,"X_11",.5,1200,9000,45,1.12]], drive=1.5),
 "h7": dict(near=["A_42","A_41"], back="A_35", far="A_40", delay=.35, rms=-8.6,
   crack=[1500,7,1.0], body=[110,2700,27,1.2], tail=[120,1700,30,75,.24],
   ring=[[518,10,.35]], mech=[[.081,"A_11",.6,380,4200,75,.8]], drive=2.0),
 "p20": dict(near=["F_46","F_47"], back="F_44", far="F_42", delay=.145, rms=-10.6,
   crack=[3600,3.5,1.35], body=[420,5600,16,1.05], tail=[600,5200,12,34,.14],
   ring=[[2350,12,.4],[1460,10,.2]], mech=[[.042,"F_11",.55,2200,13000,30,1.25]], drive=1.5),
 "c12": dict(near=["R_32","R_34"], back="R_31", far="R_28", delay=.091, rms=-11.3,
   crack=[4600,3,1.6], body=[620,6500,14,1.0], tail=[900,7000,9,26,.14],
   ring=[[3150,14,.45],[870,8,.3]], mech=[[.024,"R_12",.8,2800,14000,26,1.3]], drive=1.7),
 "d30": dict(near=["V_25","V_27"], back="V_24", far="V_21", delay=.119, rms=-10.3,
   crack=[2100,4,.8], body=[170,2900,18,1.1], tail=[260,2600,15,44,.2],
   ring=[[455,9,.6],[1307,14,.3]], mech=[[.046,"A_11",.7,900,6500,38,1.18]], drive=1.7),
 "f2": dict(near=["N_28","N_30"], back="N_27", far="N_24", delay=.29, rms=-7.6,
   crack=[1100,9,.9], body=[80,1700,44,1.25], tail=[110,1500,30,62,.3],
   ring=[[165,5,.6],[540,8,.45]], mech=[], drive=2.2),
 "t6": dict(near=["O_19","O_21"], back="O_18", far="O_15", delay=.79, rms=-7.4,
   crack=[1300,10,1.1], body=[90,3400,36,1.25], tail=[130,2600,40,105,.3],
   ring=[[330,5,.3]], mech=[], drive=2.4,
   beats=[[.19,"O_13",.32,350,7000,70,1.],[.32,"O_4",.36,250,8000,95,1.],
          [.43,"H_4",.20,300,6000,75,.92],[.54,"O_5",.40,220,9000,110,1.]]),
 "y8": dict(near=["H_19","H_21"], back="H_18", far="K_16", delay=.325, rms=-7.4,
   crack=[1700,6,1.0], body=[115,2700,26,1.15], tail=[150,2000,28,60,.22],
   ring=[[820,7,.35]], mech=[[.114,"H_5",.95,230,3600,95,.72]], drive=2.3),
 "s32": dict(near=["G_31","G_25"], back="G_26", far="G_13", delay=.076, rms=-10.4,
   crack=[2300,3,.8], body=[300,2900,11,1.1], tail=[450,2800,8,26,.15],
   ring=[[597,8,.7]], mech=[[.025,"G_3",.85,700,6500,22,1.1],[.050,"G_3",.45,1100,8000,18,1.35]], drive=1.6),
 "k50": dict(near=["P_30","P_24"], back="P_25", far="P_12", delay=.07, rms=-10.4,
   crack=[3300,3,1.15], body=[240,4600,13,1.1], tail=[380,4200,7,22,.12],
   ring=[[1120,9,.5],[336,7,.4]], mech=[[.018,"P_1",.6,1500,9500,24,1.15]], drive=1.8),
 "v07": dict(near=["C_28","C_25"], back="C_39", far="C_17", delay=.105, rms=-8.8,
   crack=[1800,5,.95], body=[135,2600,24,1.2], tail=[240,2600,20,52,.27],
   ring=[[690,6,.45]], mech=[[.058,"C_13",.4,800,6000,30,.95]], drive=2.0),
 "o28": dict(near=["D_32","D_31"], back="D_27", far="D_25", delay=.11, rms=-9,
   crack=[2700,5,1.3], body=[190,4300,17,1.0], tail=[420,4600,16,42,.2],
   ring=[[1870,22,.8],[935,16,.45]], mech=[[.049,"D_12",.7,1500,11000,42,1.1]], drive=1.8),
 "b27": dict(near=["T_27","T_25"], back="T_24", far="T_17", delay=.072, rms=-9.8,
   crack=[4000,4,1.2], body=[150,3300,14,1.0], tail=[300,3500,9,24,.14],
   ring=[[835,10,.5],[2700,12,.35]], mech=[[.017,"Q_11",.5,1800,10000,14,1.2],[.034,"Q_11",.5,1500,9000,14,1.05],
     [.051,"Q_11",.4,1300,8000,16,.92]], drive=1.9),
 "m60": dict(near=["M_21","M_19"], back="M_20", far="M_23", delay=.102, rms=-7.8,
   crack=[1400,7,1.05], body=[95,2700,29,1.25], tail=[150,2200,22,52,.25],
   ring=[[410,6,.4]], mech=[[.033,"C_1",.45,900,6500,24,.8],[.066,"C_13",.55,600,5000,30,.72]], drive=2.4),
 "m96": dict(near=["E_25","E_22"], back="E_20", far="E_17", delay=.078, rms=-7.9,
   crack=[2100,4,1.15], body=[120,3000,20,1.1], tail=[200,2600,12,28,.17],
   ring=[[1010,8,.4],[196,6,.5]], mech=[[.028,"G_2",.85,300,3600,26,.75],[.047,"U_2",.6,1400,8000,18,.95]], drive=2.3),
 "r8": dict(near=["U_14","U_12"], back="U_13", far="U_16", delay=.32, rms=-9,
   crack=[3000,8,1.6], body=[190,3700,20,1.0], tail=[260,3000,34,72,.24],
   ring=[[607,8,.4]], mech=[[.092,"U_2",.65,700,7000,80,.9]], drive=1.8),
 "d10": dict(near=["W_29","W_27"], back="W_26", far="W_23", delay=.52, rms=-7.6,
   crack=[1250,10,1.2], body=[75,2300,42,1.25], tail=[110,1700,55,130,.36],
   ring=[[290,6,.35]], mech=[[.150,"U_4",.3,420,3800,80,.72]], drive=2.3),
 "l5": dict(near=["B_24","B_23"], back="B_17", far="B_21", delay=1.36, rms=-7,
   crack=[1500,13,1.35], body=[65,2700,50,1.25], tail=[80,1900,70,165,.42],
   ring=[[150,5,.35]], mech=[], drive=2.7,
   beats=[[.32,"B_1",.26,300,7500,80,1.],[.53,"B_3",.36,220,8000,110,.95],
          [.85,"B_5",.30,250,7500,100,.95],[1.02,"B_6",.38,200,7000,110,.92]]),
 "a24": dict(near=["X_43","T_29"], back="X_42", far="J_0", delay=.086, rms=-15.6, quiet=True,
   crack=[3000,4,.10], body=[170,1500,17,1.0], tail=[350,1900,8,16,.12],
   ring=[[480,5,.4]], mech=[[.004,"D_11",.35,1400,7500,20,1.],[.032,"D_12",.75,900,8500,30,1.05]], drive=1.2),
}

# The weight under every shot, kept from the first synthesized set because players
# found it fuller: body Hz, pitch fall, decay per second, noise tail level.
WEIGHT = {
 "d30": (203., 167., 39., .84),
 "f2": (115., 242., 21., 1.69),
 "m96": (83., 161., 18., 1.91),
 "c12": (231., 148., 51., .55),
 "y8": (96., 211., 17., 1.99),
 "o28": (122., 183., 28., 1.33),
 "p12": (194., 115., 32., .65),
 "k50": (202., 95., 39., .61),
 "s32": (159., 74., 44., .48),
 "v07": (139., 97., 24., 1.6),
 "d10": (91., 127., 14., 1.95),
 "a24": (178., 168., 53., .38),
 "m60": (104., 132., 19., 1.78),
 "r8": (156., 212., 26., 1.1),
 "h7": (116., 243., 19., 1.47),
 "p20": (226., 138., 47., .72),
 "t6": (82., 196., 13., 2.12),
 "l5": (72., 256., 11., 2.42),
 "b27": (172., 103., 32., 1.05),
}
LIGHT = ("p12", "p20", "c12", "s32")   # small calibres keep some snap
SPLIT = 300        # below this the weight layer leads, above it the recording
LONGER = 1.75      # decay of the recorded body against the first build
CRACK = 2.7        # the snap that keeps the added weight from sounding muffled
RING, MECH = .3, .55   # resonance and clicks read as a toy when they stand out


# ---- sources -----------------------------------------------------------------------------

def _range(start, count):
    for turn in range(6):
        try:
            head = {"User-Agent": "Mozilla/5.0", "Range": f"bytes={start}-{start + count - 1}"}
            return urllib.request.urlopen(urllib.request.Request(ZIP, headers=head), timeout=60)
        except OSError as error:
            last = error
            time.sleep(3)
    raise last

class _Remote(io.RawIOBase):
    def __init__(self):
        self.at, self.size = 0, int(_range(0, 1).headers["Content-Range"].split("/")[1])
    def readable(self): return True
    def seekable(self): return True
    def tell(self): return self.at
    def seek(self, to, whence=0):
        self.at = to + (0, self.at, self.size)[whence]
        return self.at
    def read(self, count=-1):
        if count < 0: count = self.size - self.at
        if not count: return b""
        data = _range(self.at, count).read()
        self.at += len(data)
        return data

def names():
    out = set()
    for gun in GUNS.values():
        out |= {*gun["near"], gun["back"], gun["far"]}
        out |= {hit[1] for hit in gun["mech"] + gun.get("beats", [])}
    return sorted(out)

def fetch(folder, cap=6_500_000):
    os.makedirs(folder, exist_ok=True)
    listing = {i.filename.rsplit("/", 1)[1][:-4]: i for i in zipfile.ZipFile(_Remote()).infolist()
               if i.filename.endswith(".wav") and "MACOSX" not in i.filename}
    def grab(name):
        path = f"{folder}/{name}.wav"
        if os.path.exists(path): return
        item = listing[name]
        size = min(item.compress_size, cap)   # the first shots of a take are enough
        data = _range(item.header_offset, size + 1500).read()
        skip = 30 + int.from_bytes(data[26:28], "little") + int.from_bytes(data[28:30], "little")
        data = data[skip:skip + size]
        if item.compress_type == 8: data = zlib.decompressobj(-15).decompress(data)
        with open(path, "wb") as out: out.write(data)
    with ThreadPoolExecutor(6) as pool: list(pool.map(grab, names()))

RAW = ""

@functools.lru_cache(None)
def load(name):
    done = subprocess.run(["ffmpeg", "-v", "quiet", "-i", f"{RAW}/{name}.wav", "-ar", str(RATE),
                           "-f", "f32le", "-"], capture_output=True).stdout
    return np.frombuffer(done[:len(done) // 8 * 8], np.float32).reshape(-1, 2).astype(float)

@functools.lru_cache(None)
def takes(name):
    """Every shot in a recording as one channel, starting 1 ms before its onset."""
    both = load(name)
    level = np.abs(both).max(1)
    high, found = np.nonzero(level > .35 * level.max())[0], []
    while len(high):
        at = high[0]
        if at + int(.6 * RATE) < len(both):
            # Channels are spaced microphones: one of them is taken, a sum would comb filter.
            for side in (0, 1):
                part = both[max(0, at - 200):at + int(.6 * RATE), side]
                first = np.nonzero(np.abs(part) > .12 * np.abs(part).max())[0][0]
                part = part[max(0, first - 30):]
                found.append(part / np.abs(part).max())
        high = high[high > at + int(.45 * RATE)]
    return found

def clip(name, low, high, length, speed, lead=.0):
    """A mechanical hit, trimmed around its loudest contact."""
    part = load(name).mean(1)
    part = band(part, low, high)
    at = int(np.abs(part).argmax())
    # Walk back to the start of that contact.
    edge = np.abs(part[max(0, at - 700):at + 1])
    at = max(0, at - 700) + int(np.nonzero(edge > .3 * edge.max())[0][0])
    start = max(0, at - int(lead * RATE))
    part = part[start:at + int(length / 1000 * RATE * speed * 1.4)]
    if speed != 1.: part = resample_poly(part, 100, round(100 * speed))
    before = int((at - start) / speed)
    t = np.arange(len(part)) - before
    shape = np.where(t < 0, np.clip(1 + t / max(1, before), 0, 1) ** 1.5, np.exp(-3.2 * np.maximum(t, 0) / (length / 1000 * RATE)))
    part = part * shape * np.minimum(1, (len(part) - np.arange(len(part))) / 60)
    return part / np.abs(part).max(), before


# ---- shaping -----------------------------------------------------------------------------

def band(x, low, high, order=2):
    if low: x = sosfilt(butter(order, low, "high", fs=RATE, output="sos"), x)
    if high and high < RATE * .48: x = sosfilt(butter(order, high, "low", fs=RATE, output="sos"), x)
    return x

def shaped(x, decay, count, attack=.0, amount=.85):
    """The recordings are bone dry, 20 dB down after 25 ms. The measured envelope is
    exchanged for a designed decay, the texture of the recording stays."""
    x = np.pad(x[:count], (0, max(0, count - len(x[:count]))))
    env = np.sqrt(np.maximum(0, uniform_filter1d(x * x, int(.005 * RATE), origin=-int(.001 * RATE)))) + 1e-5
    t = np.arange(count) / RATE
    want = np.exp(-t / (decay / 1000))
    if attack: want *= 1 - np.exp(-t / (attack / 1000))
    y = x * (want / (env / env.max())) ** amount
    y *= want ** (1 - amount)
    return y / (np.sqrt(np.mean(y[:int(.02 * RATE)] ** 2)) + 1e-9) * .3

def weight(name, n, rng, stretch=1.):
    """Falling body tone, a sub an octave lower that lasts longer and a soft rumble."""
    hz, fall, decay, rumble = WEIGHT[name]
    decay /= stretch
    hz *= 1 + .02 * rng.uniform(-1, 1)
    t = np.arange(n) / RATE
    x = .68 * np.sin(2 * np.pi * (hz * t + fall * (1 - np.exp(-54 * t)) / 54)) * np.exp(-decay * t)
    sub = max(46., hz * .5)
    x += .34 * np.sin(2 * np.pi * (sub * t + fall * .5 * (1 - np.exp(-40 * t)) / 40)) * np.exp(-decay * .62 * t)
    noise = band(rng.normal(size=n + 2000), 45, 330)[2000:]
    x += .5 * rumble * noise / noise.std() * .3 * np.exp(-decay * .39 * t)
    return band(x * (1 - np.exp(-t / .0007)), 0, SPLIT)

def low_share(x):
    power = np.abs(np.fft.rfft(x, 1 << 16)) ** 2
    hz = np.fft.rfftfreq(1 << 16, 1 / RATE)
    return power[hz < SPLIT].sum() / power.sum()

def grounded(x, name, rng, share, stretch=1.):
    """Exchanges the thin bottom of the recording for the weight layer until it holds
    the wanted part of the energy. Saturation afterwards ties both together."""
    top = band(x, SPLIT * .7, 0)
    boxy = band(top, 380, 1100)
    top = top - .3 * boxy
    low = weight(name, len(x), rng, stretch) + .3 * band(x, 0, SPLIT) / (np.abs(x).max() + 1e-9)
    low *= np.sqrt((top ** 2).sum() / (low ** 2).sum())
    gain = 1.
    for _ in range(12):
        gain *= np.sqrt(share / (1 - share) * (1 - low_share(top + gain * low)) / low_share(top + gain * low))
    return top + gain * low

def loudest(x, window=.05):
    size = min(len(x), int(window * RATE))
    power = np.convolve(x * x, np.ones(size) / size, "valid")
    return 10 * np.log10(power.max() + 1e-12)

def finish(x, rms, drive, peak=.86):
    """Saturation until the requested loudness fits under the peak."""
    # The bulk of the blast sets the level, single spikes above it are rounded off.
    x = x / np.percentile(np.abs(x[:int(.03 * RATE)]), 97)
    wide = resample_poly(x, 4, 1)   # oversampled, the added harmonics must not fold back
    for _ in range(40):
        y = resample_poly(np.tanh(wide * drive), 1, 4)[:len(x)]
        y = sosfilt(butter(2, 28, "high", fs=RATE, output="sos"), y)
        y *= peak / np.abs(y).max()
        if loudest(y) >= rms or drive > 11: break
        drive *= 1.08
    return y * min(1., 10 ** ((rms - loudest(y)) / 20))

def separate(x, delay):
    """Full level for one fire interval, then a gentle fade. A hard one cuts the weight off."""
    t = np.arange(len(x)) / RATE
    return x * 10 ** (-np.clip((t - .9 * delay) / delay, 0, 5) * 7 / 20)

def close(x, fade=.05):
    count = int(fade * RATE)
    x[-count:] *= np.cos(np.linspace(0, np.pi / 2, count)) ** 2
    x[:12] *= np.linspace(0, 1, 12)
    return x

def shot(name, take):
    g = GUNS[name]
    rng = np.random.default_rng([ord(c) for c in name] + [take])
    length = min(.95, max(.42, 3.2 * g["delay"])) if not g.get("beats") else g["beats"][-1][0] + .25
    n = int(length * RATE)
    t = np.arange(n) / RATE
    # Four takes: other rounds from both recordings and both microphones.
    pool = [s for key in g["near"] for s in takes(key)]
    source = pool[(take * 3 + take // 2) % len(pool)]
    second = pool[(take * 3 + 2) % len(pool)]
    behind = takes(g["back"])
    behind = behind[take % len(behind)]
    far = takes(g["far"])
    far = far[take % len(far)]
    wobble = lambda spread: 1 + spread * rng.uniform(-1, 1)

    hp, decay, level = g["crack"]
    crack = shaped(band(source, hp * wobble(.05), 17000), decay * 1.7 * wobble(.08), n, amount=.7) * level
    low, high, decay, level = g["body"]
    low, high = low * wobble(.04), high * wobble(.06)
    decay *= LONGER
    body = shaped(band(source, low, high), decay, n) * .62 + shaped(band(behind, low, high), decay * 1.15, n) * .38
    body += .25 * shaped(band(second, low, high * .7), decay * 1.3, n)
    for hz, q, gain in g["ring"]:
        b, a = iirpeak(hz * wobble(.008), q, fs=RATE)
        tone = lfilter(b, a, body)
        body = body + tone * gain * RING * np.sqrt(np.mean(body[:2000] ** 2) / (np.mean(tone[:2000] ** 2) + 1e-12))
    x = crack * CRACK + body * level
    low, high, begin, decay, level = g["tail"]
    decay *= 2.1
    tail = shaped(band(far, low, high), decay * wobble(.06), n, amount=.75)
    tail /= np.sqrt(np.mean(tail[:int(decay / 1000 * RATE)] ** 2)) / .3
    late = int(begin / 1000 * RATE)
    x[late:] += tail[:n - late] * np.minimum(1, np.arange(n - late) / (.006 * RATE)) * level
    top = np.abs(x).max()
    for at, key, level, low, high, size, speed in g["mech"]:
        hit, before = clip(key, low, high, size, speed * wobble(.015))
        i = int((at + rng.uniform(-.0012, .0012)) * RATE) - before
        hit = hit[:n - i]
        x[i:i + len(hit)] += hit * level * MECH * top * .42 * wobble(.12)
    x = grounded(x, name, rng, .55 if g.get("quiet") else .33 if name in LIGHT else .4)
    if g["delay"] < .15: x = separate(x, g["delay"])
    if g.get("quiet"): x = band(x, 0, 6200, 1)
    y = finish(x, g["rms"] + 1.2, g["drive"])
    for at, key, level, low, high, size, speed in g.get("beats", []):
        hit, before = clip(key, low, high, size, speed * wobble(.02), .05)
        i = int(at * RATE) - before
        hit = hit[:n - i]
        y[i:i + len(hit)] += hit * level * wobble(.08)
    y *= min(1., .88 / np.abs(y).max())
    return close(y)

def distant(name, take):
    """About 35 m away: recorded down range, high end lost to air, longer diffuse tail."""
    g = GUNS[name]
    rng = np.random.default_rng([ord(c) for c in name] + [90 + take])
    auto = g["delay"] < .15
    length = max(.5, 3.6 * g["delay"]) if auto else .72 if g["delay"] < .5 else .95
    n = int(length * RATE)
    t = np.arange(n) / RATE
    source = takes(g["far"])
    source = source[(take * 2 + take) % len(source)]
    near = takes(g["near"][take % len(g["near"])])[take]
    low, high, decay, _ = g["body"]
    high = min(high * 1.1, 3900)
    body = shaped(band(source, low * .9, high), decay * 1.45, n, 1.4) + .5 * shaped(band(near, low, high * .8), decay * 1.2, n, 1.4)
    for hz, q, gain in g["ring"]:
        if hz > 2400: continue
        b, a = iirpeak(hz, q, fs=RATE)
        tone = lfilter(b, a, body)
        body = body + .8 * gain * tone * np.sqrt(np.mean(body[:3000] ** 2) / (np.mean(tone[:3000] ** 2) + 1e-12))
    snap = shaped(band(source, g["crack"][0] * .7, 6500), g["crack"][1] * 1.6, n, .9) * g["crack"][2] * .45
    x = body + snap
    low, high, begin, fall, level = g["tail"]
    # Two uneven copies blur the tail without a repeating echo.
    tail = shaped(band(source, low * .8, high * .7), fall * 1.7, n, amount=.8)
    late = int(begin / 1000 * RATE)
    for shift, gain in ((late, 1.), (int(late * 1.73) + 211, .7)):
        x[shift:] += tail[:n - shift] * np.minimum(1, np.arange(n - shift) / (.012 * RATE)) * level * gain * 1.5
    x = grounded(x, name, rng, .55 if name in LIGHT or g.get("quiet") else .64, 1.35)
    if auto: x = separate(x, g["delay"] * 1.02)
    x = band(x, 0, 4300, 1)
    for at, key, level, low, high, size, speed in g.get("beats", []):
        hit, before = clip(key, low, min(high, 2600), size, speed, .04)
        i = int(at * RATE) - before
        hit = hit[:max(0, n - i)]
        x[i:i + len(hit)] += hit * level * .16 * np.abs(x).max()
    return close(finish(x, g["rms"] + .3, 1.3), .03)

def save(path, x):
    wavfile.write(path, RATE, np.round(x * 32767).astype(np.int16))

def build(raw, out, only):
    global RAW
    RAW = raw
    os.makedirs(out, exist_ok=True)
    for name in only or GUNS:
        for kind, clips in (("shot", [shot(name, i) for i in range(4)]), ("far", [distant(name, i) for i in range(2)])):
            level = min(map(loudest, clips))
            for i, x in enumerate(clips): save(f"{out}/{name}_{kind}_{i + 1}.wav", x * 10 ** ((level - loudest(x)) / 20))


# ---- checks ------------------------------------------------------------------------------

def features(x, span=.3):
    """Loudness-free log band energies over time: 24 bands, 12 uneven time slots."""
    x = np.pad(x, (0, max(0, int(span * RATE) - len(x))))[:int(span * RATE)]
    x = x / np.sqrt(np.mean(x * x))
    cuts = [int(c * RATE) for c in (0, .004, .01, .018, .028, .04, .055, .075, .1, .13, .17, .22, span)]
    edges = np.geomspace(60, 14000, 25)
    rows = []
    for a, b in zip(cuts, cuts[1:]):
        power = np.abs(np.fft.rfft(x[a:b] * np.hanning(b - a), 8192)) ** 2 / (b - a)
        hz = np.fft.rfftfreq(8192, 1 / RATE)
        rows.append([10 * np.log10(power[(hz >= lo) & (hz < hi)].mean() + 3e-3) for lo, hi in zip(edges, edges[1:])])
    return np.array(rows)

def read(path):
    rate, x = wavfile.read(path)
    assert rate == RATE and x.ndim == 1 and x.dtype == np.int16, path
    return x / 32768.

def check(out):
    data, total = {}, 0
    print("gun  kind  sec   peak  rms50 spread onset ms centroid  t20 ms  at next shot  after 2x delay")
    for kind, count in (("shot", 4), ("far", 2)):
        for name, g in GUNS.items():
            clips = [read(f"{out}/{name}_{kind}_{i + 1}.wav") for i in range(count)]
            total += sum(len(c) * 2 + 44 for c in clips)
            data[name, kind] = [features(c) for c in clips]
            rows = []
            for c in clips:
                env = np.sqrt(np.maximum(0, uniform_filter1d(c * c, int(.01 * RATE))))
                top = env.argmax()
                under = np.nonzero(env[top:] < env.max() * .1)[0]
                spectrum = np.abs(np.fft.rfft(c)) ** 2
                rest = c[int(2 * g["delay"] * RATE):]
                rows.append((20 * np.log10(np.abs(c).max()), loudest(c), np.nonzero(np.abs(c) > .1 * np.abs(c).max())[0][0] / RATE * 1000,
                    (spectrum * np.fft.rfftfreq(len(c), 1 / RATE)).sum() / spectrum.sum(), (under[0] if len(under) else len(env)) / RATE * 1000,
                    20 * np.log10(np.sqrt(np.maximum(0, uniform_filter1d(rest * rest, 441))).max() / env.max() + 1e-6) if len(rest) > 441 else -99,
                    20 * np.log10(env[min(len(env) - 1, int((g["delay"] - .004) * RATE))] / env.max() + 1e-6)))
            r = np.array(rows)
            print(f"{name:4s} {kind:4s} {len(clips[0]) / RATE:5.2f} {r[:, 0].max():6.1f} {r[:, 1].mean():6.1f} {np.ptp(r[:, 1]):5.2f} "
                  f"{r[:, 2].max():6.2f} {r[:, 3].mean():8.0f} {r[:, 4].mean():8.0f} {r[:, 6].max():9.1f} {r[:, 5].max():9.1f}")
    for kind in ("shot", "far"):
        gap = lambda a, b: float(np.sqrt(np.mean((a - b) ** 2)))
        inside = {n: max(gap(a, b) for a in data[n, kind] for b in data[n, kind]) for n in GUNS}
        least = {n: min(gap(a, b) for i, a in enumerate(data[n, kind]) for b in data[n, kind][i + 1:]) for n in GUNS}
        pairs = sorted((min(gap(a, b) for a in data[p, kind] for b in data[q, kind]), p, q)
                       for i, p in enumerate(GUNS) for q in list(GUNS)[i + 1:])
        hits = tries = 0
        for n in GUNS:
            for i, a in enumerate(data[n, kind]):
                near = min((gap(a, b), m) for m in GUNS for j, b in enumerate(data[m, kind]) if (m, j) != (n, i))
                tries, hits = tries + 1, hits + (near[1] == n)
        print(f"\n{kind}: own takes differ {min(least.values()):.1f}..{max(inside.values()):.1f} dB (mean of max {np.mean(list(inside.values())):.1f}), "
              f"different guns {pairs[0][0]:.1f}..{pairs[-1][0]:.1f} dB, median {pairs[len(pairs) // 2][0]:.1f}; nearest clip is the same gun {hits}/{tries}")
        print("  closest:", ", ".join(f"{p}-{q} {d:.1f}" for d, p, q in pairs[:10]))
    print(f"\n{total / 1e6:.2f} MB")

if __name__ == "__main__":
    mode = sys.argv[1]
    if mode == "fetch": fetch(sys.argv[2])
    elif mode == "build": build(sys.argv[2], sys.argv[3], sys.argv[4:])
    else: check(sys.argv[2])
