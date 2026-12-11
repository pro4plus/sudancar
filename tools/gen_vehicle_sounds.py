#!/usr/bin/env python3
"""Build-32: original synthesized engine sounds, one character per vehicle.

The user rejected the build-31 sounds («اصوات السيارات لا تعجبني»)
and supplied the lorry's two sounds himself (copied into audio/ as
lorry_idle.wav / lorry_drive.wav with only a loop-point crossfade).
For the other eight vehicles he asked for "each car's suitable
sound" researched from car games — character only, NOTHING copied
from any game. Every loop here is original numpy synthesis modelled
on how each engine type actually sounds:

- أمجاد (bluevan): small petrol van — light, higher, buzzy.
- Hilux 81/82/83/80: old petrol pickups — growly, slightly uneven,
  each model a touch different (rpm / roughness / clatter).
- Hilux 2005: newer pickup — smoother, even, cleaner.
- كريز (hyundai): diesel van — knocky chug with injector clatter.
- روزا (rosa): bus diesel — deep rumble, heavy thump.

Each vehicle gets an idle loop (standing) and a drive loop (under
load); audio_manager crossfades by engine load and pitch-scales
with throttle/speed, per-press rev kept. Same construction as
tools/gen_lorry_sounds.py: integer firings in 3.0 s, circular
kernel sum, FFT-filtered noise beds — seamless by construction.
22050 Hz mono 16-bit, peak ~0.65 idle / 0.72 drive, RMS ~-14 dBFS
to match the user's lorry files and the existing balance.
"""
import wave

import numpy as np

SR = 22050
DUR = 3.0
N = int(SR * DUR)
rng = np.random.default_rng(20261232)


def fft_filter(x, gain_fn):
    X = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1.0 / SR)
    return np.fft.irfft(X * gain_fn(freqs), len(x))


def lowpass_gain(fc, order=2):
    return lambda f: 1.0 / (1.0 + (f / fc) ** (2 * order)) ** 0.5


def firing_kernel(f0, tau_thump, tau_putt, clatter_level, roar_level,
                  buzz_level, putt_fc):
    """One cylinder firing: thump + exhaust putt + clatter + petrol buzz."""
    t = np.arange(int(0.30 * SR)) / SR
    attack = 1.0 - np.exp(-t / 0.0025)
    thump = attack * np.exp(-t / tau_thump) * (
        np.sin(2 * np.pi * f0 * t)
        + 0.55 * np.sin(2 * np.pi * 2 * f0 * t + 0.4)
        + 0.28 * np.sin(2 * np.pi * 3 * f0 * t + 0.9)
        + 0.12 * np.sin(2 * np.pi * 5 * f0 * t + 1.7))
    # Petrol buzz: higher harmonics with a slower decay — the light
    # "sewing machine" layer small petrol engines have and diesels lack.
    buzz = attack * np.exp(-t / (tau_thump * 1.8)) * buzz_level * (
        0.5 * np.sin(2 * np.pi * 6 * f0 * t + 0.3)
        + 0.35 * np.sin(2 * np.pi * 8 * f0 * t + 1.1)
        + 0.22 * np.sin(2 * np.pi * 11 * f0 * t + 2.0)
        + 0.12 * np.sin(2 * np.pi * 14 * f0 * t + 0.6))
    noise = rng.standard_normal(len(t))
    a = 1.0 - np.exp(-2 * np.pi * putt_fc / SR)
    putt = np.empty_like(noise)
    acc = 0.0
    for i, v in enumerate(noise):
        acc += a * (v - acc)
        putt[i] = acc
    putt *= attack * np.exp(-t / tau_putt) * roar_level
    clat = np.zeros(len(t))
    for fc, lvl in [(1350, 1.0), (2250, 0.7), (3350, 0.45)]:
        clat += lvl * np.sin(2 * np.pi * fc * t + rng.uniform(0, 6.28)) \
            * np.exp(-t / 0.007)
    clat *= (0.6 + 0.4 * rng.standard_normal(len(t)).clip(-1, 1)) \
        * clatter_level * np.exp(-t / 0.012)
    return thump + buzz + putt + clat


