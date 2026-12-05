"""Covers of a book: the e-book cover and the print covers for KDP.

Usage, from the repository root (the Makefile calls it):

    make ebook-cover           # assets/covers/cover.jpg
    make paperback hardcover   # the paperback's for the page count of the
                               # interior, the hardcover's at the size KDP
                               # named (config/metadata.yaml, hardcover_cover)

The background is assets/covers/cover.png. Title, subtitle and author come
from config/metadata.yaml, the back cover text from
config/cover-back-page-description.md, the author text from
config/cover-back-page-author-introduction.md, and the author photo
assets/author/author-backpage-image.jpeg is used when it exists.

The look is set in the block "Look" below: a claim under the subtitle,
the colours, the fonts. Fonts: Inter Display (SIL Open Font License; on
Ubuntu the package fonts-inter), looked up in the usual system and user
font folders. Requires Pillow and PyYAML, which come with manuscripta.

E-book: 1600 x 2560 pixels, the size KDP recommends, RGB JPEG at 300 dpi.
A dark gradient at the top and the bottom keeps the text readable.

Paperback, from the KDP help pages "Paperback Submission Guidelines" and
"Create a Paperback Cover": trim 6 x 9 inch, 0.125 inch bleed on every
side, spine width = page count x 0.002252 inch for black ink on white
paper, at least 300 dpi. KDP places the barcode itself on the back cover
(2 x 1.2 inch suggested, at least 0.25 inch from spine and trim); its
corner stays free.

Hardcover, from "Create a Hardcover Cover": the image wraps around the
boards; text stays 0.635 inch from the edge of the book and out of the
0.4 inch hinge next to the spine; the barcode (2 x 1.2 inch) sits in the
lower right corner of the back cover, at least 0.76 inch from the bottom
and 0.25 inch from the hinge. KDP publishes no formula for the size of a
hardcover cover; its cover calculator and its upload check name width and
height, and the wrap and the spine follow from them.
"""

from __future__ import annotations

import glob
import itertools
import os
import sys
from dataclasses import dataclass

import yaml
from PIL import Image, ImageDraw, ImageFont

# ---- Look: change these for your book ----------------------------------------

CLAIM = ""  # one short line under the subtitle; empty for none
WHITE = (255, 255, 255)
LIGHT_GREY = (205, 214, 208)
ACCENT = (255, 92, 205)  # the claim and the last paragraph of the back text
SHADE = (4, 10, 8)  # the colour of the gradients behind the text
FONT_BOLD = "InterDisplay-Bold.otf"
FONT_SEMIBOLD = "InterDisplay-SemiBold.otf"
FONT_MEDIUM = "InterDisplay-Medium.otf"
FONT_REGULAR = "InterDisplay-Regular.otf"

# ---- Files --------------------------------------------------------------------

METADATA = "config/metadata.yaml"
BACK_TEXT = "config/cover-back-page-description.md"
AUTHOR_TEXT = "config/cover-back-page-author-introduction.md"
AUTHOR_PHOTO = "assets/author/author-backpage-image.jpeg"

FONT_FOLDERS = [
    "/usr/share/fonts",
    "/usr/local/share/fonts",
    "~/.local/share/fonts",
    "~/.fonts",
]

Colour = tuple[int, int, int]

# ---- The e-book cover -----------------------------------------------------------

WIDTH, HEIGHT = 1600, 2560


@dataclass(frozen=True)
class Book:
    title: str
    subtitle: str
    author: str


def read_book(path: str = METADATA) -> Book:
    """Title, subtitle and author from the book's metadata."""
    with open(path, encoding="utf-8") as handle:
        data = yaml.safe_load(handle) or {}
    author = data.get("author") or ""
    if isinstance(author, list):
        author = ", ".join(str(name) for name in author)
    return Book(
        str(data.get("title") or ""), str(data.get("subtitle") or ""), str(author)
    )


def find_font(file_name: str, size: int) -> ImageFont.FreeTypeFont:
    """Return the font with this file name from the first folder that has it."""
    for folder in FONT_FOLDERS:
        pattern = os.path.join(os.path.expanduser(folder), "**", file_name)
        hits = sorted(glob.glob(pattern, recursive=True))
        if hits:
            return ImageFont.truetype(hits[0], size)
    raise SystemExit(
        f"font not found: {file_name} (on Ubuntu: apt install fonts-inter)"
    )


