# /// script
# dependencies = ["numpy", "opencv-python-headless"]
# ///
"""Checks the detection of lava, fog and geysers (docs/specs/levels/15-mechanics.md)."""
from pathlib import Path

import cv2
from mechanics import fog_cells, fog_zones, game_mechanics, geysers, lava_columns, magma_count, sample_of

FIXTURES = Path(__file__).parent / "fixtures"
COLUMNS = 9
LEFT_HALF = frozenset(row * COLUMNS + column for row in range(10) for column in range(4))
RIGHT_HALF = frozenset(row * COLUMNS + column for row in range(10) for column in range(5, 9))


def _frame(name: str):
    return cv2.imread(str(FIXTURES / name))


def _fog_sample(cells: frozenset[int]) -> dict:
    """A sample whose given cells are orange and blurred, and the others sharp."""
    return {"lava": [0.0] * COLUMNS, "cells": [[0.9, 200] if index in cells else [0.0, 1000] for index in range(90)]}


def _lava_sample(columns: set[int]) -> dict:
    cells = frozenset(row * COLUMNS + column for column in columns for row in range(6, 10))
    sample = _fog_sample(cells)
    sample["lava"] = [0.8 if column in columns else 0.0 for column in range(COLUMNS)]
    return sample


def test_a_lava_column_shows_on_the_lava_frame_of_level_36():
    """@spec levels.mechanics::magma-count"""
    assert lava_columns(sample_of(_frame("level_036_lava.png"))) == {2}


def test_the_fog_of_level_96_covers_its_four_left_columns_and_is_not_lava():
    """@spec levels.mechanics::fog-phases"""
    sample = sample_of(_frame("level_096_fog.png"))

    assert lava_columns(sample) == frozenset()
    assert fog_cells(sample) == LEFT_HALF


def test_empty_gold_cells_are_not_fog():
    """@spec levels.mechanics::fog-phases: gold is flat and orange-yellow while the rocks fall in level 51"""
    assert fog_cells(sample_of(_frame("level_051_empty_gold.png"))) == frozenset()


def test_the_treasure_screen_over_the_dimmed_grid_is_not_fog():
    """@spec levels.mechanics::fog-phases: its banner is orange (level 17)"""
    playing = sample_of(_frame("level_155_start.png"))
    treasure = sample_of(_frame("level_017_loot_screen.png"))

    assert fog_zones([playing] * 6 + [treasure] * 3) == []


def test_the_most_lava_columns_seen_together_give_the_magma_entries():
    """@spec levels.mechanics::magma-count"""
    samples = [_lava_sample({2})] * 3 + [_lava_sample(set())] * 3 + [_lava_sample({2, 3})] * 3

    assert magma_count(samples) == 2


def test_lava_seen_for_one_second_only_does_not_count():
    """@spec levels.mechanics::magma-count: a bomb's flash is orange too"""
    assert magma_count([_lava_sample(set())] * 3 + [_lava_sample({4})] * 2 + [_lava_sample(set())] * 3) == 0


def test_fog_zones_are_numbered_in_the_order_the_video_shows_them():
    """@spec levels.mechanics::fog-phases"""
    samples = ([_fog_sample(LEFT_HALF)] * 3 + [_fog_sample(RIGHT_HALF)] * 3) * 2

    assert fog_zones(samples) == [LEFT_HALF, RIGHT_HALF]


TOP_ROWS = frozenset(range(0, 27))
BOTTOM_ROWS = frozenset(range(63, 90))


def _zones_in_turn(*zones: frozenset[int]) -> list[dict]:
    return [sample for zone in zones for sample in [_fog_sample(zone)] * 3]


def test_the_zones_follow_the_game_s_cycle_even_when_a_zone_first_shows_out_of_turn():
    """@spec levels.mechanics::fog-phases: in level 98, a zone flashed by before the cycle settled"""
    samples = _zones_in_turn(LEFT_HALF, RIGHT_HALF, LEFT_HALF, *[TOP_ROWS, RIGHT_HALF, LEFT_HALF] * 3)

    assert fog_zones(samples) == [LEFT_HALF, TOP_ROWS, RIGHT_HALF]


def test_a_zone_outside_the_cycle_is_left_out():
    """@spec levels.mechanics::fog-phases: the treasure screen of level 106 came once, at the end"""
    samples = _zones_in_turn(*[LEFT_HALF, RIGHT_HALF] * 3, BOTTOM_ROWS)

    assert fog_zones(samples) == [LEFT_HALF, RIGHT_HALF]


def test_clouds_fading_from_the_previous_zone_stay_in_it():
    """@spec levels.mechanics::fog-phases: they take about 3 s to clear (FX.CLOUD_PATTERN)"""
    with_old_clouds = RIGHT_HALF | {0}
    samples = (_zones_in_turn(LEFT_HALF) + [_fog_sample(with_old_clouds)] * 3 + [_fog_sample(RIGHT_HALF)] * 3) * 3

    assert fog_zones(samples) == [LEFT_HALF, RIGHT_HALF]


def test_a_fog_zone_seen_for_one_second_only_does_not_count():
    """@spec levels.mechanics::fog-phases"""
    samples = [_fog_sample(LEFT_HALF)] * 3 + [_fog_sample(RIGHT_HALF)] * 2 + [_fog_sample(LEFT_HALF)] * 3

    assert fog_zones(samples) == [LEFT_HALF]


def test_the_cells_of_a_fog_zone_are_those_fogged_in_half_its_samples():
    """@spec levels.mechanics::fog-phases: the rocks under the fog make each frame a little different"""
    blurred_edge = LEFT_HALF - {0}

    assert fog_zones([_fog_sample(LEFT_HALF)] * 3 + [_fog_sample(blurred_edge)] * 3 + [_fog_sample(LEFT_HALF)] * 3) == [LEFT_HALF]


def test_level_155_has_four_geysers_on_alternate_sides():
    """@spec levels.mechanics::geysers"""
    assert geysers(_frame("level_155_start.png")) == [(3, False), (4, True), (5, False), (6, True)]


def test_the_first_world_has_no_geyser():
    """@spec levels.mechanics::geysers: its walls have white decorations on row 8"""
    assert geysers(_frame("level_001_start.png")) == []


def test_mechanics_are_written_as_the_game_reads_them():
    samples = [_lava_sample({2})] * 3 + [_fog_sample(LEFT_HALF)] * 3

    mechanics = game_mechanics(samples, _frame("level_155_start.png"))

    assert mechanics[0] == ["TGMagma"]
    assert mechanics[1][0] == "TGPattern"
    assert {"cX": 3, "cY": 9, "z": 0} in mechanics[1][1]
    assert mechanics[2] == ["TGGeyser", [{"y": 3, "isLeft": False}, {"y": 4, "isLeft": True},
                                         {"y": 5, "isLeft": False}, {"y": 6, "isLeft": True}]]


if __name__ == "__main__":
    for name, check in list(globals().items()):
        if name.startswith("test_"):
            check()
    print("PASS")
