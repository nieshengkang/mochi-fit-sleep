import hashlib
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
import wave

from .check_audio_source import inspect


class SourceTest(unittest.TestCase):
    def probe(self, samples, rate=22050, truncate=False, digest=None):
        with TemporaryDirectory() as folder:
            path = Path(folder) / "fixture.wav"
            with wave.open(str(path), "wb") as w:
                w.setparams((1, 2, rate, 0, "NONE", "NONE"))
                w.writeframes(samples)
            if truncate:
                path.write_bytes(path.read_bytes()[:-2])
            return inspect(path, digest or hashlib.sha256(path.read_bytes()).hexdigest())

    def test_preflight_does_not_approve_release(self):
        result = self.probe(b"\x01\x00\x00\x00" * 66150)
        self.assertFalse(result["license_verified"])
        self.assertFalse(result["device_verified"])

    def test_reject_invalid_source(self):
        data = b"\x01\x00\x00\x00" * 66150
        step = b"\x00\x00" * 44100 + b"\x01\x00" * 44100 + b"\x02\x00" * 44100
        for samples, kwargs in [(data, {"rate": 44100}), (data, {"digest": "0"*64}),
                                (data, {"truncate": True}), (data[:-4], {}), (step, {}),
                                (bytes(len(data)), {}), (b"\xff\x7f" + data[2:], {})]:
            with self.assertRaises(ValueError):
                self.probe(samples, **kwargs)
