"""Read tile sprites out of Project Zomboid's texture packs."""
import io
import struct
from pathlib import Path

from PIL import Image


def read_tiles(packs, wanted):
    """Returns {tile name: RGBA image at the tile's full size}. `wanted` is a function of the tile name."""
    tiles = {}
    for pack in packs:
        with open(pack, "rb") as f:
            def number():
                return struct.unpack("<i", f.read(4))[0]

            def text():
                return f.read(number()).decode("utf-8")

            assert f.read(4) == b"PZPK", f"{pack} is not a version 1 pack"
            number()
            for _ in range(number()):
                text()
                count = number()
                number()
                entries = [(text(), struct.unpack("<8i", f.read(32))) for _ in range(count)]
                size = number()
                chosen = [e for e in entries if wanted(e[0]) and e[0] not in tiles]
                if not chosen:
                    f.seek(size, 1)
                    continue
                page = Image.open(io.BytesIO(f.read(size))).convert("RGBA")
                for name, (x, y, w, h, ox, oy, full_w, full_h) in chosen:
                    tile = Image.new("RGBA", (full_w, full_h))
                    tile.paste(page.crop((x, y, x + w, y + h)), (ox, oy))
                    tiles[name] = tile
    return tiles


def tile_packs(game):
    return sorted((Path(game) / "media/texturepacks").glob("Tiles2x*.pack"))
