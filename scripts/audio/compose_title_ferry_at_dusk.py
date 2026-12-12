"""Title-theme audition 《晚渡》. Eighth-note pulses in 6/8; 0 is a rest."""

import json
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

from compose_title_sword_journey import RAW, ROOT, SR, sample


# A short rising call (A, D, E) hangs on E before falling back to B.
# The flute takes the answer, opens out to the high A, then hands the call back.
PHRASES = [
    [(69, 1), (74, .65), (76, 2.35), (74, 1), (71, 1)],
    [(69, 2.5), (0, .5), (66, 1), (69, 2)],
    [(71, 1.5), (74, .5), (73, 1), (69, 2), (0, 1)],
    [(66, 2), (64, 1), (62, 2), (0, 1)],
    [(0, .5), (69, .5), (74, 1), (76, 3), (74, 1)],
    [(71, 2), (69, 1), (66, 2.5), (0, .5)],
    [(67, 1.5), (69, .5), (71, 1), (74, 2), (73, 1)],
    [(69, 3.5), (0, 1.5), (74, 1)],
    [(76, 2), (78, 1), (81, 2.5), (0, .5)],
    [(78, 1.5), (76, .5), (74, 1), (71, 2.5), (0, .5)],
    [(74, 1), (76, 1), (78, 1), (76, 2), (74, 1)],
    [(73, 2.5), (69, .5), (71, 2), (0, 1)],
    [(69, 1), (74, .65), (76, 2.35), (74, 1), (71, 1)],
    [(69, 2.5), (66, .5), (64, 2), (0, 1)],
    [(67, 1), (69, 2), (66, 1.5), (64, .5), (62, 1)],
    [(62, 3), (0, 3)],
]
PULSE = [.405, .385, .38, .445, .365, .365, .355, .405,
         .34, .345, .35, .41, .39, .40, .43, .51]
BASS = [50, 47, 43, 50, 50, 47, 43, 45, 54, 47, 55, 45, 50, 47, 43, 50]
STRENGTH = [.89, .79, .72, .68, .77, .72, .83, .68,
            .92, .84, .93, .74, .80, .71, .66, .61]


def render(destination):
    strings = json.loads((RAW / "wuxia_original_trial_v2_20261009/sample_sources.json")
                         .read_text(encoding="utf8"))["records"]
    plucks = [r for r in strings if r["style"] == "pluck"]
    rolls = [r for r in strings if r["style"] == "tremolo"]
    flute_dir = RAW / "wuxia_original_samples_20261009/dizi"
    flutes = json.loads((flute_dir / "manifest.json").read_text(encoding="utf8"))["samples"]
    starts = .18 + np.r_[0, np.cumsum(np.array(PULSE) * 6)]
    mix = np.zeros((2, round((starts[-1] + 2.4) * SR)))

    def voice(bank, note, onset, duration, gain, pan, *, wind=False, rolled=False, slur=False):
        pitch_key = "root_midi" if wind else "estimated_midi_float"
        row = min(bank, key=lambda r: abs(r[pitch_key] - note))
        take = (sample(flute_dir / Path(row["preview_path"]).name, row["preview_sha256"])
                if wind else sample(ROOT / row["path"], row["sha256"]))
        t = np.arange(round(duration * SR)) / SR
        # Leave the actual wind attack on phrase openings. Joined notes enter the
        # held body, dipping slightly into pitch at the change of fingering.
        bend = (-.52 * np.exp(-t / .075) if wind and slur else 0.)
        if not wind and not rolled and duration > .7 and note >= 69:
            bend = .19 * np.exp(-((t - .31) / .16) ** 2)
        rate = 2 ** ((note - row[pitch_key] + bend) / 12.)
        positions = np.cumsum(np.broadcast_to(rate, t.shape)) - np.ravel(rate)[0]
        positions += (.26 if wind and slur else 0.) * SR
        source = np.arange(take.shape[1])
        body = np.stack([np.interp(positions, source, ch, right=0.) for ch in take])
        peak = np.max(abs(take))
        gain_curve = np.full(t.shape, gain / max(peak, .001))
        attack = (.17 if rolled else .055 if wind else .0025)
        release = (.40 if rolled else .17 if wind else .31)
        gain_curve *= np.sin(np.minimum(1, t / attack) * np.pi / 2) ** 2
        gain_curve *= np.sin(np.minimum(1, (duration - t) / release) * np.pi / 2) ** 2
        if wind:
            gain_curve *= .68 + .32 * np.sin(np.pi * t / duration)
        start = round(onset * SR)
        mix[:, start:start + len(t)] += body * gain_curve * np.array([[1 - pan], [1 + pan]])

    for bar, phrase in enumerate(PHRASES):
        assert sum(beats for _, beats in phrase) == 6
        pulse, start, strength, bass = PULSE[bar], starts[bar], STRENGTH[bar], BASS[bar]
        wind = 4 <= bar < 12
        pos = 0.
        linked = False
        for note, beats in phrase:
            if note:
                duration = beats * pulse + (.045 if wind else .63)
                voice(flutes if wind else plucks, note, start + pulse * pos, duration,
                      strength * (.30 if wind else .39), -.045 if wind else .12,
                      wind=wind, slur=linked)
            linked = bool(note) and beats <= 2
            pos += beats
        if bar in (1, 4, 6, 8, 9, 10, 12, 15):
            voice(rolls, bass, start + .07, pulse * (5.6 if bar in (8, 10) else 4),
                  .074 if bar < 8 else .094, -.19, rolled=True)
        if bar not in (0, 3, 15):
            voice(plucks, bass, start + .015, 1.45, .17, -.23)
        if wind:
            voice(plucks, bass + 7, start + 2.85 * pulse, 1.15, .12, .25)
        if bar in (3, 7, 11):
            for beat, note in [(4.30, bass + 12), (4.94, bass + 19), (5.4, bass + 24)]:
                voice(plucks, note, start + beat * pulse, .92, .115, .26)
        if bar in (13, 14):
            voice(flutes, 69 if bar == 13 else 67, start + .19, pulse * 4,
                  .105, -.17, wind=True)

    # A quiet stereo tail lets phrase endings share a space without blurring attacks.
    dry = mix.copy()
    room = signal.sosfilt(signal.butter(2, [180, 4800], fs=SR, btype="bandpass", output="sos"), dry)
    rng = np.random.default_rng(67)
    for channel in (0, 1):
        t = np.arange(round(1.65 * SR)) / SR
        tail = rng.standard_normal(len(t)) * np.exp(-t / .27)
        tail *= .14 / np.linalg.norm(tail)
        wet = signal.fftconvolve(room[channel], tail)
        delay = round(SR * (.031 if channel == 0 else .043))
        mix[channel, delay:] += wet[:mix.shape[1] - delay]
        mix[channel, delay:] += .09 * room[1 - channel, :-delay]
    mix = signal.sosfilt(signal.butter(2, 42, fs=SR, btype="highpass", output="sos"), mix)
    mix *= min(.78 / np.max(abs(mix)), .083 / np.sqrt(np.mean(mix ** 2)))
    destination.parent.mkdir(parents=True, exist_ok=True)
    wavfile.write(destination, SR, np.round(mix.T * 32767).astype("<i2"))


if __name__ == "__main__":
    render(ROOT / "reports/title_music_20261126/晚渡-首页主题试听.wav")
