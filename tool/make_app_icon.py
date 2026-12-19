"""Makes the app icon's images from the drawing in assets/icon.

The drawing is a rounded tile on a dark frame, as iPhone icons look. Phones
cut icons to their own shapes, so this takes the tile out of its frame and
fills its corners, then makes:

- assets/icon/icon_ios.png: the tile, square; iOS rounds the corners.
- assets/icon/icon_android_legacy.png: the tile, rounded, for Android 7.
- assets/icon/icon_android_foreground.png: Android's adaptive icon, a
  108 dp layer whose middle 72 dp shows, in the shape the phone uses. The
  tile fills those 72 dp; its edge colors carry on, blurred, to the layer's
  edge, which only shows when a launcher moves the icon.
- android/app/src/main/res/drawable-*/splash_icon.png: the rounded tile,
  small enough to show whole in the circle of Android 12's start-up screen.

It prints the color for the adaptive icon's back layer. Then run
`dart run flutter_launcher_icons`, which makes every size from these.

Needs Python 3 with Pillow: python3 tool/make_app_icon.py
"""

import math
import os

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, 'assets', 'icon', 'app_icon_source.jpeg')
ICONS = os.path.join(ROOT, 'assets', 'icon')
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')

# iOS rounds corners by about this share of the side.
CORNER = 0.2237


def close(a, b, tolerance=22):
    return all(abs(x - y) < tolerance for x, y in zip(a, b))


def measure(image):
    """The tile's bounds and corner radius, measured from the frame in."""
    px = image.load()
    side = image.width
    frame = px[4, 4]
    middle = side // 2
    left = next(x for x in range(side) if not close(px[x, middle], frame))
    right = next(x for x in range(side - 1, -1, -1) if not close(px[x, middle], frame))
    top = next(y for y in range(side) if not close(px[middle, y], frame))
    bottom = next(y for y in range(side - 1, -1, -1) if not close(px[middle, y], frame))
    # Where the diagonal meets the tile tells the radius of a round corner:
    # it's (d - edge) / (1 - 1/sqrt 2).
    d = next(i for i in range(side) if not close(px[i, i], frame))
    radius = (d - min(left, top)) / (1 - 1 / math.sqrt(2))
    return left, top, right, bottom, radius


def tile_without_frame(image):
    left, top, right, bottom, radius = measure(image)
    px = image.load()
    # The tile's outline is about 1.25% of its side wide; leave it out.
    outline = round((right - left) * 0.0125)
    first = max(left, top) + outline
    last = min(right, bottom) - outline
    centers = (left + radius, top + radius, right - radius, bottom - radius)
    safe = radius - outline - 8

    def sample(x, y):
        x0, y0 = int(x), int(y)
        fx, fy = x - x0, y - y0
        return tuple(round(
            (px[x0, y0][i] * (1 - fx) + px[x0 + 1, y0][i] * fx) * (1 - fy)
            + (px[x0, y0 + 1][i] * (1 - fx) + px[x0 + 1, y0 + 1][i] * fx) * fy)
            for i in range(3))

    tile = image.crop((first, first, last + 1, last + 1))
    tpx = tile.load()
    for y in range(first, last + 1):
        cy = centers[1] if y < centers[1] else centers[3] if y > centers[3] else None
        if cy is None:
            continue
        for x in range(first, last + 1):
            cx = centers[0] if x < centers[0] else centers[2] if x > centers[2] else None
            if cx is None:
                continue
            d = math.hypot(x - cx, y - cy)
            if d > safe:
                # Outside the round corner: carry the color just inside it out.
                k = safe / d
                tpx[x - first, y - first] = sample(cx + (x - cx) * k, cy + (y - cy) * k)
    return tile


def rounded(image, side, scale=4):
    mask = Image.new('L', (side * scale,) * 2, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, side * scale - 1, side * scale - 1), CORNER * side * scale, fill=255)
    out = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    out.paste(image.resize((side, side), Image.LANCZOS), (0, 0),
              mask.resize((side, side), Image.LANCZOS))
    return out


def on_canvas(image, canvas, side):
    out = Image.new('RGBA', (canvas, canvas), (0, 0, 0, 0))
    offset = (canvas - side) // 2
    out.paste(image, (offset, offset), image)
    return out


def adaptive_foreground(tile, canvas=1296):
    side = canvas * 2 // 3  # the 72 dp that show
    start, end = (canvas - side) // 2, (canvas + side) // 2
    art = tile.resize((side, side), Image.LANCZOS)
    spread = Image.new('RGB', (canvas, canvas))
    spread.paste(art, (start, start))
    # Repeat the edges outward, then blur, so the hidden rim has no lines.
    spread.paste(art.crop((0, 0, 1, side)).resize((start, side)), (0, start))
    spread.paste(art.crop((side - 1, 0, side, side)).resize((canvas - end, side)), (end, start))
    spread.paste(art.crop((0, 0, side, 1)).resize((side, start)), (start, 0))
    spread.paste(art.crop((0, side - 1, side, side)).resize((side, canvas - end)), (start, end))
    for cx, cy, x, y in [(0, 0, 0, 0), (side - 1, 0, end, 0),
                         (0, side - 1, 0, end), (side - 1, side - 1, end, end)]:
        spread.paste(Image.new('RGB', (start, start), art.getpixel((cx, cy))), (x, y))
    out = spread.filter(ImageFilter.GaussianBlur(80))
    out.paste(art, (start, start))
    return out


def main():
    tile = tile_without_frame(Image.open(SOURCE).convert('RGB'))

    tile.resize((1024, 1024), Image.LANCZOS).save(os.path.join(ICONS, 'icon_ios.png'))
    # Android 7 icons sit in 48 dp with about 4 dp around them.
    on_canvas(rounded(tile, 880), 1024, 880).save(
        os.path.join(ICONS, 'icon_android_legacy.png'))
    foreground = adaptive_foreground(tile)
    foreground.save(os.path.join(ICONS, 'icon_android_foreground.png'))

    # Android 12's start-up screen shows a 288 dp icon cut to a 192 dp
    # circle. A rounded tile fits whole when its side is under 0.81 of
    # that circle: 150 dp.
    for folder, scale in [('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)]:
        canvas, side = round(288 * scale), round(150 * scale)
        path = os.path.join(RES, f'drawable-{folder}', 'splash_icon.png')
        os.makedirs(os.path.dirname(path), exist_ok=True)
        on_canvas(rounded(tile, side), canvas, side).save(path)

    rim = foreground.crop((0, 0, foreground.width, 40)).resize((1, 1), Image.BOX).getpixel((0, 0))
    print('Back layer color: #%02X%02X%02X' % rim)


if __name__ == '__main__':
    main()
