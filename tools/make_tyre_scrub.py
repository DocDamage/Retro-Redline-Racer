"""Builds the soft tyre-scrub cues from the stock skid clip.

The stock brake squeal sits around 2.7 kHz with most of its energy above 3 kHz, which reads as
a piercing screech when it repeats through a race. These clips keep the skid's texture but
roll off everything above about 1.6 kHz, ease in and out, and come in two pitches so repeats
vary. Output: assets/race_sfx/RR_tyre_scrub_01.wav and _02.wav (48 kHz mono, 16-bit).

    python tools/make_tyre_scrub.py
"""
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets" / "race_sfx" / "DD_skid_short_01.wav"


def lowpass(a: np.ndarray, rate: int, cutoff: float, passes: int = 4) -> np.ndarray:
    alpha = 1.0 - np.exp(-2.0 * np.pi * cutoff / rate)
    for _ in range(passes):
        out = np.empty_like(a)
        y = 0.0
        for i, x in enumerate(a):
            y += alpha * (x - y)
            out[i] = y
        a = out
    return a


def main() -> None:
    with wave.open(str(SOURCE)) as w:
        rate = w.getframerate()
        data = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64)
        if w.getnchannels() > 1:
            data = data.reshape(-1, w.getnchannels()).mean(axis=1)
    for index, (stretch, cutoff) in enumerate([(1.18, 1600.0), (1.32, 1350.0)], start=1):
        # Slow the clip down (lower pitch) by resampling.
        positions = np.arange(0, len(data) - 1, 1.0 / stretch)
        clip = np.interp(positions, np.arange(len(data)), data)
        clip = lowpass(clip, rate, cutoff)
        fade_in = int(rate * 0.04)
        fade_out = int(rate * 0.18)
        clip[:fade_in] *= np.linspace(0.0, 1.0, fade_in)
        clip[-fade_out:] *= np.linspace(1.0, 0.0, fade_out) ** 2
        clip *= 0.5 * 32767.0 / max(1.0, np.abs(clip).max())
        target = ROOT / "assets" / "race_sfx" / f"RR_tyre_scrub_{index:02d}.wav"
        with wave.open(str(target), "wb") as out:
            out.setnchannels(1)
            out.setsampwidth(2)
            out.setframerate(rate)
            out.writeframes(clip.astype(np.int16).tobytes())
        print("wrote", target.relative_to(ROOT))


if __name__ == "__main__":
    main()
