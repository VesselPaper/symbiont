"""井下声场的采样、声像和混响。只读取 audio_sources.json 登记的本地录音。"""
import functools
import math
import os
import subprocess
from fractions import Fraction
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

import audio_samples

SR = 44100
OUT = Path(os.environ.get("HOLLOWS_AUDIO_OUT", Path(__file__).resolve().parents[2] / "client/assets/audio"))
OUT.mkdir(parents=True, exist_ok=True)


def seconds(length):
    return np.arange(round(SR * length), dtype=np.float32) / SR


def db(level):
    return 10 ** (level / 20)


def rms(x):
    return np.sqrt(np.mean(x.astype(np.float64) ** 2))


def peak(x):
    return np.max(np.abs(x)) + 1e-8


def unit(x):
    return x / peak(x)


def band(x, lo=32, hi=17800, order=2):
    f = signal.butter(order, [lo, hi], fs=SR, btype='bandpass', output='sos')
    return signal.sosfilt(f, x, axis=0).astype(np.float32)


def envelope(x, attack=.0012, release=.015):
    y = np.copy(x)
    for length, buf in ((attack, y), (release, y[::-1])):
        n = min(len(y), int(length * SR))
        if n:
            gain = np.sin(np.arange(n, dtype=np.float32) / n * np.pi / 2) ** 2
            buf[:n] *= gain if y.ndim == 1 else gain[:, None]
    return y


@functools.lru_cache(maxsize=48)
def raw(key):
    key = key if key.startswith(('vsco_', 'meta_')) else 'meta_' + key
    path = next(Path(audio_samples.SAMPLE_DIR).glob(key + '.*'))
    pcm = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(path), '-ar', str(SR),
                                   '-ac', '1', '-f', 'f32le', '-'])
    return np.frombuffer(pcm, '<f4')


@functools.lru_cache(maxsize=220)
def take(key, speed=1., start=0., length=3., reverse=False):
    buf = raw(key)
    x = buf[round(SR * start):round(SR * (start+length*speed))]
    if not len(x):
        raise ValueError((key, speed, start, length))
    if speed != 1.:
        ratio = Fraction(1 / float(speed)).limit_denominator(560)
        x = signal.resample_poly(x, ratio.numerator, ratio.denominator)
    return unit(x[::-1] if reverse else x)


def note(key, midi, length, start=0., attack=.018, release=.25, cents=0.):
    freq = 440 * 2 ** ((midi - 69 + cents / 100) / 12)
    ratio = freq / audio_samples.base_freq(key)
    x = take(key, round(ratio, 5), start, min(length, 8.))
    if len(x) < length * SR * .92 and key.startswith(('vsco_contra', 'vsco_cello', 'vsco_violin')):
        # 长音缺尾时交叠录音中间的一段，不在换弓处硬拼。
        seam = round(SR * .18)
        loop = x[round(len(x)*.18):round(len(x)*.79)]
        while len(loop) > 2*seam and len(x) < length * SR:
            phase = np.linspace(0, np.pi/2, seam)
            join = x[-seam:]*np.cos(phase) + loop[:seam]*np.sin(phase)
            x = np.r_[x[:-seam], join, loop[seam:]].astype(np.float32)
        x = x[:round(length*SR)]
    return envelope(x, attack, release)


def colour(length, seed, lo, hi):
    x = np.random.default_rng(seed).standard_normal(round(length * SR), dtype=np.float32)
    return unit(band(x, lo, hi))


def skin(seconds_long, high, low, drop=.03, decay=.119):
    t = seconds(seconds_long)
    cycle = low*t + (high-low)*drop*(1-np.exp(-t/drop))
    return envelope(np.sin(2*np.pi*cycle) * np.exp(-t/decay), .0016, .017)


@functools.lru_cache(maxsize=24)
def room(near, channel):
    # 两侧先后抵达的石壁反射，尾音用独立的散射场。不同空间的衰减时长不同。
    rng = np.random.default_rng(3498+channel*31+int(near*10))
    t = seconds(near)
    x = colour(near, int(rng.integers(1, 10000)), 136, 5110, )
    env = np.exp(-t * (6.14/near)) * (1-np.exp(-t*19.))
    x *= env
    x = x / np.sqrt(np.sum(x*x)) * .76
    x[:round(.019*SR)] = 0.
    for i, dt in enumerate((.0193, .0281, .042, .074, .117, .159)):
        if dt >= near: break
        k = round(SR*(dt + rng.uniform(-.003, .003)))
        x[k] += (.36 if (i+channel)%2 else -.25) * .84**i
    return x


def fold(samples, length):
    y = samples[:length].copy()
    for start in range(length, len(samples), length):
        chunk = samples[start:start+length]
        y[:len(chunk)] += chunk
    return y


class Bus:
    def __init__(self, length, loop=False):
        self.length = length
        self.loop = loop
        self.n = round(length * SR)
        self.mix = np.zeros((self.n,2), dtype=np.float32)

    def add(self, at, mono, gain=1., pan=0.):
        start = int(at * SR)
        if self.loop:
            start %= self.n
        elif start >= self.n:
            return
        if start < 0:
            mono = mono[-start:]
            start = 0
        theta = (1+pan) * math.pi / 4
        for k, f in enumerate((math.cos(theta), math.sin(theta))):
            part = mono * (gain * f)
            first = min(len(part), self.n-start)
            self.mix[start:start+first,k] += part[:first]
            if self.loop and len(part) > first:
                tail = part[first:]
                self.mix[:min(len(tail), self.n),k] += fold(tail,self.n)

    def sample(self, key, at=0., gain=1., speed=1., start=0., length=None, pan=0., attack=.001, release=.021, reverse=False, filt=None):
        length = self.length-at if length is None else length
        x = take(key, speed, start, length, reverse)
        if filt:
            x = unit(band(x, *filt))
        self.add(at, envelope(x, attack, release), gain, pan)

    def bounce(self, name, level=-18., ceiling=.84, wet=.16, space=1.4, rate=32000, mono=False):
        x = band(self.mix, 30, 15500)
        if wet:
            mid = x.mean(axis=1)
            for c in range(2):
                late = signal.oaconvolve(mid, room(space,c))
                x[:,c] += wet*(fold(late,self.n) if self.loop else late[:self.n])
        if not self.loop:
            x = envelope(x, .0006, min(.15, self.length*.16))
        if mono:
            x = x.mean(axis=1)
        if rate != SR:
            # 周期信号在两端补上另一头的内容，使混响和滤波器尾音自然接上。
            x = signal.resample_poly(x,rate,SR,axis=0,padtype='wrap' if self.loop else 'constant')
        if self.loop:
            # 去掉滤波器刚进入稳定态前的亚毫秒台阶。
            n = round(rate*.012)
            x[:n] += np.linspace(1,0,n,dtype=np.float32)[:,None]*(x[-1]-x[0])
        x *= min(db(level) / (rms(x)+1e-8), ceiling*1.57/peak(x))
        x = ceiling*np.tanh(x/ceiling)
        if not np.isfinite(x).all() or rms(x) < .001:
            raise ValueError(name)
        wavfile.write(OUT/(name+'.wav'),rate,np.rint(x*32767).astype('<i2'))
        print(f"{name:25} {len(x)/rate:6.2f}s  peak {20*np.log10(peak(x)):6.2f}dB  rms {20*np.log10(rms(x)):6.2f}dB",flush=True)