def wrap_lines(
    draw: ImageDraw.ImageDraw, text: str, font: ImageFont.FreeTypeFont, width: float
) -> list[str]:
    lines: list[str] = []
    line = ""
    for word in text.split():
        candidate = f"{line} {word}".strip()
        if line and draw.textlength(candidate, font=font) > width:
            lines.append(line)
            line = word
        else:
            line = candidate
    if line:
        lines.append(line)
    return lines


def balanced_lines(
    draw: ImageDraw.ImageDraw, text: str, font: ImageFont.FreeTypeFont, width: float
) -> list[str]:
    """As few lines as wrap_lines needs, with the longest of them as short as
    possible: "Mutation Testing / in der Praxis" rather than "Mutation Testing
    in / der Praxis"."""
    greedy = wrap_lines(draw, text, font, width)
    words = text.split()
    if len(greedy) < 2:
        return greedy
    best, best_w = greedy, max(draw.textlength(line, font=font) for line in greedy)
    for cuts in itertools.combinations(range(1, len(words)), len(greedy) - 1):
        bounds = (0, *cuts, len(words))
        lines = [" ".join(words[a:b]) for a, b in itertools.pairwise(bounds)]
        longest = max(draw.textlength(line, font=font) for line in lines)
        if longest < best_w:
            best, best_w = lines, longest
    return best


def draw_front(
    draw: ImageDraw.ImageDraw,
    book: Book,
    x0: int,
    x1: int,
    width: float,
    top: float,
    bottom: float,
    k: float,
    text_k: float,
) -> None:
    """Title, subtitle, claim and author centred between x0 and x1, the
    lines at most ``width`` wide, from ``top`` down, the author ending at
    ``bottom``. ``k`` scales the positions of the e-book layout, ``text_k``
    the size of title, subtitle and claim."""

    def centre(y: float, text: str, font: ImageFont.FreeTypeFont, fill: Colour):
        text_w = draw.textlength(text, font=font)
        draw.text((x0 + (x1 - x0 - text_w) / 2, y), text, font=font, fill=fill)

    size = round(158 * text_k)
    title_font = find_font(FONT_BOLD, size)
    lines = balanced_lines(draw, book.title, title_font, width)
    while len(lines) > 3 and size > 90 * text_k:
        size -= 4
        title_font = find_font(FONT_BOLD, size)
        lines = balanced_lines(draw, book.title, title_font, width)
    y = top + 250 * k
    for line in lines:
        centre(y, line, title_font, WHITE)
        y += size * 182 / 158
    y += 48 * k
    sub_size = round(62 * text_k)
    subtitle_font = find_font(FONT_REGULAR, sub_size)
    for line in wrap_lines(draw, book.subtitle, subtitle_font, width):
        centre(y, line, subtitle_font, LIGHT_GREY)
        y += sub_size * 1.35
    if CLAIM:
        y += 120 * k - sub_size * 1.35
        centre(y, CLAIM, find_font(FONT_MEDIUM, round(52 * text_k)), ACCENT)
    author_font = find_font(FONT_SEMIBOLD, round(76 * k))
    centre(
        bottom - author_font.getbbox(book.author)[3], book.author, author_font, WHITE
    )


def shade(image: Image.Image, x0: int, top_share: float = 0.42) -> Image.Image:
    """Darken the top and the bottom of the image right of x0 with a gradient."""
    width, height = image.size
    layer = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    top = int(height * top_share)
    for row in range(top):
        alpha = int(215 * (1 - row / top) ** 1.6)
        draw.line([(x0, row), (width, row)], fill=(*SHADE, alpha))
    bottom = int(height * 0.16)
    for i in range(bottom):
        row = height - 1 - i
        alpha = int(170 * (1 - i / bottom) ** 1.4)
        draw.line([(x0, row), (width, row)], fill=(*SHADE, alpha))
    return Image.alpha_composite(image, layer)


def fill_height(background_path: str, height: int) -> Image.Image:
    background = Image.open(background_path).convert("RGB")
    scale = height / background.height
    return background.resize(
        (round(background.width * scale), height), Image.Resampling.LANCZOS
    )


