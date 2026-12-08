"""Synthesize the original Japanese course text with the CC BY 3.0 Mei voice."""
from pathlib import Path
import json
import subprocess
import tempfile
import wave

import numpy as np
import pyopenjtalk

app = Path(__file__).resolve().parents[1]
data = json.loads((app / "assets/course.json").read_text())
destination = app / "assets/audio"
destination.mkdir(exist_ok=True)

clips = {name: entry["text"] for name, entry in data["phrases"].items()}
for entry in data["kana"]:
    name = entry["id"]
    clips[name] = entry["kata"] if entry["kata"] != "ヲ" else "オ"
    clips[name + "-hira"] = entry["word"]
    clips[name + "-kata"] = entry["loan"] if entry["loan"] != "ヲタク" else "オタク"

with tempfile.TemporaryDirectory() as temporary:
    temp = Path(temporary) / "speech.wav"
    for name, text in clips.items():
        samples, rate = pyopenjtalk.tts(text, speed=0.91, predict_nani=False)
        pcm = np.clip(samples, -32768, 32767).astype("<i2")
        if len(pcm) <= 1000 or np.max(np.abs(pcm.astype(np.int32))) < 100:
            raise ValueError(f"No audible speech for {name}")
        with wave.open(str(temp), "wb") as output:
            output.setparams((1, 2, rate, 0, "NONE", "not compressed"))
            output.writeframes(pcm.tobytes())
        subprocess.run(
            ["ffmpeg", "-loglevel", "error", "-y", "-i", str(temp), "-ar", "22050",
             "-b:a", "48k", str(destination / (name + ".mp3"))],
            check=True,
        )

print(f"Generated {len(clips)} audio files")
