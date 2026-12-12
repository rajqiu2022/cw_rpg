import json
import sys
from pathlib import Path


def main() -> None:
    source, target = map(Path, sys.argv[1:])
    data = json.loads(source.read_text(encoding="utf-8-sig"))
    if data["chapter"] != 8 or not data["flags"].get("ch8_truth_disclosure_settled"):
        raise ValueError("Expected an existing chapter-eight checkpoint after disclosure.")
    if "RPGReleaseAllianceQA_20261127" not in target.resolve().parts:
        raise ValueError("Write the isolated fixture only.")
    field = "ch8_s4_alliance_mechanism_gallery"
    data["current_field"] = field
    data["navigation"].update(
        current_field=field, current_field_spawn=[0.50, 0.300], portal_return_spawns={}
    )
    target.parent.mkdir(parents=True, exist_ok=True)
    with target.open("x", encoding="utf-8") as file:
        json.dump(data, file, ensure_ascii=False)


if __name__ == "__main__":
    main()
