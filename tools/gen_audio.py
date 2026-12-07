#!/usr/bin/env python3
"""Stage 7 — generate all Mishwar Sudan sounds from scratch.

Every sound is synthesized here with numpy (sums of sines + shaped noise),
16-bit mono PCM WAV at 22050 Hz. No recordings, no downloads, no stock or
copyrighted audio. The recipe for each file is in its function docstring so
anyone can regenerate or retune it.

Output: <project>/audio/*.wav
  coin.wav         bright two-note ding (E6 -> B6) — FIXES4: much quieter
  fuel.wav         soft three-note chime (C5 -> E5 -> G5)
  click.wav        short sharp UI tick — FIXES4: instant attack, louder
  crash.wav        low thud (pitch-dropping sine + noise burst)
  gameover.wav     gentle 4-note ascending jingle
  lowfuel.wav      soft single blip (A5)

FIXES4: engine_loop.wav is NO LONGER generated here — the engine is now
four real CC BY 4.0 loops from vinish.dev, prepared by
tools/prepare_engine_loops.py (engine_{hilux,van,bus,lorry}.wav).
hoof.wav is no longer generated either — the donkey cart was deleted
2026-12-06, so nothing plays it. Both generator functions are kept
below for reference only.

Run from anywhere: python3 tools/gen_audio.py
"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")


def write_wav(name, samples):
    """samples: float array in [-1, 1]. Writes 16-bit mono PCM."""
    pcm = np.clip(samples, -1.0, 1.0)
    pcm = (pcm * 32767).astype(np.int16)
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"{name}: {len(pcm)} samples ({len(pcm) / SR:.2f} s, {os.path.getsize(path)} bytes)")


def sine(freq, t, phase=0.0):
    return np.sin(2.0 * np.pi * freq * t + phase)


def exp_decay(t, tau):
    return np.exp(-t / tau)


# ---------------------------------------------------------------- engine loop
def engine_loop():
    """2.0 s loop. Every frequency is an integer number of cycles in 2 s
    (multiples of 0.5 Hz) and the 11 Hz tremolo is 22 cycles, so the loop
    point is sample-perfect — no click when Godot loops it.
    55 Hz fundamental (a low putt-putt idle) + harmonics, gentle tremolo."""
    dur = 2.0
    t = np.arange(int(SR * dur)) / SR
    sig = (
        0.55 * sine(55, t)
        + 0.30 * sine(110, t)
        + 0.16 * sine(165, t)
        + 0.10 * sine(220, t)
        + 0.05 * sine(330, t)
    )
    tremolo = 0.82 + 0.18 * sine(11, t)  # 22 cycles in 2 s: seamless
    sig = sig * tremolo
    sig = sig / np.max(np.abs(sig)) * 0.55
    write_wav("engine_loop.wav", sig)


# ------------------------------------------------------------------- helpers
def note(freq, dur, tau=0.09, amp=0.6, harmonic=0.0):
    """One plucked-sine note: fast attack, exponential decay."""
    t = np.arange(int(SR * dur)) / SR
    env = np.minimum(t / 0.008, 1.0) * exp_decay(t, tau)
    sig = amp * sine(freq, t) * env
    if harmonic > 0.0:
        sig += harmonic * amp * sine(freq * 2.0, t) * env
    return sig


def concat(parts):
    return np.concatenate(parts) if parts else np.zeros(0)


# ------------------------------------------------------------------------ coin
def coin():
    """Bright ding: E6 (1318.5 Hz) for 0.12 s, then B6 (1975.5 Hz) ringing
    out to 0.30 s. Short, bright, pleasant.
    FIXES4: the user said the coin was FAR too loud. Amplitude cut from
    0.55 to 0.40, and the player in audio_manager.gd went from -6 dB to
    -20 dB — about -17 dB total (roughly 7x quieter)."""
    sig = concat([note(1318.5, 0.12, tau=0.10, amp=0.40, harmonic=0.25),
                  note(1975.5, 0.18, tau=0.11, amp=0.40, harmonic=0.20)])
    write_wav("coin.wav", sig)


# ------------------------------------------------------------------------ fuel
def fuel():
    """Soft chime: C5 -> E5 -> G5, 0.13 s each, total 0.40 s."""
    sig = concat([note(523.25, 0.13, tau=0.12, amp=0.5, harmonic=0.15),
                  note(659.25, 0.13, tau=0.12, amp=0.5, harmonic=0.15),
                  note(783.99, 0.14, tau=0.13, amp=0.5, harmonic=0.15)])
    write_wav("fuel.wav", sig)


# ----------------------------------------------------------------------- click
def click():
    """Short sharp UI tick: 0.06 s, 1500 Hz sine + 3000 Hz overtone with a
    1 ms attack (near-instant onset) plus a 4 ms filtered-noise tick at
    the very start so the tap reads as an immediate "tok", not a soft
    "thip". FIXES4: the old click had an 8 ms attack ramp, peak 0.33 and
    played at -10 dB — on a phone it was easy to miss, which read as
    "the click plays late". New peak ~0.6, player at -6 dB."""
    dur = 0.06
    n = int(SR * dur)
    t = np.arange(n) / SR
    env = np.minimum(t / 0.001, 1.0) * exp_decay(t, 0.020)
    sig = 0.55 * sine(1500.0, t) * env + 0.20 * sine(3000.0, t) * env
    rng = np.random.default_rng(3)
    tick = rng.standard_normal(n) * np.exp(-t / 0.004) * 0.30
    # crude low-pass on the tick so it is a "tok", not hiss
    kernel = np.ones(8) / 8.0
    tick = np.convolve(tick, kernel, mode="same")
    write_wav("click.wav", sig + tick)


# ----------------------------------------------------------------------- crash
def crash():
    """Low thud, 0.45 s: a sine sweeping 95 -> 48 Hz under an exponential
    decay, plus a short burst of low-passed noise for the impact body.
    No harsh high frequencies."""
    dur = 0.45
    n = int(SR * dur)
    t = np.arange(n) / SR
    freq = 95.0 + (48.0 - 95.0) * (t / dur)
    phase = 2.0 * np.pi * np.cumsum(freq) / SR
    body = np.sin(phase) * exp_decay(t, 0.13) * 0.8
    rng = np.random.default_rng(7)
    noise = rng.standard_normal(n)
    # crude low-pass: moving average over 24 samples
    kernel = np.ones(24) / 24.0
    noise = np.convolve(noise, kernel, mode="same")
    noise = noise / (np.max(np.abs(noise)) + 1e-9)
    noise = noise * exp_decay(t, 0.06) * 0.5
    write_wav("crash.wav", body + noise)


# -------------------------------------------------------------------- gameover
def gameover():
    """Gentle ascending jingle: C5 -> E5 -> G5 -> C6, 0.22 s each with a
    soft decay, total 0.95 s. Warm, not sad, not fanfare-loud."""
    sig = concat([note(523.25, 0.22, tau=0.16, amp=0.5, harmonic=0.2),
                  note(659.25, 0.22, tau=0.16, amp=0.5, harmonic=0.2),
                  note(783.99, 0.22, tau=0.16, amp=0.5, harmonic=0.2),
                  note(1046.5, 0.29, tau=0.20, amp=0.55, harmonic=0.2)])
    write_wav("gameover.wav", sig)


# --------------------------------------------------------------------- lowfuel
def lowfuel():
    """Soft warning blip: A5 (880 Hz), 0.14 s, gentle attack and decay."""
    sig = note(880.0, 0.14, tau=0.07, amp=0.45, harmonic=0.1)
    write_wav("lowfuel.wav", sig)


# ------------------------------------------------------------------------ hoof
def hoof():
    """Soft donkey hoof clip, 0.13 s: a 150 Hz thump with a fast decay plus
    a very short noise click at the very start (the hoof strike). The game
    alternates its pitch 0.95 / 1.05 so consecutive steps do not sound
    identical."""
    dur = 0.13
    n = int(SR * dur)
    t = np.arange(n) / SR
    thump = sine(150, t) * exp_decay(t, 0.035) * 0.7
    rng = np.random.default_rng(11)
    click_n = rng.standard_normal(n)
    click_n = click_n * exp_decay(t, 0.008) * 0.35
    write_wav("hoof.wav", thump + click_n)


def main():
    os.makedirs(OUT, exist_ok=True)
    # FIXES4: engine_loop() and hoof() are NOT run any more — the engine
    # loops are real CC BY 4.0 recordings (tools/prepare_engine_loops.py)
    # and the donkey cart (the only hoof user) was deleted 2026-12-06.
    coin()
    fuel()
    click()
    crash()
    gameover()
    lowfuel()
    total = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT)
                if f.endswith(".wav"))
    print(f"total audio: {total} bytes")


if __name__ == "__main__":
    main()
