"""Render the one-shot defeat cue using the project's pinned đàn tranh samples."""

import json

import numpy as np
from scipy import signal
from scipy.io import wavfile

from compose_title_sword_journey import RAW, ROOT, SR, sample


NOTES = (
    # MIDI, onset, length, strength, pan
    (57, 0.16, 1.65, .45, -.13),
    (69, 0.24, 1.48, .66, .06),
    (65, 1.15, 1.44, .65, .13),
    (64, 2.22, 1.30, .53, .04),
    (50, 3.16, 2.58, .57, -.10),
    (62, 3.28, 2.30, .56, .08),
)


def render(destination):
    manifest = RAW / "wuxia_original_trial_v2_20261009/sample_sources.json"
    plucks = [row for row in json.loads(manifest.read_text(encoding="utf8"))["records"]
              if row["style"] == "pluck"]
    mix = np.zeros((round(6.1 * SR), 2))
    for note, onset, length, strength, pan in NOTES:
        row = min(plucks, key=lambda entry: abs(entry["estimated_midi_float"] - note))
        take = sample(ROOT / row["path"], row["sha256"]).mean(axis=0)
        rate = 2 ** ((note - row["estimated_midi_float"]) / 12)
        time = np.arange(round(length * SR)) / SR
        body = np.interp(time * SR * rate, np.arange(take.size), take, right=0.0)
        attack = np.minimum(time / .027, 1)
        release = np.minimum((length - time) / .52, 1)
        body *= attack * release * strength / np.max(np.abs(take))
        start = round(onset * SR)
        mix[start:start + body.size] += body[:, None] * np.array([1 - pan, 1 + pan])

    soft = signal.butter(2, [75, 4400], btype="bandpass", fs=SR, output="sos")
    mix = signal.sosfilt(soft, mix, axis=0)
    room = mix.copy()
    for delay, level in ((.043, .12), (.091, .074), (.156, .038)):
        shift = round(delay * SR)
        room[shift:] += level * mix[:-shift, ::-1]
    room *= (.36 / np.max(np.abs(room)))
    wavfile.write(destination, SR, np.rint(room * 32767).astype(np.int16))


if __name__ == "__main__":
    render(ROOT / "game/art/audio/bgm/result_defeat_zither_20261209.wav")
