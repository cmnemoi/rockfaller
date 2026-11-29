# /// script
# dependencies = ["numpy", "opencv-python-headless"]
# ///
"""Finds the mechanics the start frame alone cannot tell: lava, fog and geysers (docs/specs/levels/15-mechanics.md).

Lava and fog show up during the game, so they are read on samples of the whole won attempt,
taken by scan_mechanics.py. A sample keeps, per cell, its share of orange pixels and its sharpness,
and per column, the share of bright lava pixels in the 4 bottom rows.
Geysers rest on the screen edges from the start: they are read on the start frame.
"""
from collections import Counter
from pathlib import Path

import cv2
import numpy as np
from classify_cells import CELL_PITCH, FIRST_CELL_CENTER, GRID_COLUMNS, GRID_ROWS

CELL_HALF_SIDE = 20
# The fog's clouds and the lava are orange (hue 8 to 10); the lava is brighter. Gold cells are yellower (21, level 51).
ORANGE_HUES = (4, 16)
LAVA_HUES = (5, 25)
# Fogged cells are blurred: their Laplacian variance stays under 600, against 750 or more for a sharp rock
# (measured on level 96). Red rocks are orange too, but sharp.
MIN_FOG_ORANGE_SHARE = 0.1
MAX_FOG_SHARPNESS = 600
# Screens over the dimmed grid (a treasure found, the victory) blur every cell: the cells outside the orange
# lose 4 fifths of their usual sharpness (150 against 600 to 800). Holes and gold are flat too, so the usual
# sharpness is the attempt's own (300 in level 108).
MIN_SHARPNESS_WHILE_PLAYING = 0.4
# Magma.nextStep raises the lava over the 4 bottom rows of its column (gcY = 4).
LAVA_ROWS = range(GRID_ROWS - 4, GRID_ROWS)
LAVA_STRIP_HALF_WIDTH = 6
# The lava's bright core fills 0.8 of its strip; a fogged column reaches 0.7 at most.
MIN_LAVA_SHARE = 0.6
# Up to 3 lava columns were seen side by side (level 180); a wider orange run is fog.
MAX_LAVA_RUN = 3
# Explosions, combos and the cursor last under 1.5 s: a state counts when it holds for 3 samples at 2 per second.
STABLE_SAMPLES = 3
# A zone smaller than this is a flash, not fog (the smallest real zone covers 7 cells, level 118).
MIN_FOG_ZONE_CELLS = 6
# The cells under a zone vary a little from frame to frame: frames this alike show the same zone.
SAME_ZONE_SIMILARITY = 0.6
GEYSER = cv2.imread(str(Path(__file__).parent / "refs/geyser.png"))
# The resting geyser, cut from level 151, matches at 0.76 or more on levels 151 to 180, and nowhere before.
MIN_GEYSER_MATCH = 0.7
LEFT_EDGE, RIGHT_EDGE = (338, 410), (870, 922)
GEYSER_SEARCH_HALF_HEIGHT = 32


def sample_of(frame: np.ndarray) -> dict:
    hsv = cv2.cvtColor(frame, cv2.COLOR_BGR2HSV)
    hue, saturation, value = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    orange = (hue >= ORANGE_HUES[0]) & (hue <= ORANGE_HUES[1]) & (saturation > 150) & (value > 150)
    bright_lava = (hue >= LAVA_HUES[0]) & (hue <= LAVA_HUES[1]) & (saturation > 170) & (value > 230)
    laplacian = cv2.Laplacian(cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY), cv2.CV_32F)
    cells = []
    for row in range(GRID_ROWS):
        for column in range(GRID_COLUMNS):
            x, y = _centre(column, row)
            window = (slice(y - CELL_HALF_SIDE, y + CELL_HALF_SIDE), slice(x - CELL_HALF_SIDE, x + CELL_HALF_SIDE))
            cells.append([round(float(orange[window].mean()), 2), int(laplacian[window].var())])
    top, bottom = _centre(0, LAVA_ROWS[0])[1] - CELL_HALF_SIDE, _centre(0, LAVA_ROWS[-1])[1] + CELL_HALF_SIDE
    lava = []
    for column in range(GRID_COLUMNS):
        x = _centre(column, 0)[0]
        lava.append(round(float(bright_lava[top:bottom, x - LAVA_STRIP_HALF_WIDTH:x + LAVA_STRIP_HALF_WIDTH].mean()), 2))
    return {"cells": cells, "lava": lava}


