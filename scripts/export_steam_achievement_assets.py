"""Export the bilingual Steamworks setup sheet and 256px achievement icons."""
import argparse
import csv
import io
import json
import zipfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageOps


GAME = Path(__file__).resolve().parents[1] / "game"


def export(target):
    catalog = json.loads((GAME / "config/steam_achievements.json").read_bytes())
    sheet = io.StringIO(newline="")
    writer = csv.writer(sheet)
    writer.writerow(("API Name", "Set By", "Hidden", "简体中文名称", "简体中文说明",
                     "English Name", "English Description", "Unlocked Icon", "Locked Icon"))
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as bundle:
        for entry in catalog:
            icon = GAME / "art/ui/inventory/icons" / f"icon_{entry['icon']}.png"
            with Image.open(icon) as source:
                item = source.convert("RGBA")
            item = ImageOps.contain(item.crop(item.getchannel("A").getbbox()), (200, 200))
            tile = Image.new("RGBA", (256, 256), "#182b30")
            border = ImageDraw.Draw(tile)
            border.rounded_rectangle((6, 6, 249, 249), radius=20, outline="#a18c60", width=3)
            tile.alpha_composite(item, ((256 - item.width) // 2, (256 - item.height) // 2))
            unlocked = f"icons/{entry['id']}.png"
            locked = f"icons/{entry['id']}_locked.png"
            for name, image in ((unlocked, tile.convert("RGB")), (locked, ImageOps.grayscale(tile))):
                png = io.BytesIO()
                image.save(png, format="PNG")
                bundle.writestr(name, png.getvalue())
            writer.writerow((entry["id"], "Client", int(entry["hidden"]), entry["name"],
                             entry["description"], entry["name_en"], entry["description_en"], unlocked, locked))
        bundle.writestr("achievements.csv", sheet.getvalue().encode("utf-8-sig"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    export(parser.parse_args().output)
