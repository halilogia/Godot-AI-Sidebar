"""Builds the sounds of Borda's raid supports. Everything is synthesized.

python -I support_audio.py <Borda folder>
"""
import subprocess, sys, wave
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt

R = 44100
OUT = Path(sys.argv[1]) / "assets/audio/support"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(83)
TAU = 2 * np.pi


def t_of(sec): return np.arange(int(sec * R)) / R
def filt(x, kind, f, order=2): return sosfilt(butter(order, f, kind, fs=R, output="sos"), x)
def noise(n): return rng.normal(size=n) * .33


def store(name, x, peak):
    x = x / np.abs(x).max() * peak
    with wave.open(str(OUT / (name + ".wav")), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(R)
        f.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


# Drone: a small piston engine. Whole cycles fit the loop, noise is filtered as a ring.
sec = 3.
t = t_of(sec)
wobble = .35 * np.sin(TAU * t / sec * 2) + .2 * np.sin(TAU * t / sec * 5)
buzz = sum(np.sin(TAU * 92 * k * t + wobble * k + k * k) / k ** 1.05 for k in range(1, 15))
prop = sum(np.sin(TAU * 61 * k * t + wobble * k) / k for k in range(1, 9))
air = np.fft.rfft(noise(t.size)); f = np.fft.rfftfreq(t.size, 1 / R)
air = np.fft.irfft(air * np.exp(-((np.log(np.maximum(f, 1) / 900)) ** 2) / .7), t.size)
loop = buzz * (1 + .28 * np.sin(TAU * 30.6666667 * t)) + .8 * prop + 2.2 * air
loop = np.tanh(loop * .45)
store("drone", loop, .6)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(OUT / "drone.wav"), "-c:a", "libvorbis", "-q:a", "5", str(OUT / "drone.ogg")], check=True)
(OUT / "drone.wav").unlink()

# Siren: rotor siren that winds up, holds and lets go.
t = t_of(4.2)
pitch = 170 + 300 * (1 - np.exp(-t * 1.9)) - 210 * np.clip((t - 3.) / 1.2, 0, 1) ** 1.5
phase = TAU * np.cumsum(pitch) / R
horn = sum(np.sin(phase * k + .3 * k) * a for k, a in ((1, 1.), (2, .62), (3, .5), (4, .3), (5, .24), (6, .12), (8, .08)))
horn += .45 * sum(np.sin(phase * 1.2 * k) * a for k, a in ((1, 1.), (2, .5), (3, .35)))
horn = np.tanh(horn * .8) * np.clip(t / .18, 0, 1) * np.clip((4.2 - t) / 1., 0, 1)
echo = horn.copy()
for d, a in ((.11, .3), (.23, .2), (.37, .14)):
    n = int(d * R); echo[n:] += filt(horn, "lowpass", 1500)[:-n] * a
store("siren_1", filt(echo, "lowpass", 3800), .72)

# Jet: passes 1.6 s after the start, the pitch of the engine drops with it.
t = t_of(4.)
u = t - 1.6
near = 1 / (1 + (u * np.where(u < 0, 2.6, 1.25)) ** 2)
drop = 1.32 - .55 / (1 + np.exp(-u * 7))
roar = filt(noise(t.size), "lowpass", 420) * 2.6 + filt(noise(t.size), "bandpass", [420, 2400]) * near * 1.7 + filt(noise(t.size), "highpass", 2400) * near ** 2 * .55
whine = sum(np.sin(TAU * np.cumsum(f0 * drop) / R) * a for f0, a in ((1180, .12), (1767, .07), (2950, .04)))
crackle = filt(np.sign(noise(t.size)) * (np.abs(noise(t.size)) > .85), "lowpass", 1400) * np.clip(u * 3, 0, 1)
jet = (roar + whine * np.sqrt(near) + crackle * .5) * near ** 1.15 * np.clip((4. - t) / .6, 0, 1)
store("jet_1", np.tanh(jet * 1.5), .85)

# Falling bomb: a whistle that sinks, cut by the explosion.
t = t_of(.95)
pitch = 2100 - 1150 * (t / .95) ** 1.3
phase = TAU * np.cumsum(pitch * (1 + .004 * np.sin(TAU * 23 * t))) / R
fall = np.sin(phase) + .25 * np.sin(2.01 * phase) + filt(noise(t.size), "bandpass", [900, 3000]) * .7
store("whistle_1", fall * np.clip(t / .25, 0, 1) ** 1.4 * np.clip((.95 - t) / .03, 0, 1), .5)

# Radio cue when a support is ready, and the hit on the drone's thin skin.
t = t_of(.52)
def tone(f0, at, d): return np.sin(TAU * f0 * (t - at)) * np.where(t >= at, np.exp(-(t - at) * d), 0) * np.clip((t - at) / .004, 0, 1)
cue = tone(587.33, 0, 13) + tone(880, .1, 11) + tone(1174.66, .2, 9) + .3 * tone(2349.3, .2, 15)
squelch = filt(noise(t.size), "bandpass", [1200, 3200]) * (np.exp(-t * 40) + np.exp(-np.abs(t - .47) * 60)) * .8
store("ready_1", filt(cue, "bandpass", [380, 5200]) + squelch, .55)
for i in range(2):
    t = t_of(.22)
    ping = sum(np.sin(TAU * f0 * (1 + .03 * i) * t) * np.exp(-t * d) for f0, d in ((1730, 34), (2890, 46), (4410, 60)))
    store("clank_%d" % (i + 1), ping + filt(noise(t.size), "highpass", 1500) * np.exp(-t * 90) * 2., .6)