def lava_columns(sample: dict) -> frozenset[int]:
    """Bright orange over the 4 bottom rows of a column, and nothing above: the fog has no such shape."""
    orange = _soft_orange_cells(sample)
    columns = set()
    column = 0
    while column < GRID_COLUMNS:
        end = column
        while end < GRID_COLUMNS and all(_index(row, end) in orange for row in LAVA_ROWS):
            end += 1
        run = range(column, end)
        if run and len(run) <= MAX_LAVA_RUN and all(_is_lava_column(sample, orange, index) for index in run):
            columns.update(run)
        column = max(end, column + 1)
    return frozenset(columns)


def fog_cells(sample: dict) -> frozenset[int]:
    lava = lava_columns(sample)
    return frozenset(index for index in _soft_orange_cells(sample)
                     if not (index % GRID_COLUMNS in lava and index // GRID_COLUMNS >= LAVA_ROWS[0] - 1))


def magma_count(samples: list[dict]) -> int:
    """@spec levels.mechanics::magma-count"""
    counts = [len(lava_columns(sample)) for sample in _while_playing(samples)]
    return max((count for count, _ in _stable_runs(counts)), default=0)


def fog_zones(samples: list[dict]) -> list[frozenset[int]]:
    """@spec levels.mechanics::fog-phases: the zones in the game's cycle, from the one shown at the start."""
    masks = [fog_cells(sample) for sample in _while_playing(samples)]
    clusters: list[tuple[frozenset[int], list[int]]] = []
    for mask, members in _stable_runs(masks):
        if len(mask) < MIN_FOG_ZONE_CELLS:
            continue
        same = [index for index, (first, _) in enumerate(clusters) if similarity(first, mask) >= SAME_ZONE_SIMILARITY]
        if not same:
            clusters.append((mask, []))
            same = [len(clusters) - 1]
        clusters[same[0]][1].extend(members)
    cycle = _cycle(_zones_shown([first for first, _ in clusters], masks))
    presence = [_presence([masks[member] for member in clusters[index][1]]) for index in cycle]
    return [_cells_most_present_in(presence, place) for place in range(len(cycle))]


def _zones_shown(zones: list[frozenset[int]], masks: list[frozenset[int]]) -> list[int]:
    """The zone each sample looks like, once per change: fades between zones look like neither."""
    shown = []
    for mask in masks:
        alike = [index for index, zone in enumerate(zones) if similarity(zone, mask) >= SAME_ZONE_SIMILARITY]
        if alike and (not shown or shown[-1] != alike[0]):
            shown.append(alike[0])
    return shown


def _cycle(shown: list[int]) -> list[int]:
    """The zones in turn from the first one, each followed by the zone that most often came next.
    A zone shown out of turn, or once outside the cycle, is left out."""
    if not shown:
        return []
    next_zones = Counter(zip(shown, shown[1:]))
    cycle = [shown[0]]
    while True:
        following = [(count, zone) for (previous, zone), count in next_zones.items() if previous == cycle[-1]]
        if not following:
            return cycle
        _, zone = max(following)
        if zone in cycle:
            return cycle
        cycle.append(zone)


def _presence(masks: list[frozenset[int]]) -> dict[int, float]:
    """The share of the zone's samples where each cell is fogged."""
    counts = Counter(cell for mask in masks for cell in mask)
    return {cell: count / len(masks) for cell, count in counts.items()}


def _cells_most_present_in(presence: list[dict[int, float]], place: int) -> frozenset[int]:
    """Cells fogged in half the zone's samples, unless another zone shows them more:
    clouds take about 3 s to fade from the previous zone (FX.CLOUD_PATTERN)."""
    return frozenset(cell for cell, share in presence[place].items()
                     if share >= 0.5 and all(share >= other.get(cell, 0) for other in presence))


def geysers(start: np.ndarray) -> list[tuple[int, bool]]:
    """@spec levels.mechanics::geysers: (row, is on the left side), top to bottom."""
    found = []
    for row in range(GRID_ROWS):
        y = _centre(0, row)[1]
        for is_left, (left, right), template in ((True, LEFT_EDGE, GEYSER), (False, RIGHT_EDGE, cv2.flip(GEYSER, 1))):
            window = start[y - GEYSER_SEARCH_HALF_HEIGHT:y + GEYSER_SEARCH_HALF_HEIGHT, left:right]
            if cv2.matchTemplate(window, template, cv2.TM_CCOEFF_NORMED).max() >= MIN_GEYSER_MATCH:
                found.append((row, is_left))
    return found


def game_mechanics(samples: list[dict], start: np.ndarray) -> list[list]:
    """TypeGP values, written as levels.json encodes enums."""
    mechanics: list[list] = [["TGMagma"]] * magma_count(samples)
    zones = fog_zones(samples)
    if zones:
        mechanics.append(["TGPattern", [{"cX": index % GRID_COLUMNS, "cY": index // GRID_COLUMNS, "z": z}
                                        for z, zone in enumerate(zones) for index in sorted(zone)]])
    found = geysers(start)
    if found:
        mechanics.append(["TGGeyser", [{"y": row, "isLeft": is_left} for row, is_left in found]])
    return mechanics


def _soft_orange_cells(sample: dict) -> frozenset[int]:
    return frozenset(index for index, (orange_share, sharpness) in enumerate(sample["cells"])
                     if orange_share >= MIN_FOG_ORANGE_SHARE and sharpness < MAX_FOG_SHARPNESS)


def _while_playing(samples: list[dict]) -> list[dict]:
    """The samples where the grid shows; the others become samples without lava or fog."""
    sharpness = [_grid_sharpness(sample) for sample in samples]
    usual = sorted(sharpness)[len(sharpness) // 2] if sharpness else 0
    return [sample if value >= usual * MIN_SHARPNESS_WHILE_PLAYING else _DIMMED for sample, value in zip(samples, sharpness)]


_DIMMED = {"cells": [[0.0, 0]] * (GRID_COLUMNS * GRID_ROWS), "lava": [0.0] * GRID_COLUMNS}


def _grid_sharpness(sample: dict) -> int:
    """The median sharpness of the cells outside the orange."""
    sharpness = sorted(sharpness for orange_share, sharpness in sample["cells"] if orange_share < MIN_FOG_ORANGE_SHARE)
    return sharpness[len(sharpness) // 2] if sharpness else 0


def _is_lava_column(sample: dict, orange: frozenset[int], column: int) -> bool:
    above = range(LAVA_ROWS[0] - 1)
    return sample["lava"][column] >= MIN_LAVA_SHARE and not any(_index(row, column) in orange for row in above)


def _stable_runs(values: list) -> list[tuple]:
    """(value, sample indexes) for each run of the same value held for STABLE_SAMPLES samples or more."""
    runs = []
    start = 0
    for index in range(1, len(values) + 1):
        if index < len(values) and values[index] == values[start]:
            continue
        if index - start >= STABLE_SAMPLES:
            runs.append((values[start], range(start, index)))
        start = index
    return runs


def similarity(first: frozenset[int], second: frozenset[int]) -> float:
    return len(first & second) / max(len(first | second), 1)


def _centre(column: int, row: int) -> tuple[int, int]:
    return int(FIRST_CELL_CENTER[0] + column * CELL_PITCH), int(FIRST_CELL_CENTER[1] + row * CELL_PITCH)


def _index(row: int, column: int) -> int:
    return row * GRID_COLUMNS + column