def build_loop(rpm, cyl_amp, cyl_off, f0, tau_thump, tau_putt,
               clatter_level, roar_level, bed_level, hunt_depth,
               buzz_level=0.0, putt_fc=420.0, bed_fc=520.0):
    firings = int(round(rpm / 60.0 * 2.0 * DUR))  # 4-cyl 4-stroke
    firings = max(4, int(round(firings / 4.0)) * 4)
    rate = firings / DUR
    x = np.zeros(N)
    kernel = firing_kernel(f0, tau_thump, tau_putt, clatter_level,
                           roar_level, buzz_level, putt_fc)
    klen = len(kernel)
    idx = np.arange(klen)
    for i in range(firings):
        cyl = i % 4
        pos = (i + cyl_off[cyl]) / rate * SR
        start = int(round(pos)) % N
        np.add.at(x, (start + idx) % N, kernel * cyl_amp[cyl])
    t = np.arange(N) / SR
    bed = np.zeros(N)
    for h, amp in [(1, 0.50), (2, 0.85), (3, 0.55), (4, 0.38),
                   (5, 0.24), (6, 0.16), (8, 0.09), (10, 0.05)]:
        bed += amp * np.sin(2 * np.pi * rate * h * t + 0.7 * h)
    noise = fft_filter(rng.standard_normal(N), lowpass_gain(bed_fc))
    noise /= np.abs(noise).max()
    am = 0.55 + 0.45 * np.sin(2 * np.pi * rate * t - 1.2)
    bed += 0.9 * noise * am
    x += bed_level * bed
    x *= 1.0 + hunt_depth * np.sin(2 * np.pi * (2.0 / 3.0) * t + 0.5)
    return x, rate


