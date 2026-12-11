#!/usr/bin/env python3
"""Build-31: synthesize the lorry's old-diesel sounds from scratch.

The user asked for the lorry idle (تقسيمة — the uneven putt-putt of an
old diesel standing still) and its moving sound, pointing at a TikTok
clip for character. Nothing was downloaded or copied: both loops are
original synthesis (numpy), modelled on how an old 4-cylinder diesel
actually sounds:

- Each cylinder firing is a short event: a low combustion thump
  (sine burst + harmonics), an exhaust "putt" (low-passed noise
  burst) and a brief metallic clatter (band-passed noise, valve /
  injector noise).
- تقسيمة character: the four cylinders do NOT fire evenly — one is
  weak and the timing is lumpy, plus a slow idle "hunt" (amplitude
  breathing). That unevenness is the whole point of the sound.
- A continuous rumble bed (firing-rate harmonics + amplitude-
  modulated exhaust noise) glues the firings together.
- Loops are seamless by construction: an integer number of firings
  (divisible by 4, so the cylinder pattern repeats) in exactly
  3.0 s, kernels summed into a circular buffer, noise beds filtered
  in the FFT domain (inherently periodic).

Idle: 560 rpm -> 18.67 firings/s -> 56 firings in 3.0 s.
Drive: 920 rpm -> 30.67 firings/s -> 92 firings in 3.0 s (the game
pitch-scales this loop up with throttle/speed, per-press rev kept).

Output: audio/lorry_idle.wav, audio/lorry_drive.wav
(22050 Hz mono 16-bit, like the other synthesized sounds).
Volume target: peak ~0.65/0.72, RMS near the old lorry loop
(-13.7 dBFS) so the balance with the other sounds is unchanged.
"""
import wave

import numpy as np

SR = 22050
DUR = 3.0
N = int(SR * DUR)
rng = np.random.default_rng(20261211)


def fft_filter(x, gain_fn):
    """Filter a periodic signal in the FFT domain (stays periodic)."""
    X = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1.0 / SR)
    return np.fft.irfft(X * gain_fn(freqs), len(x))


def lowpass_gain(fc, order=2):
    return lambda f: 1.0 / (1.0 + (f / fc) ** (2 * order)) ** 0.5


def bandpass_gain(fc, q=6.0):
    def g(f):
        f = np.maximum(f, 1.0)
        return 1.0 / np.sqrt(1.0 + q * q * (f / fc - fc / f) ** 2)
    return g


def firing_kernel(f0, tau_thump, tau_putt, clatter_level, roar_level):
    """One cylinder firing: thump + exhaust putt + metallic clatter."""
    t = np.arange(int(0.30 * SR)) / SR
    # Combustion thump: fundamental + harmonics, fast attack, exp decay.
    attack = 1.0 - np.exp(-t / 0.0025)
    thump = attack * np.exp(-t / tau_thump) * (
        np.sin(2 * np.pi * f0 * t)
        + 0.55 * np.sin(2 * np.pi * 2 * f0 * t + 0.4)
        + 0.28 * np.sin(2 * np.pi * 3 * f0 * t + 0.9)
        + 0.12 * np.sin(2 * np.pi * 5 * f0 * t + 1.7))
    # Exhaust putt: low-passed noise burst.
    noise = rng.standard_normal(len(t))
    # one-pole lowpass ~420 Hz
    a = 1.0 - np.exp(-2 * np.pi * 420 / SR)
    putt = np.empty_like(noise)
    acc = 0.0
    for i, v in enumerate(noise):
        acc += a * (v - acc)
        putt[i] = acc
    putt *= attack * np.exp(-t / tau_putt) * roar_level
    # Metallic clatter: short band-passed noise (valves/injectors).
    clat = np.zeros(len(t))
    for fc, lvl in [(1350, 1.0), (2250, 0.7), (3350, 0.45)]:
        # decaying sinusoid ring = cheap resonator
        clat += lvl * np.sin(2 * np.pi * fc * t + rng.uniform(0, 6.28)) \
            * np.exp(-t / 0.007)
    clat *= (0.6 + 0.4 * rng.standard_normal(len(t)).clip(-1, 1)) \
        * clatter_level * np.exp(-t / 0.012)
    return thump + putt + clat


def build_loop(rpm, cyl_amp, cyl_off, f0, tau_thump, tau_putt,
               clatter_level, roar_level, bed_level, hunt_depth):
    firings = int(round(rpm / 60.0 * 2.0 * DUR))  # 4-cyl 4-stroke
    assert firings % 4 == 0, firings
    rate = firings / DUR
    x = np.zeros(N)
    kernel = firing_kernel(f0, tau_thump, tau_putt, clatter_level, roar_level)
    klen = len(kernel)
    idx = np.arange(klen)
    for i in range(firings):
        cyl = i % 4
        pos = (i + cyl_off[cyl]) / rate * SR
        start = int(round(pos)) % N
        np.add.at(x, (start + idx) % N, kernel * cyl_amp[cyl])
    # Rumble bed: firing-rate harmonics (periodic: rate * DUR integer).
    t = np.arange(N) / SR
    bed = np.zeros(N)
    for h, amp in [(1, 0.50), (2, 0.85), (3, 0.55), (4, 0.38),
                   (5, 0.24), (6, 0.16), (8, 0.09), (10, 0.05)]:
        bed += amp * np.sin(2 * np.pi * rate * h * t + 0.7 * h)
    # Exhaust noise bed, amplitude-modulated at the firing rate.
    noise = fft_filter(rng.standard_normal(N), lowpass_gain(520))
    noise /= np.abs(noise).max()
    am = 0.55 + 0.45 * np.sin(2 * np.pi * rate * t - 1.2)
    bed += 0.9 * noise * am
    x += bed_level * bed
    # Idle hunt: slow amplitude breathing (2/3 Hz = periodic in 3 s).
    x *= 1.0 + hunt_depth * np.sin(2 * np.pi * (2.0 / 3.0) * t + 0.5)
    return x, rate


def write_wav(path, x, peak_target):
    x = x / np.abs(x).max() * peak_target
    # Seam check: the loop point must not click.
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


# تقسيمة idle: slow, lumpy, one weak cylinder, audible clatter.
idle, rate_i = build_loop(
    rpm=560,
    cyl_amp=[1.00, 0.80, 0.94, 0.66],
    cyl_off=[0.00, 0.07, -0.04, 0.11],
    f0=52.0, tau_thump=0.030, tau_putt=0.038,
    clatter_level=0.16, roar_level=0.85,
    bed_level=0.16, hunt_depth=0.06)
print(f"idle firing rate {rate_i:.2f} Hz")
write_wav("audio/lorry_idle.wav", idle, 0.65)

# Driving: faster, more even, stronger exhaust roar under load.
drive, rate_d = build_loop(
    rpm=920,
    cyl_amp=[1.00, 0.90, 0.97, 0.84],
    cyl_off=[0.00, 0.025, -0.015, 0.04],
    f0=68.0, tau_thump=0.024, tau_putt=0.030,
    clatter_level=0.11, roar_level=1.25,
    bed_level=0.22, hunt_depth=0.015)
print(f"drive firing rate {rate_d:.2f} Hz")
write_wav("audio/lorry_drive.wav", drive, 0.72)
