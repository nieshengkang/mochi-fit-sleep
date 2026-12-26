"""Offline preflight for a proposed mono PCM loop. Does not install or approve assets."""
import argparse
import array
import hashlib
import json
from pathlib import Path
import sys
import wave


def inspect(path: Path, expected_sha256: str) -> dict:
    with path.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != expected_sha256.lower():
            raise ValueError("Source does not match the supplied digest")
        stream.seek(0)
        with wave.open(stream) as audio:
            if (audio.getnchannels(), audio.getsampwidth(), audio.getframerate()) != (1, 2, 22050):
                raise ValueError("Expected mono 16-bit PCM at 22050 Hz")
            n = audio.getnframes()
            if n != 6 * 22050:
                raise ValueError("Current native test loop requires exactly six seconds")
            pcm = array.array("h", audio.readframes(n))
    if sys.byteorder != "little":
        pcm.byteswap()
    if len(pcm) != n:
        raise ValueError("Truncated source")
    if min(pcm) <= -32768 or max(pcm) >= 32767 or min(pcm) == max(pcm):
        raise ValueError("Clipped, silent or constant source")
    # Compare the seam with normal adjacent sample changes, not a loudness target.
    peak_step = max(abs(a - b) for a, b in zip(pcm, pcm[1:]))
    seam = abs(pcm[0] - pcm[-1])
    if seam > peak_step:
        raise ValueError("Loop boundary exceeds the largest internal sample change")
    return {"frames": n, "seam": seam, "max_step": peak_step, "license_verified": False,
            "device_verified": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("wav", type=Path)
    parser.add_argument("--sha256", required=True)
    args = parser.parse_args()
    print(json.dumps(inspect(args.wav, args.sha256)))
