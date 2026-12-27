"""Make the Workshop images (needs Pillow and an installed copy of Project Zomboid).

    python tools/make-workshop-images.py --game <ProjectZomboid folder> --templates <Templates folder>

The cover is a cutaway house built from the game's own tiles, in the manner of LG Extended Plumbing's picture,
with storage barrels joined to the pipes. tanks-by-the-wall.png is a crop of docs/images/workshop/source/house-wall.png,
which is `wall` from the DevTests batch `page-shots`.
"""
import argparse
import importlib.util
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from pz_tiles import read_tiles, tile_packs

ROOT = Path(__file__).resolve().parent.parent
IMAGES = ROOT / "docs/images/workshop"
POSTER = ROOT / "Contents/mods/LGEPStorageTanks/42/poster.png"

ACCENT, PIPE, PIPE_LIGHT, PIPE_EDGE = (92, 199, 255), (72, 178, 236), (196, 238, 255), (14, 38, 58)
FLOOR, SLAB = "floors_interior_tilesandwood_01_12", "roofs_01_22"
WALL_W, WALL_N = "walls_interior_house_01_16", "walls_interior_house_01_17"
WINDOW_WALL_W, WINDOW_WALL_N = "walls_interior_house_01_24", "walls_interior_house_01_25"
WINDOW_W, WINDOW_N = "fixtures_windows_01_0", "fixtures_windows_01_1"
OPEN, CLOSED, DRUM = "carpentry_02_122", "carpentry_02_126", "crafted_01_32"
SINK_W, SINK_N = "fixtures_sinks_01_12", "fixtures_sinks_01_13"
TILES = {FLOOR, SLAB, WALL_W, WALL_N, WINDOW_WALL_W, WINDOW_WALL_N, WINDOW_W, WINDOW_N, OPEN, CLOSED, DRUM,
         SINK_W, SINK_N}

SIZE, STOREY, S = 3, 192, 2  # tiles along each wall, height of a floor in pixels, drawing scale
WIDTH, HEIGHT, ORIGIN = 440, 760, (220, 530)


def project(x, y, z):
    """Screen position of a point on the map, in tiles and floors."""
    return ORIGIN[0] + (x - y) * 64, ORIGIN[1] + (x + y) * 32 - z * STOREY


def draw_house(tiles):
    scene = Image.new("RGBA", (WIDTH * S, HEIGHT * S))

    def put(name, x, y, z, shadow=False):
        px, py = project(x, y, z)
        tile = tiles[name].resize((128 * S, 256 * S), Image.LANCZOS)
        if shadow:
            cx, cy = project(x + 0.5, y + 0.5, z)
            dark = Image.new("RGBA", scene.size)
            ImageDraw.Draw(dark).ellipse([(cx - 44) * S, (cy - 16) * S, (cx + 44) * S, (cy + 24) * S], fill=(0, 0, 0, 110))
            scene.alpha_composite(dark.filter(ImageFilter.GaussianBlur(6 * S)))
        scene.alpha_composite(tile, (round((px - 64) * S), round((py - 192) * S)))

    def pipe(*points):
        line = [tuple(v * S for v in project(*p)) for p in points]
        draw = ImageDraw.Draw(scene)
        for colour, width in ((PIPE_EDGE, 13), (PIPE, 9), (PIPE_LIGHT, 3)):
            draw.line(line, fill=colour, width=width * S, joint="curve")
            for x, y in (line[0], line[-1]):
                r = width * S / 2
                draw.ellipse([x - r, y - r, x + r, y + r], fill=colour)

    def joint(*point):
        x, y = (v * S for v in project(*point))
        for colour, r in ((PIPE_EDGE, 10), (PIPE, 8), (PIPE_LIGHT, 3)):
            ImageDraw.Draw(scene).ellipse([x - r * S, y - r * S, x + r * S, y + r * S], fill=colour)

    for z in (0, 1):
        for y in range(SIZE):
            for x in range(SIZE):
                put(FLOOR, x, y, z)
        for i in range(SIZE):
            window = z == 1 and i == 1
            put(WINDOW_WALL_W if window else WALL_W, 0, i, z)
            put(WINDOW_WALL_N if window else WALL_N, i, 0, z)
            if window:
                put(WINDOW_W, 0, i, z)
                put(WINDOW_N, i, 0, z)
        if z == 0:
            pipe((1.5, 1.5, 1), (1.5, 1.5, 0))
            pipe((0.5, 1.5, 0), (2.5, 1.5, 0))
            pipe((0.5, 1.5, 0), (0.5, 2.5, 0))
            pipe((2.5, 0.5, 0), (2.5, 1.5, 0))
            joint(1.5, 1.5, 0)
            put(CLOSED, 2, 0, 0, True)
            put(DRUM, 2, 1, 0, True)
            put(SINK_W, 0, 2, 0)
    for x in range(SIZE):
        put(SLAB, x, 0, 2)
    pipe((1.5, 0.5, 2), (1.5, 1.5, 2), (1.5, 1.5, 1))
    pipe((0.5, 1.5, 1), (2.5, 1.5, 1), (2.5, 0.5, 1))
    pipe((0.5, 1.5, 1), (0.5, 2.5, 1))
    joint(1.5, 1.5, 1)
    put(SINK_N, 2, 0, 1)
    put(CLOSED, 0, 1, 1, True)
    put(CLOSED, 0, 2, 1, True)
    put(OPEN, 1, 0, 2, True)
    return scene.crop(scene.getbbox())