def make_cover(background_path: str, output_path: str) -> None:
    """The e-book cover."""
    background = fill_height(background_path, HEIGHT)
    left = (background.width - WIDTH) // 2
    image = background.crop((left, 0, left + WIDTH, HEIGHT)).convert("RGBA")
    image = shade(image, 0)
    draw = ImageDraw.Draw(image)
    draw_front(draw, read_book(), 0, WIDTH, WIDTH - 160, 0, HEIGHT - 150, 1.0, 1.0)
    image.convert("RGB").save(
        output_path, "JPEG", quality=92, subsampling=0, dpi=(300, 300)
    )
    print(f"{output_path}: {image.size[0]} x {image.size[1]}")


# ---- The print covers: back, spine and front in one image ---------------------

DPI = 300
TRIM_W, TRIM_H, BLEED = 6.0, 9.0, 0.125
SPINE_PER_PAGE_WHITE = 0.002252
BARCODE_H = 1.2


@dataclass(frozen=True)
class Case:
    """Where the trim lies in the image and where text may go."""

    edge: float  # image beyond the trim at the top, the bottom and both outer sides
    safe: float  # distance of text from the trim
    hinge: float  # text-free zone next to the spine, on front and back
    barcode_gap: float  # distance of the barcode corner from the bottom trim


PAPERBACK = Case(edge=BLEED, safe=0.375, hinge=0.0, barcode_gap=0.25)
HARDCOVER_SAFE, HARDCOVER_HINGE, HARDCOVER_BARCODE_GAP = 0.635, 0.4, 0.76


def px(inches: float) -> int:
    return round(inches * DPI)


def plain_paragraphs(path: str) -> list[tuple[str, bool]]:
    """Paragraphs of a short Markdown file as (text, whole paragraph bold)."""
    paragraphs = []
    with open(path, encoding="utf-8") as handle:
        blocks = [b.strip() for b in handle.read().split("\n\n") if b.strip()]
    for block in blocks:
        bold = block.startswith("**") and block.endswith("**")
        text = " ".join(block.split())
        for mark in ("**", "`"):
            text = text.replace(mark, "")
        text = text.replace("*", "")
        paragraphs.append((text, bold))
    return paragraphs


def make_wrap(pages: int, background_path: str, output_path: str) -> None:
    """The paperback cover for this page count."""
    make_case(PAPERBACK, pages * SPINE_PER_PAGE_WHITE, background_path, output_path)


def make_hardcover(size: str, background_path: str, output_path: str) -> None:
    """The hardcover cover for the size KDP names, as WIDTHxHEIGHT in inches."""
    try:
        total_w, total_h = (float(value) for value in size.lower().split("x"))
    except ValueError:
        raise SystemExit(f"size must be WIDTHxHEIGHT in inches, got {size!r}") from None
    edge = (total_h - TRIM_H) / 2
    spine = total_w - 2 * (TRIM_W + edge)
    if edge <= 0 or spine <= 0:
        raise SystemExit(f"{size} is no hardcover cover for a 6 x 9 inch book")
    case = Case(edge, HARDCOVER_SAFE, HARDCOVER_HINGE, HARDCOVER_BARCODE_GAP)
    make_case(case, spine, background_path, output_path)


