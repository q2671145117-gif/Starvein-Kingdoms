"""Compare the eight native actor renders. See the invocation in verification.md."""
import csv
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "phase-6e-1"))
from team_registration import compare


def main():
    source, target = map(Path, sys.argv[1:])
    units = ("magic_swordsman", "golem", "frost_mage", "griffin",
             "priest", "fire_spirit", "archmage", "elf_queen")
    found = {p.name.removesuffix("-blue-still.png") for p in source.glob("*-blue-still.png")}
    if found != set(units):
        raise ValueError(f"Missing or extra painted units: {set(units) ^ found}")
    with target.open("w", newline="") as f:
        out = csv.writer(f, delimiter="\t", lineterminator="\n")
        out.writerow(["unit", "state", "colour_source", "mirrored_silhouette_iou",
                      "paired_opaque_pixels", "blue_to_red_pixels", "pct_pixels_over_24_RGB",
                      "median_max_RGB_delta"])
        for unit in units:
            for pose in ("still", "contact"):
                paths = [source / f"{unit}-{team}-{pose}.png" for team in ("blue", "red")]
                overlap, area, marks, changed, median = compare(*paths)
                distinct = unit == "griffin"  # Uses the existing formal_red.png.
                out.writerow([unit, pose, "two_textures" if distinct else "original_shared",
                              overlap, area, marks, changed, median])
                if not area or overlap < 0.98 or median > 2 or (distinct and marks == 0):
                    raise ValueError(f"Registration or team-mark mismatch for {unit}, {pose}")
                if not distinct and pose == "still" and changed > 1.0:
                    raise ValueError(f"Shared source still changed colour for {unit}")


if __name__ == "__main__":
    main()
