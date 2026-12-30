"""Draws the app and tray icons. Run from bridge/app: python3 tool/make_icons.py

Needs Pillow. A receipt with a torn edge, crossing a bridge.
"""

from PIL import Image, ImageDraw

SIZE = 1024
SCALE = 4  # drawn larger and reduced, for smooth edges
TOP, BOTTOM = (64, 108, 232), (32, 56, 150)
PAPER = (255, 255, 255, 255)
INK = (45, 66, 140, 255)
BRIDGE = (255, 176, 46, 255)


def art():
    """The square artwork without rounded corners, SIZE * SCALE wide."""
    side = SIZE * SCALE
    column = Image.new('RGB', (1, side))
    for y in range(side):
        t = y / (side - 1)
        column.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    image = column.resize((side, side)).convert('RGBA')
    draw = ImageDraw.Draw(image)

    def box(*values):
        return [v * SCALE for v in values]

    # The receipt: a sheet with a zigzag bottom.
    left, right, top, bottom, teeth, depth = 292, 732, 130, 636, 8, 44
    step = (right - left) / teeth
    points = [(left, top), (right, top), (right, bottom)]
    for i in range(teeth):
        x = right - i * step
        points += [(x - step / 2, bottom + depth), (x - step, bottom)]
    draw.polygon([(x * SCALE, y * SCALE) for x, y in points], fill=PAPER)
    for y, end in ((236, 660), (338, 660), (440, 560)):
        draw.rounded_rectangle(box(364, y, end, y + 46), radius=23 * SCALE, fill=INK)

    # The bridge: a deck, an arch under it and two posts.
    draw.rounded_rectangle(box(132, 722, 892, 776), radius=27 * SCALE, fill=BRIDGE)
    draw.arc(box(222, 786, 802, 1100), 180, 360, fill=BRIDGE, width=54 * SCALE)
    for x in (292, 690):
        draw.rounded_rectangle(box(x, 750, x + 42, 850), radius=21 * SCALE, fill=BRIDGE)
    return image


def rounded(image, inset, radius):
    """[image] as a rounded square, [inset] pixels inside a clear canvas."""
    side = SIZE * SCALE
    inner = side - 2 * inset * SCALE
    mask = Image.new('L', (inner, inner), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, inner - 1, inner - 1], radius=radius * SCALE, fill=255)
    canvas = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    canvas.paste(image.resize((inner, inner), Image.LANCZOS), (inset * SCALE, inset * SCALE), mask)
    return canvas.resize((SIZE, SIZE), Image.LANCZOS)


def main():
    drawing = art()
    # macOS keeps a margin around the shape; Windows and Linux fill the square.
    mac = rounded(drawing, 100, 186)
    full = rounded(drawing, 24, 196)
    folder = 'macos/Runner/Assets.xcassets/AppIcon.appiconset'
    for size in (16, 32, 64, 128, 256, 512, 1024):
        mac.resize((size, size), Image.LANCZOS).save(f'{folder}/app_icon_{size}.png')
    full.save('windows/runner/resources/app_icon.ico',
              sizes=[(s, s) for s in (16, 20, 24, 32, 40, 48, 64, 128, 256)])
    full.resize((256, 256), Image.LANCZOS).save('assets/icon.png')
    full.resize((64, 64), Image.LANCZOS).save('assets/tray.png')


if __name__ == '__main__':
    main()
