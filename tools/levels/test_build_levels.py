# /// script
# dependencies = ["numpy", "opencv-python-headless"]
# ///
"""Checks the assembly of LevelInfo records from start frames saved in fixtures/."""
from pathlib import Path

import cv2
from build_levels import apply_overrides, gelatin_cells, level_info
from mechanics import sample_of

FIXTURES = Path(__file__).parent / "fixtures"


def _level(level: int, stars: str | None = None) -> dict:
    start = cv2.imread(str(FIXTURES / f"level_{level:03d}_start.png"))
    star_strip = cv2.imread(str(FIXTURES / stars)) if stars else None
    return level_info(level, start, star_strip, biome="TBClassic")


def _sampled_level(level: int) -> dict:
    """A level whose whole attempt showed neither lava nor fog."""
    start = cv2.imread(str(FIXTURES / f"level_{level:03d}_start.png"))
    return level_info(level, start, None, biome="TBClassic", mechanic_samples=[])


def _manual_rocks(info: dict) -> dict[tuple[int, int], list]:
    return {(rock["y"], rock["x"]): rock["tr"] for rock in info["arManualRocks"]}


def test_holes_get_the_variant_whose_rough_sides_face_playable_cells():
    rocks = _manual_rocks(_level(1, stars="level_001_stars.png"))

    assert rocks[(0, 0)] == ["TRHole", 0]
    assert rocks[(1, 2)] == ["TRHole", 12]
    assert rocks[(2, 1)] == ["TRHole", 14]
    assert (2, 2) not in rocks


def test_level_8_is_a_gelatin_level_with_breakable_blocks():
    info = _level(8)

    assert info["numMoves"] == 20
    assert info["type"][0] == "TGGelatin"
    assert len(info["type"][1]) == 16
    blocks = [cell for cell, rock in _manual_rocks(info).items() if rock == ["TRBlockBreakable", 3]]
    assert len(blocks) == 8
    assert info["review"] == ["star thresholds unreadable", "lava and fog not sampled"]


def test_classic_rocks_feed_the_deck_instead_of_the_manual_rocks():
    info = _level(1, stars="level_001_stars.png")

    deck = {entry["t"][1]: entry["v"] for entry in info["arDeck"]}
    # 5, 8, 9 and 8 rocks scaled to the 500 the game requires (Common.LENGTH_TOTAL_DECK).
    assert deck == {"crystal": 84, "ground": 133, "roc": 150, "sand": 133}
    assert info["arStepScore"] == [1000, 2000, 3000]


def test_level_88_time_bombs_are_manual_rocks():
    rocks = _manual_rocks(_level(88))

    assert rocks[(0, 4)] == ["TRBombCiv", 7]
    assert rocks[(8, 4)] == ["TRBombCiv", 3]


def test_overrides_replace_fields_and_clear_the_matching_review_reasons():
    info = {"level": 1, "numMoves": None, "type": None, "review": ["moves unreadable", "goal unreadable"]}

    fixed = apply_overrides(info, {"numMoves": 6, "type": ["TGScoring", 5000], "why": "tutorial"})

    assert fixed["numMoves"] == 6
    assert fixed["type"] == ["TGScoring", 5000]
    assert fixed["review"] == []


def test_a_mercury_goal_counts_the_cells_covered_at_start():
    """The HUD shows what is left to cover (ModuleGoal: num - arMerc.length)."""
    goal = _level(127)["type"]

    assert goal[0] == "TGMercury"
    assert len(goal[2]) == 11
    assert goal[1] == 57 + 11


def test_a_level_with_bubbles_is_a_water_level():
    # The game draws bubbles only in water levels, where they spread each turn.
    info = _level(57)

    assert ["TRBubble"] in _manual_rocks(info).values()
    assert info["arGP"] == [["TGWater"]]


def test_gold_hidden_under_ice_completes_the_gelatin_goal():
    info = _level(18)

    cells = {(cell["cY"], cell["cX"]) for cell in info["type"][1]}
    assert len(cells) == 15
    assert {(9, column) for column in range(1, 8)} <= cells
    assert not any("gelatin" in reason for reason in info["review"])
    assert _sampled_level(18)["arGP"] == []


def test_a_level_without_bubbles_has_no_water():
    assert _sampled_level(8)["arGP"] == []


def test_lava_fog_and_geysers_follow_the_water_of_level_155():
    """@spec levels.mechanics::magma-count @spec levels.mechanics::fog-phases @spec levels.mechanics::geysers"""
    lava = sample_of(cv2.imread(str(FIXTURES / "level_036_lava.png")))
    fog = sample_of(cv2.imread(str(FIXTURES / "level_096_fog.png")))
    start = cv2.imread(str(FIXTURES / "level_155_start.png"))

    mechanics = level_info(155, start, None, biome="TBLimbo", mechanic_samples=[lava] * 3 + [fog] * 3)["arGP"]

    assert [mechanic[0] for mechanic in mechanics] == ["TGWater", "TGMagma", "TGPattern", "TGGeyser"]


def test_a_level_whose_video_was_not_sampled_is_reviewed_for_its_lava_and_fog():
    info = _level(8)

    assert "lava and fog not sampled" in info["review"]
    assert "lava and fog not sampled" not in apply_overrides(info, {"arGP": [], "why": "checked"})["review"]


def test_gold_seen_later_in_the_video_fills_the_goal_most_seen_first():
    visible = {(0, 0), (0, 1)}
    sightings = {(0, 0): 90, (5, 5): 60, (6, 6): 9, (7, 7): 8}

    assert gelatin_cells(visible, sightings, iced=set(), goal_count=4) == visible | {(5, 5), (6, 6)}


def test_a_short_golden_flash_is_not_gold():
    sightings = {(5, 5): 7}

    assert gelatin_cells({(0, 0)}, sightings, iced=set(), goal_count=2) == {(0, 0)}


def test_a_tie_at_the_limit_of_the_goal_adds_neither_cell():
    sightings = {(5, 5): 20, (6, 6): 20}

    assert gelatin_cells({(0, 0)}, sightings, iced=set(), goal_count=2) == {(0, 0)}


if __name__ == "__main__":
    test_holes_get_the_variant_whose_rough_sides_face_playable_cells()
    test_level_8_is_a_gelatin_level_with_breakable_blocks()
    test_classic_rocks_feed_the_deck_instead_of_the_manual_rocks()
    test_level_88_time_bombs_are_manual_rocks()
    test_overrides_replace_fields_and_clear_the_matching_review_reasons()
    test_a_mercury_goal_counts_the_cells_covered_at_start()
    test_a_level_with_bubbles_is_a_water_level()
    test_gold_hidden_under_ice_completes_the_gelatin_goal()
    test_a_level_without_bubbles_has_no_water()
    test_lava_fog_and_geysers_follow_the_water_of_level_155()
    test_a_level_whose_video_was_not_sampled_is_reviewed_for_its_lava_and_fog()
    test_gold_seen_later_in_the_video_fills_the_goal_most_seen_first()
    test_a_short_golden_flash_is_not_gold()
    test_a_tie_at_the_limit_of_the_goal_adds_neither_cell()
    print("PASS")