def write_wav(path, x, peak_target):
    x = x / np.abs(x).max() * peak_target
    seam = abs(float(x[0]) - float(x[-1]))
    rms = float(np.sqrt((x ** 2).mean()))
    print(f"{path}: peak {np.abs(x).max():.3f} rms {rms:.3f} "
          f"({20 * np.log10(rms):.1f} dBFS) seam step {seam:.5f}")
    pcm = (x * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


# Per-vehicle character. idle/drive rpm, unevenness, thump depth,
# clatter (diesel knock), roar, bed weight, buzz (petrol), hunt.
VEHICLES = {
    # أمجاد: small petrol van — light, high, buzzy, even.
    "bluevan": dict(
        idle=dict(rpm=800, cyl_amp=[1.00, 0.94, 0.98, 0.92],
                  cyl_off=[0.00, 0.02, -0.01, 0.03], f0=78.0,
                  tau_thump=0.020, tau_putt=0.026, clatter_level=0.05,
                  roar_level=0.55, bed_level=0.10, hunt_depth=0.03,
                  buzz_level=0.55, putt_fc=700.0, bed_fc=800.0),
        drive=dict(rpm=1550, cyl_amp=[1.00, 0.96, 0.99, 0.95],
                   cyl_off=[0.00, 0.01, -0.005, 0.015], f0=98.0,
                   tau_thump=0.016, tau_putt=0.022, clatter_level=0.04,
                   roar_level=0.85, bed_level=0.14, hunt_depth=0.01,
                   buzz_level=0.75, putt_fc=850.0, bed_fc=950.0)),
    # Hilux 81: old petrol pickup — growly, a little uneven.
    "hilux": dict(
        idle=dict(rpm=650, cyl_amp=[1.00, 0.88, 0.96, 0.82],
                  cyl_off=[0.00, 0.04, -0.02, 0.06], f0=58.0,
                  tau_thump=0.027, tau_putt=0.034, clatter_level=0.10,
                  roar_level=0.80, bed_level=0.15, hunt_depth=0.05,
                  buzz_level=0.28, putt_fc=520.0, bed_fc=620.0),
        drive=dict(rpm=1220, cyl_amp=[1.00, 0.92, 0.98, 0.88],
                   cyl_off=[0.00, 0.02, -0.01, 0.03], f0=74.0,
                   tau_thump=0.021, tau_putt=0.028, clatter_level=0.08,
                   roar_level=1.15, bed_level=0.20, hunt_depth=0.015,
                   buzz_level=0.40, putt_fc=640.0, bed_fc=720.0)),
    # Hilux 80 slot (shows 82): rougher, lower idle.
    "hilux80": dict(
        idle=dict(rpm=620, cyl_amp=[1.00, 0.84, 0.94, 0.76],
                  cyl_off=[0.00, 0.05, -0.03, 0.08], f0=55.0,
                  tau_thump=0.029, tau_putt=0.036, clatter_level=0.12,
                  roar_level=0.85, bed_level=0.16, hunt_depth=0.06,
                  buzz_level=0.24, putt_fc=480.0, bed_fc=580.0),
        drive=dict(rpm=1180, cyl_amp=[1.00, 0.90, 0.97, 0.85],
                   cyl_off=[0.00, 0.025, -0.015, 0.04], f0=71.0,
                   tau_thump=0.022, tau_putt=0.029, clatter_level=0.10,
                   roar_level=1.20, bed_level=0.21, hunt_depth=0.02,
                   buzz_level=0.36, putt_fc=600.0, bed_fc=680.0)),
    # Hilux 82 slot (shows 83): a touch healthier than the 80.
    "hilux82": dict(
        idle=dict(rpm=665, cyl_amp=[1.00, 0.90, 0.97, 0.85],
                  cyl_off=[0.00, 0.035, -0.02, 0.05], f0=60.0,
                  tau_thump=0.026, tau_putt=0.033, clatter_level=0.09,
                  roar_level=0.78, bed_level=0.15, hunt_depth=0.045,
                  buzz_level=0.30, putt_fc=540.0, bed_fc=640.0),
        drive=dict(rpm=1240, cyl_amp=[1.00, 0.93, 0.98, 0.90],
                   cyl_off=[0.00, 0.018, -0.01, 0.028], f0=76.0,
                   tau_thump=0.020, tau_putt=0.027, clatter_level=0.07,
                   roar_level=1.12, bed_level=0.20, hunt_depth=0.015,
                   buzz_level=0.42, putt_fc=660.0, bed_fc=740.0)),
    # Hilux 83 slot (shows 80): oldest — most clatter, lumpiest.
    "hilux83": dict(
        idle=dict(rpm=600, cyl_amp=[1.00, 0.80, 0.92, 0.70],
                  cyl_off=[0.00, 0.06, -0.035, 0.10], f0=53.0,
                  tau_thump=0.030, tau_putt=0.038, clatter_level=0.15,
                  roar_level=0.88, bed_level=0.17, hunt_depth=0.07,
                  buzz_level=0.20, putt_fc=450.0, bed_fc=540.0),
        drive=dict(rpm=1150, cyl_amp=[1.00, 0.88, 0.96, 0.82],
                   cyl_off=[0.00, 0.03, -0.02, 0.05], f0=68.0,
                   tau_thump=0.023, tau_putt=0.030, clatter_level=0.12,
                   roar_level=1.22, bed_level=0.22, hunt_depth=0.025,
                   buzz_level=0.32, putt_fc=560.0, bed_fc=640.0)),
    # Hilux 2005: newer — smoother, even, cleaner.
    "hilux84": dict(
        idle=dict(rpm=720, cyl_amp=[1.00, 0.96, 0.99, 0.95],
                  cyl_off=[0.00, 0.015, -0.008, 0.02], f0=66.0,
                  tau_thump=0.023, tau_putt=0.030, clatter_level=0.05,
                  roar_level=0.68, bed_level=0.13, hunt_depth=0.02,
                  buzz_level=0.38, putt_fc=620.0, bed_fc=720.0),
        drive=dict(rpm=1380, cyl_amp=[1.00, 0.97, 0.99, 0.96],
                   cyl_off=[0.00, 0.008, -0.004, 0.012], f0=85.0,
                   tau_thump=0.018, tau_putt=0.025, clatter_level=0.04,
                   roar_level=1.00, bed_level=0.17, hunt_depth=0.008,
                   buzz_level=0.55, putt_fc=760.0, bed_fc=840.0)),
    # كريز: diesel van — knocky chug, injector clatter.
    "hyundai": dict(
        idle=dict(rpm=700, cyl_amp=[1.00, 0.86, 0.95, 0.79],
                  cyl_off=[0.00, 0.045, -0.025, 0.07], f0=54.0,
                  tau_thump=0.028, tau_putt=0.035, clatter_level=0.20,
                  roar_level=0.90, bed_level=0.16, hunt_depth=0.05,
                  buzz_level=0.06, putt_fc=460.0, bed_fc=560.0),
        drive=dict(rpm=1280, cyl_amp=[1.00, 0.91, 0.97, 0.87],
                   cyl_off=[0.00, 0.022, -0.012, 0.035], f0=70.0,
                   tau_thump=0.022, tau_putt=0.029, clatter_level=0.16,
                   roar_level=1.25, bed_level=0.21, hunt_depth=0.015,
                   buzz_level=0.10, putt_fc=580.0, bed_fc=660.0)),
    # روزا: bus diesel — deep rumble, heavy thump.
    "rosa": dict(
        idle=dict(rpm=550, cyl_amp=[1.00, 0.90, 0.96, 0.85],
                  cyl_off=[0.00, 0.03, -0.015, 0.05], f0=46.0,
                  tau_thump=0.034, tau_putt=0.042, clatter_level=0.11,
                  roar_level=0.95, bed_level=0.20, hunt_depth=0.04,
                  buzz_level=0.03, putt_fc=380.0, bed_fc=460.0),
        drive=dict(rpm=1020, cyl_amp=[1.00, 0.93, 0.98, 0.90],
                   cyl_off=[0.00, 0.015, -0.008, 0.025], f0=60.0,
                   tau_thump=0.027, tau_putt=0.034, clatter_level=0.09,
                   roar_level=1.30, bed_level=0.25, hunt_depth=0.01,
                   buzz_level=0.05, putt_fc=480.0, bed_fc=560.0)),
}

for vid, spec in VEHICLES.items():
    for kind, peak in [("idle", 0.65), ("drive", 0.72)]:
        x, rate = build_loop(**spec[kind])
        print(f"{vid} {kind}: firing rate {rate:.2f} Hz")
        write_wav(f"audio/{vid}_{kind}.wav", x, peak)
