#!/usr/bin/env python3
"""Draws the pictures of the mod as a front page of the Knox Knews, the newspaper of the game.

usage: python3 scripts/draw_pictures.py GAME FONTS OUTPUT

- GAME is the folder of the game. The paper, the masthead and the fold come from there.
- FONTS is a folder with OldStandard-Regular.ttf, OldStandard-Bold.ttf and OldStandard-Italic.ttf. The game's newspapers use the
  same typeface. It is free: https://github.com/google/fonts/tree/main/ofl/oldstandardtt
- OUTPUT is a folder. It gets preview.png for the Workshop, and poster.png and icon.png for the mod list.

photo.png lies beside this script. It is a picture from the game. The script needs Pillow.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

# Everything is drawn this many times larger and then scaled down, so the thin lines of the letters stay smooth.
FINENESS = 8
INK = (24, 23, 22)
RULE = (105, 105, 105)
PAPER = (225, 225, 225)
NAME = "Unofficial", "Project", "Zomboid", "Patch"


def main(game, fonts, output):
    print_media = game / "media/textures/printMedia"
    front = front_page(print_media, fonts)
    front.save(output / "preview.png", optimize=True)
    front.save(output / "poster.png", optimize=True)
    icon(fonts).save(output / "icon.png", optimize=True)


class Page:
    """A sheet on which all measures count in points of the finished picture."""

    def __init__(self, size, fonts):
        self.size, self.fonts = size, fonts
        self.sheet = Image.new("RGB", (size * FINENESS, size * FINENESS), PAPER)
        self.pen = ImageDraw.Draw(self.sheet)

    def finished(self):
        return self.sheet.resize((self.size, self.size), Image.LANCZOS)

    def typeface(self, style, size):
        return ImageFont.truetype(str(self.fonts / f"OldStandard-{style}.ttf"), round(size * FINENESS))

    def write(self, words, x, baseline, size, style="Bold", anchor="l", thicker=0.0):
        self.pen.text((x * FINENESS, baseline * FINENESS), words, INK, self.typeface(style, size), anchor + "s",
                      stroke_width=round(thicker * FINENESS))

    def bar(self, left, top, right, bottom, colour=INK):
        self.pen.rectangle([round(left * FINENESS), round(top * FINENESS), round(right * FINENESS) - 1, round(bottom * FINENESS) - 1], colour)

    def lay(self, picture, left, top):
        """Puts a picture with transparent parts on the sheet."""
        self.sheet.paste(picture.convert("RGB"), (round(left * FINENESS), round(top * FINENESS)), picture.getchannel("A"))

    def column(self, words, x, baseline, width, size, leading):
        """Small print, justified like the columns of the game's newspapers. It runs on until the page ends."""
        typeface, line = self.typeface("Regular", size), []
        for word in [*words.split(), None]:
            if word and typeface.getlength(" ".join([*line, word])) <= width * FINENESS:
                line.append(word)
                continue
            lengths = [typeface.getlength(part) for part in line]
            gap = (width * FINENESS - sum(lengths)) / max(len(line) - 1, 1) if word else typeface.getlength(" ")
            at = x * FINENESS
            for part, length in zip(line, lengths):
                self.pen.text((at, baseline * FINENESS), part, INK, typeface, "ls")
                at += length + gap
            line, baseline = [word], baseline + leading


def front_page(print_media, fonts):
    page = Page(512, fonts)
    stains = Image.open(print_media / "NewspaperPics/paper_stains_1.png").convert("RGB").rotate(90, expand=True)
    page.sheet.paste(Image.blend(page.sheet, ImageOps.fit(ImageOps.mirror(stains), page.sheet.size, Image.LANCZOS), .45))

    masthead = Image.open(print_media / "logos/kk.png").convert("RGBA")
    masthead = masthead.crop(masthead.getchannel("A").getbbox())
    masthead.thumbnail((236 * FINENESS, 60 * FINENESS), Image.LANCZOS)
    page.lay(masthead, 250 - masthead.width / FINENESS / 2, 12)
    page.write("July 9, 1993", 19, 40, 10.5)
    page.write("No. 913", 484, 40, 10.5, anchor="r")
    page.bar(17, 47, 486, 51.5)

    for number, word in enumerate(NAME):
        page.write(word, 14, 137 + number * 91.5, 108)

    page.lay(photo(184 * FINENESS, 124 * FINENESS), 302, 340)
    page.write("A survivor trying the patch near Ekron yesterday.", 302, 473.5, 8.2, "Italic", thicker=.13)
    stories(page)

    fold = Image.open(print_media / "NewspaperPics/KK_Gradient_1.png").convert("RGBA").crop((0, 100, 100, 200))
    page.lay(fold.resize((64 * FINENESS, 512 * FINENESS), Image.LANCZOS), 0, 0)
    for left, gray in (498, 150), (502.5, 205), (505.5, 140), (509, 40):      # the edges of the pages below
        page.bar(left, 0, 512, 512, (gray,) * 3)
    return page.finished()


def stories(page):
    for x in 154, 292:
        page.bar(x, 425, x + 1.4, 512, RULE)
    for x, baseline, headline in (
            (19, 435.5, ("Full hutch turns", "away chicken")),
            (161, 435.5, ("Grass removed", "from Ekron road")),
            (302, 491, ("Farms run smoothly,", "says server owner"))):
        for number, words in enumerate(headline):
            page.write(words, x, baseline + number * 14, 15.5)
    page.column("RIVERSIDE - A hutch that was full has turned away one more chicken. Until now, such a chicken was gone for good. "
                "This one stayed in the hands of its owner, who was told that the hutch is full.", 19, 462.5, 126, 8.6, 9.7)
    page.column("EKRON - A triangle of grass that had been lying on a road at the edge of a lawn is gone. Nobody could say who had "
                "left it there. Neighbors now look forward to a road without grass.", 161, 462.5, 126, 8.6, 9.7)


def photo(width, height):
    """The picture from the game, in the grays of a printed photo."""
    shot = Image.open(Path(__file__).with_name("photo.png")).convert("L").filter(ImageFilter.MedianFilter(3))
    shot = ImageOps.autocontrast(ImageOps.fit(shot, (width, height), Image.LANCZOS), cutoff=(1, .5))
    return shot.point(lambda light: round(20 + 215 * (light / 255) ** .62)).convert("RGBA")


def icon(fonts):
    page = Page(64, fonts)
    page.bar(5, 4, 59, 7)
    page.write("PZ", 32, 33, 35, anchor="m")
    page.write("Patch", 32, 50, 20.5, anchor="m")
    for top in 54, 57, 60:
        page.bar(5, top, 59, top + 1.2, (120, 119, 118))
    for x in range(5 * FINENESS):      # the fold
        shadow = 1 - .45 * (1 - x / (5 * FINENESS)) ** 1.6
        strip = x, 0, x + 1, page.sheet.height
        page.sheet.paste(page.sheet.crop(strip).point(lambda light: round(light * shadow)), strip)
    page.bar(62.6, 0, 64, 64, (120, 120, 120))
    return page.finished()


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*map(Path, sys.argv[1:]))