def make_case(case: Case, spine: float, background_path: str, output_path: str) -> None:
    book = read_book()
    edge = case.edge
    width, height = px(2 * TRIM_W + spine + 2 * edge), px(TRIM_H + 2 * edge)
    back_left, back_right = px(edge), px(edge + TRIM_W)
    spine_left, spine_right = back_right, px(edge + TRIM_W + spine)
    front_left, front_right = spine_right, px(edge + 2 * TRIM_W + spine)

    background = fill_height(background_path, height)
    front_w = width - front_left
    left = (background.width - front_w) // 2
    front = background.crop((left, 0, left + front_w, height))
    base = front.resize((1, 1), Image.Resampling.BOX).getpixel((0, 0))
    dark = tuple(round(c * 0.35) for c in base)
    image = Image.new("RGB", (width, height), dark)
    image.paste(front, (front_left, 0))
    image = shade(image.convert("RGBA"), front_left)
    draw = ImageDraw.Draw(image)

    # Front: the e-book layout at the height of the paperback, from the top
    # of the trim, a little smaller; lines and the author keep the text
    # margin of the binding.
    k = px(TRIM_H + 2 * BLEED) / HEIGHT
    top = px(edge - BLEED)
    bottom = min(height - top - 150 * k, height - px(edge + case.safe))
    lines_w = px(TRIM_W - 2 * case.safe)
    draw_front(draw, book, front_left, front_right, lines_w, top, bottom, k, k * 0.94)

    # Spine: title and author, reading from bottom to top; the line shrinks
    # until it keeps clear of the top and the bottom edge.
    spine_w = spine_right - spine_left
    spine_text = f"{book.title}    {book.author}"
    longest = px(TRIM_H - 2 * max(case.safe, 0.5))
    size = round(spine_w * 0.42)
    spine_font = find_font(FONT_SEMIBOLD, size)
    while draw.textlength(spine_text, font=spine_font) > longest:
        size -= 2
        spine_font = find_font(FONT_SEMIBOLD, size)
    text_w = round(draw.textlength(spine_text, font=spine_font))
    strip = Image.new("RGBA", (text_w + 20, spine_w), (0, 0, 0, 0))
    spine_y = (spine_w - size * 4 / 3) / 2
    ImageDraw.Draw(strip).text((10, spine_y), spine_text, font=spine_font, fill=WHITE)
    strip = strip.rotate(90, expand=True)
    image.alpha_composite(strip, (spine_left, (height - strip.height) // 2))

    # Back: the text, then the author with photo above the barcode corner,
    # all clear of the hinge next to the spine.
    x0 = back_left + px(case.safe + 0.1)
    x1 = back_right - px(max(case.safe, case.hinge + 0.25))
    text_w = x1 - x0
    photo_h = px(1.45)
    barcode_top = height - px(edge + case.barcode_gap + BARCODE_H)
    author_top = barcode_top - px(0.25) - photo_h

    paragraphs = plain_paragraphs(BACK_TEXT)
    scale = 1.0
    while True:
        lead_font = find_font(FONT_SEMIBOLD, round(52 * scale))
        body_font = find_font(FONT_REGULAR, round(40 * scale))
        placed: list[tuple[float, str, ImageFont.FreeTypeFont, Colour]]
        placed = []
        cursor = float(px(edge + case.safe + 0.15))
        for index, (text, bold) in enumerate(paragraphs):
            last = index == len(paragraphs) - 1
            font = lead_font if bold or last else body_font
            fill = ACCENT if last else (WHITE if bold else LIGHT_GREY)
            for line in wrap_lines(draw, text, font, text_w):
                placed.append((cursor, line, font, fill))
                cursor += font.size * 1.36
            cursor += font.size * 0.7
        if cursor <= author_top:
            break
        if scale <= 0.7:
            raise SystemExit("the back cover text does not fit above the author")
        scale -= 0.05
    for line_y, line, font, fill in placed:
        draw.text((x0, line_y), line, font=font, fill=fill)

    author_x = x0
    if os.path.exists(AUTHOR_PHOTO):
        photo = Image.open(AUTHOR_PHOTO).convert("RGB")
        photo = photo.resize(
            (round(photo.width * photo_h / photo.height), photo_h),
            Image.Resampling.LANCZOS,
        )
        image.paste(photo, (x0, author_top))
        author_x = x0 + photo.width + px(0.2)
    small_font = find_font(FONT_REGULAR, 31)
    ay = float(author_top)
    for text, _ in plain_paragraphs(AUTHOR_TEXT):
        for line in wrap_lines(draw, text, small_font, x1 - author_x):
            draw.text((author_x, ay), line, font=small_font, fill=LIGHT_GREY)
            ay += small_font.size * 1.35
        ay += small_font.size * 0.5

    image.convert("RGB").save(output_path, "PDF", resolution=DPI, quality=95)
    print(
        f"{output_path}: {width} x {height} px, "
        f"{width / DPI:.4f} x {height / DPI:.4f} in, spine {spine:.4f} in, "
        f"edge {edge:.4f} in"
    )


if __name__ == "__main__":
    if len(sys.argv) == 5 and sys.argv[1] == "--wrap":
        make_wrap(int(sys.argv[2]), sys.argv[3], sys.argv[4])
    elif len(sys.argv) == 5 and sys.argv[1] == "--hardcover":
        make_hardcover(sys.argv[2], sys.argv[3], sys.argv[4])
    elif len(sys.argv) == 3:
        make_cover(sys.argv[1], sys.argv[2])
    else:
        raise SystemExit(
            "usage: make_cover.py BACKGROUND OUTPUT.jpg\n"
            "       make_cover.py --wrap PAGES BACKGROUND OUTPUT.pdf\n"
            "       make_cover.py --hardcover WIDTHxHEIGHT BACKGROUND OUTPUT.pdf"
        )
