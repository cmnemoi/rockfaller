# /// script
# dependencies = ["numpy", "opencv-python-headless"]
# ///
"""Draws one sheet per level with lava, fog or geysers, to check them by eye (levels.mechanics::reviewed).

A sheet shows each fog zone (pink) on the frame where it shows best, the most lava columns seen together
(green), and the start frame with its geysers (blue). Its first line gives the order the zones came in.
Writes .cache/levels/review/level-LLL.png. Run scan_mechanics.py first.

Usage: uv run review_mechanics.py [LEVEL...]
"""
import json
import subprocess
import sys
from pathlib import Path

import cv2
import numpy as np
from classify_cells import CELL_PITCH, FIRST_CELL_CENTER, GRID_COLUMNS
from mechanics import similarity, fog_cells, fog_zones, geysers, lava_columns, magma_count
from segment_video import FRAME_HEIGHT, FRAME_WIDTH

ROOT = Path(__file__).parents[2]
LEVELS_CACHE = ROOT / ".cache/levels"
VIDEOS = ROOT / ".cache/videos"
REVIEW = LEVELS_CACHE / "review"
SAMPLES_PER_SECOND = 2
PINK, GREEN, BLUE, WHITE = (255, 0, 255), (0, 255, 0), (255, 128, 0), (255, 255, 255)
SHOWN_AREA = (slice(100, 625), slice(330, 930))
TILES_PER_LINE = 4


def review(level: int) -> bool:
    """Writes the level's sheet; False when the level has no lava, fog or geyser."""
    start_file, samples_file, video, start_seconds = _attempt(level)
    samples = json.loads(samples_file.read_text())
    start = cv2.imread(str(start_file))
    zones = fog_zones(samples)
    lava = magma_count(samples)
    found = geysers(start)
    if not (zones or lava or found):
        return False
    masks = [fog_cells(sample) for sample in samples]
    tiles = []
    for z, zone in enumerate(zones):
        best = max(range(len(samples)), key=lambda index: similarity(masks[index], zone))
        tiles.append(_tile(_frame_at(video, start_seconds + best / SAMPLES_PER_SECOND), f"z{z} {len(zone)} cells", zone, PINK))
    if lava:
        counts = [len(lava_columns(sample)) for sample in samples]
        best = counts.index(max(counts))
        cells = {row * GRID_COLUMNS + column for column in lava_columns(samples[best]) for row in range(6, 10)}
        tiles.append(_tile(_frame_at(video, start_seconds + best / SAMPLES_PER_SECOND), f"lava {lava}", cells, GREEN))
    start_tile = start.copy()
    for row, is_left in found:
        x = 372 if is_left else 896
        y = int(FIRST_CELL_CENTER[1] + row * CELL_PITCH)
        cv2.rectangle(start_tile, (x - 22, y - 22), (x + 22, y + 22), BLUE, 3)
    tiles.append(_tile(start_tile, f"start, {len(found)} geysers", set(), BLUE))
    REVIEW.mkdir(exist_ok=True)
    cv2.imwrite(str(REVIEW / f"level-{level:03d}.png"), _sheet(level, tiles, _zone_order(masks, zones)))
    return True


def _attempt(level: int) -> tuple[Path, Path, Path, float]:
    for attempts_file in sorted(LEVELS_CACHE.glob("*/attempts.json")):
        for attempt in json.loads(attempts_file.read_text()):
            if attempt["level"] == level and attempt["won"]:
                name = f"level-{level:03d}-{attempt['start_seconds']:07.1f}"
                folder = attempts_file.parent
                video = next(VIDEOS.glob(f"{folder.name}-*.mp4"))
                return folder / f"{name}.png", folder / f"{name}-mechanics.json", video, attempt["start_seconds"]
    raise LookupError(f"no won attempt for level {level}")


def _zone_order(masks: list[frozenset[int]], zones: list[frozenset[int]]) -> str:
    """The zone each stable stretch of the video looks most like, one digit per change."""
    order = []
    for mask in masks:
        if len(mask) < 6 or not zones:
            continue
        z = max(range(len(zones)), key=lambda index: similarity(zones[index], mask))
        if similarity(zones[z], mask) >= 0.6 and (not order or order[-1] != z):
            order.append(z)
    return "".join(map(str, order))


def _frame_at(video: Path, seconds: float) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(seconds), "-i", str(video), "-frames:v", "1",
                          "-s", f"{FRAME_WIDTH}x{FRAME_HEIGHT}", "-f", "rawvideo", "-pix_fmt", "bgr24", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(FRAME_HEIGHT, FRAME_WIDTH, 3).copy()


def _tile(frame: np.ndarray, label: str, cells: set[int], colour: tuple[int, int, int]) -> np.ndarray:
    for index in cells:
        x = int(FIRST_CELL_CENTER[0] + (index % GRID_COLUMNS) * CELL_PITCH)
        y = int(FIRST_CELL_CENTER[1] + (index // GRID_COLUMNS) * CELL_PITCH)
        cv2.rectangle(frame, (x - 22, y - 22), (x + 22, y + 22), colour, 2)
    tile = cv2.resize(frame[SHOWN_AREA], None, fx=0.5, fy=0.5)
    cv2.putText(tile, label, (4, 18), cv2.FONT_HERSHEY_SIMPLEX, 0.55, WHITE, 2)
    return tile


def _sheet(level: int, tiles: list[np.ndarray], order: str) -> np.ndarray:
    blank = np.zeros_like(tiles[0])
    tiles = tiles + [blank] * (-len(tiles) % TILES_PER_LINE)
    lines = [np.hstack(tiles[index:index + TILES_PER_LINE]) for index in range(0, len(tiles), TILES_PER_LINE)]
    banner = np.zeros((26, lines[0].shape[1], 3), np.uint8)
    cv2.putText(banner, f"level {level}  zone order {order[:70]}", (4, 19), cv2.FONT_HERSHEY_SIMPLEX, 0.6, WHITE, 1)
    return np.vstack([banner, *lines])


if __name__ == "__main__":
    levels = [int(level) for level in sys.argv[1:]] or range(1, 181)
    print(" ".join(str(level) for level in levels if review(level)))
