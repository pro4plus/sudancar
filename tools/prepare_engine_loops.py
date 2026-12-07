#!/usr/bin/env python3
"""FIXES4 — fetch + prepare the real engine loops for Mishwar Sudan.

Source: vinish.dev "Free Car Engine Sound Effects (Seamless Loops)"
  https://vinish.dev/free-sound-effects/car-engine-loops
  Files served from https://vinish-sounds.pages.dev/car-engine-loops/
License: CC BY 4.0 — free for personal AND commercial games, including
modification. The only condition is credit, recorded in
FIXES4_SOUNDS_NOTES.md and in scripts/audio_manager.gd:
  "Sound effects by vinish.dev (https://vinish.dev/free-sound-effects), CC BY 4.0"
No login, no account, direct download. The four files used:
  old_car_idle_loop.wav     -> engine_hilux.wav  (old Hilux family)
  engine_idle_loop.wav      -> engine_van.wav    (Hyundai + blue van)
  diesel_truck_idle_loop.wav-> engine_bus.wav    (Rosa bus, trimmed 3 s -> 2 s)
  diesel_truck_drive_loop.wav -> engine_lorry.wav (old lorry, under load)

Why NOT Freesound: its engine loops are CC0 too, but every download
needs a logged-in account, so they cannot be fetched reproducibly by
this script. Why NOT social media: no TikTok/Facebook/YouTube clip
found had a clear free license — credit alone is not permission, so
nothing was taken from social media at all.

Processing (all in numpy, stdlib wave only):
- stereo -> mono (channel mean), resample 48000 -> 11025 Hz.
  The loops carry 99.5%+ of their energy below 500 Hz and ~0% above
  4 kHz, so 11025 Hz (5.5 kHz Nyquist) is sonically transparent here
  and keeps each 2.0 s loop to 44,100 bytes.
- trim to exactly 2.0 s, choosing the start offset (1 ms steps) whose
  end meets its start, so the loop point stays sample-continuous —
  the sources are already seamless loops, and a naive crossfade
  splice would CREATE a step at the wrap instead of removing it.
- peak-normalize to 0.5 (Godot's volume_db does the final levelling).

Output: <project>/audio/engine_{hilux,van,bus,lorry}.wav
Run from anywhere: python3 tools/prepare_engine_loops.py
Requires: numpy, internet (one-time download of the 4 masters).
"""
import os
import urllib.request
import wave

import numpy as np

SR_OUT = 11025
DUR = 2.0
PEAK = 0.5
BASE = "https://vinish-sounds.pages.dev/car-engine-loops"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
TMP = "/tmp/mishwar-engines"

SOURCES = {
    "engine_hilux.wav": "old_car_idle_loop.wav",
    "engine_van.wav": "engine_idle_loop.wav",
    "engine_bus.wav": "diesel_truck_idle_loop.wav",
    "engine_lorry.wav": "diesel_truck_drive_loop.wav",
}


def fetch(name):
    os.makedirs(TMP, exist_ok=True)
    path = os.path.join(TMP, name)
    if not os.path.exists(path):
        print(f"downloading {BASE}/{name} ...")
        urllib.request.urlretrieve(f"{BASE}/{name}", path)
    return path


def load_mono(path):
    with wave.open(path, "rb") as w:
        n = w.getnframes()
        sr = w.getframerate()
        ch = w.getnchannels()
        raw = w.readframes(n)
    data = np.frombuffer(raw, dtype=np.int16).astype(np.float64) / 32768.0
    if ch == 2:
        data = data.reshape(-1, 2).mean(axis=1)
    return data, sr


def resample_linear(data, sr_in, sr_out):
    n_out = int(round(len(data) * sr_out / sr_in))
    x_old = np.arange(len(data))
    x_new = np.arange(n_out) * (sr_in / sr_out)
    return np.interp(x_new, x_old, data)


def make_loop(data, sr_out, dur=DUR):
    """Take a ~dur-second window whose END meets its START (the source
    files are already seamless loops, so the right window keeps that
    property). Search start offsets (1 ms steps) and window lengths
    (0.99-1.01x, 5-sample steps) for the smallest |last - first| step,
    then resample that window to exactly dur seconds (a <=1% tempo
    change — inaudible) and peak-normalize.
    NO crossfade splice: a naive tail-into-head blend forces the tail
    toward the sample 20 ms in, which CREATES a step at the wrap
    (measured 0.24-0.90 on the first attempt) instead of removing it."""
    n = int(sr_out * dur)
    step = max(1, int(0.001 * sr_out))
    best_err, best_start, best_len = float("inf"), 0, n
    for length in range(int(n * 0.99), min(int(n * 1.01), len(data)) + 1, 5):
        for start in range(0, max(1, len(data) - length + 1), step):
            err = abs(data[start + length - 1] - data[start])
            if err < best_err:
                best_err, best_start, best_len = err, start, length
    seg = data[best_start:best_start + best_len]
    seg = np.interp(np.linspace(0, best_len - 1, n), np.arange(best_len), seg)
    print(f"  window start={best_start / sr_out:.3f}s len={best_len / sr_out:.3f}s "
          f"seam step={best_err:.4f}")
    seg = seg / (np.max(np.abs(seg)) + 1e-9) * PEAK
    return seg


def write_wav(name, samples):
    pcm = np.clip(samples, -1.0, 1.0)
    pcm = (pcm * 32767).astype(np.int16)
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR_OUT)
        w.writeframes(pcm.tobytes())
    print(f"{name}: {len(pcm)} samples ({len(pcm) / SR_OUT:.2f} s, "
          f"{os.path.getsize(path)} bytes)")


def main():
    os.makedirs(OUT, exist_ok=True)
    total = 0
    for out_name, src_name in SOURCES.items():
        data, sr = load_mono(fetch(src_name))
        data = resample_linear(data, sr, SR_OUT)
        loop = make_loop(data, SR_OUT)
        write_wav(out_name, loop)
        total += os.path.getsize(os.path.join(OUT, out_name))
    print(f"engine loops total: {total} bytes")
    print("license: CC BY 4.0, vinish.dev — credit line in "
          "FIXES4_SOUNDS_NOTES.md / audio_manager.gd")


if __name__ == "__main__":
    main()
