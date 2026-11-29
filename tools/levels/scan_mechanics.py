# /// script
# dependencies = ["numpy", "opencv-python-headless"]
# ///
"""Samples the won attempt of each level, from start to victory, for the lava and the fog (mechanics.py).

Reads .cache/levels/*/attempts.json and .cache/videos, and writes next to each start frame
level-LLL-SSSSS.S-mechanics.json: one sample every half second. One process per video.
About 15 minutes on 9 cores for the 6.4 hours of the playthrough.

Usage: uv run scan_mechanics.py [VIDEO_NUMBER...]
"""
import json
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from mechanics import sample_of
from segment_video import FRAME_HEIGHT, FRAME_WIDTH

ROOT = Path(__file__).parents[2]
LEVELS_CACHE = ROOT / ".cache/levels"
VIDEOS = ROOT / ".cache/videos"
SAMPLES_PER_SECOND = 2


def scan_video(number: str) -> list[str]:
    video = next(VIDEOS.glob(f"{number}-*.mp4"))
    written = []
    for attempt in json.loads((LEVELS_CACHE / number / "attempts.json").read_text()):
        if not attempt["won"]:
            continue
        samples = [sample_of(frame) for frame in _frames(video, attempt["start_seconds"], attempt["end_seconds"])]
        output = LEVELS_CACHE / number / f"level-{attempt['level']:03d}-{attempt['start_seconds']:07.1f}-mechanics.json"
        output.write_text(json.dumps(samples))
        written.append(output.name)
    return written


def _frames(video: Path, start: float, end: float):
    decoder = subprocess.Popen(
        ["ffmpeg", "-v", "error", "-ss", str(start), "-to", str(end), "-i", str(video),
         "-vf", f"fps={SAMPLES_PER_SECOND}", "-s", f"{FRAME_WIDTH}x{FRAME_HEIGHT}", "-f", "rawvideo", "-pix_fmt", "bgr24", "-"],
        stdout=subprocess.PIPE,
    )
    frame_size = FRAME_WIDTH * FRAME_HEIGHT * 3
    while len(raw := decoder.stdout.read(frame_size)) == frame_size:
        yield np.frombuffer(raw, np.uint8).reshape(FRAME_HEIGHT, FRAME_WIDTH, 3)
    decoder.wait()


if __name__ == "__main__":
    numbers = sys.argv[1:] or sorted(folder.name for folder in LEVELS_CACHE.iterdir() if (folder / "attempts.json").exists())
    with ProcessPoolExecutor() as pool:
        for names in pool.map(scan_video, numbers):
            print("\n".join(names), flush=True)