def night_rain(size, seed=7):
    """A dark blue sky with rain, as on LG Extended Plumbing's picture."""
    w, h = size
    sky = Image.new("RGBA", size)
    draw = ImageDraw.Draw(sky)
    for y in range(h):
        t = y / h
        draw.line((0, y, w, y), fill=(round(40 - 26 * t), round(56 - 36 * t), round(82 - 50 * t), 255))
    rain, chance = Image.new("RGBA", size), random.Random(seed)
    draw = ImageDraw.Draw(rain)
    for _ in range(w * h // 2600):
        x, y, length = chance.randrange(w), chance.randrange(h), chance.randint(h // 60, h // 24)
        draw.line((x, y, x - length * 0.45, y + length), fill=(170, 200, 225, chance.randint(50, 130)), width=max(1, h // 400))
    sky.alpha_composite(rain)
    return sky


def place(canvas, house, box):
    x, y, w, h = box
    scale = min(w / house.width, h / house.height)
    house = house.resize((round(house.width * scale), round(house.height * scale)), Image.LANCZOS)
    canvas.alpha_composite(house, (x + (w - house.width) // 2, y + (h - house.height) // 2))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--game", required=True, type=Path)
    parser.add_argument("--templates", required=True, type=Path)
    parser.add_argument("--title-font", default="C:/Windows/Fonts/impact.ttf")
    args = parser.parse_args()
    spec = importlib.util.spec_from_file_location("thumbnail", args.templates / "Steam/workshop-thumbnail.py")
    lockup = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(lockup)

    house = draw_house(read_tiles(tile_packs(args.game), TILES.__contains__))

    poster = night_rain((1024, 1024))
    place(poster, house, (0, 16, 1024, 880))
    poster = lockup.bottom_shade(poster, 720, 235)
    lockup.draw_title(poster, "STORAGE TANKS", args.title_font, ACCENT, 1024 / 720)
    poster = poster.convert("RGB").resize((512, 512), Image.LANCZOS)
    poster.save(POSTER, optimize=True)
    # The game's uploader takes a 256 x 256 preview.
    poster.resize((256, 256), Image.LANCZOS).save(ROOT / "preview.png", optimize=True)

    cover = night_rain((1280, 720))
    place(cover, house, (700, 14, 540, 692))
    # A narrow panel at a large unit breaks the title into two lines.
    panel = Image.new("RGBA", (720, 720))
    lockup.draw_title(panel, "STORAGE TANKS", args.title_font, ACCENT, 1.5)
    title = panel.crop(panel.getbbox())
    cover.alpha_composite(title, (50, (720 - title.height) // 2))
    lockup.draw_version(cover, "B42", args.title_font, 1)
    cover = cover.convert("RGB")
    cover.save(IMAGES / "cover.png", optimize=True)
    (ROOT / "artifacts").mkdir(exist_ok=True)
    cover.resize(lockup.TILE, Image.LANCZOS).save(ROOT / "artifacts/preview-tile.png")

    # The capture without the game's interface around it.
    capture = Image.open(IMAGES / "source/house-wall.png").convert("RGB")
    capture.crop((66, 24, 1066, 587)).save(IMAGES / "tanks-by-the-wall.png", optimize=True)


if __name__ == "__main__":
    main()
