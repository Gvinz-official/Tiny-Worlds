"""Turn raw AI-generated clips into the game's shipped audio.

Usage: python3 tools/audio/process_audio.py <source_dir>
<source_dir> holds sfx/, music/ and ambience/ with one .mp3 per id (the raw
ElevenLabs downloads). Output: assets/audio/<group>/<id>.ogg

- sfx: silence trimmed at both ends, short fade-out, peak-normalised so every
  effect sits at the same loudness.
- music / ambience: made seamless (the tail is cross-faded into the head) and
  normalised; the game loops them.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parents[2] / "assets" / "audio"
# Peak level per group, in dBFS. Effects sit under the music; ambience is a bed.
PEAK_DB = {"sfx": -6.0, "music": -3.0, "ambience": -9.0}
LOOP_XFADE = {"music": 4.0, "ambience": 3.0}
SILENCE_DB = -36.0
SFX_TAIL = 0.08


def decode(path: Path) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"],
        check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).copy()


def encode(x: np.ndarray, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-i", "-",
         "-c:a", "libvorbis", "-q:a", "5", str(path)],
        check=True, input=x.astype(np.float32).tobytes())


def normalise(x: np.ndarray, peak_db: float) -> np.ndarray:
    peak = float(np.max(np.abs(x))) or 1.0
    return x * (10 ** (peak_db / 20) / peak)


def trim_tail(x: np.ndarray) -> np.ndarray:
    """Cut silence at both ends (relative to the clip's own peak): no lag after a click."""
    level = np.max(np.abs(x), axis=1)
    threshold = 10 ** (SILENCE_DB / 20) * float(np.max(level))
    loud = np.nonzero(level > threshold)[0]
    if len(loud) == 0:
        return x
    start = max(0, loud[0] - int(0.005 * RATE))
    end = min(len(x), loud[-1] + int(SFX_TAIL * RATE))
    x = x[start:end].copy()
    fade = min(len(x), int(0.05 * RATE))
    x[-fade:] *= np.linspace(1.0, 0.0, fade)[:, None]
    return x


def make_loop(x: np.ndarray, seconds: float) -> np.ndarray:
    """y = x[o:], with its last o samples cross-faded into x[:o]: y wraps cleanly."""
    o = int(seconds * RATE)
    y = x[o:].copy()
    t = np.linspace(0.0, 1.0, o)[:, None]
    # Equal-power cross-fade keeps the loudness steady through the seam.
    y[-o:] = y[-o:] * np.cos(t * np.pi / 2) + x[:o] * np.sin(t * np.pi / 2)
    return y


def main() -> None:
    src = Path(sys.argv[1])
    for group in ("sfx", "music", "ambience"):
        for f in sorted((src / group).glob("*.mp3")):
            x = decode(f)
            if group == "sfx":
                x = trim_tail(x)
            else:
                x = make_loop(x, LOOP_XFADE[group])
            x = normalise(x, PEAK_DB[group])
            out = OUT / group / (f.stem + ".ogg")
            encode(x, out)
            print(f"{group}/{f.stem}: {len(x) / RATE:.2f} s")


if __name__ == "__main__":
    main()
