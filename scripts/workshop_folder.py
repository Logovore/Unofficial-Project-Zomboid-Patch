#!/usr/bin/env python3
"""Puts together the folder that the game's own uploader for the Steam Workshop takes, and checks it by the uploader's rules.

usage: python3 scripts/workshop_folder.py OUTPUT [UPLOADED [PLACE]]

OUTPUT must not exist yet. In the folder Zomboid/Workshop, it has to be called "Unofficial Project Zomboid Patch". While Steam is
running, the game also loads the mod from there, before it looks in Zomboid/mods. The folder gets:

- workshop.txt: the title, the description, the tags, and who can see the page
- preview.png: the picture on the Workshop
- Contents/mods: the mod
- Change note.txt: what is new. The uploader doesn't read it, so paste it there after a click on "Edit Change Notes"
- update.vdf, only with PLACE: the same upload for SteamCMD, Valve's own command line tool. It has the change note in it, and it leaves
  the title, the tags, the picture, and who can see the page as they are on Steam. SteamCMD can't change tags, so new tags need the
  game's uploader

UPLOADED is the folder that was uploaded last. The game has written into its workshop.txt which page on Steam belongs to the mod, and who
can see it, and OUTPUT takes over both. Without UPLOADED, the next upload makes a second page.

PLACE is the whole path that OUTPUT will have on the computer that uploads it. There, sign in to SteamCMD, and type:
workshop_build_item "PLACE\\update.vdf"

Each upload replaces the text on the page. So if somebody has changed the text on Steam, bring it back into workshop/description.txt
first.

The rules are those of zombie.core.znet.SteamWorkshopItem and media/WorkshopTags.txt in the game, version 42.23.0. Needs Python 3.10 or
later.
"""
import re
import shutil
import struct
import sys
from pathlib import Path

import check_mod
import check_texts

REPOSITORY = Path(__file__).resolve().parent.parent
MOD = REPOSITORY / "mod" / "UnofficialProjectZomboidPatch"
PAGE = REPOSITORY / "workshop"

TITLE = "Unofficial Project Zomboid Patch"
TAGS_FOR_ALL = {"Build 42", "QoL"}
# Players search with these tags, so each category of the description brings its own. The game has no tag that fits a None.
TAG_BY_CATEGORY = {
    "Animals": "Animals",
    "Characters and combat": None,
    "Crafting": "Items",
    "Farming": "Farming",
    "Food": "Food",
    "Foraging": "Skills",
    "Loot": "Items",
    "Multiplayer": "Multiplayer",
    "Performance": None,
    "Vehicles": "Vehicles",
    "Windows and menus": "Interface",
    "World": None,
}
# For the first upload. After that, the folder that was uploaded says it.
VISIBILITY = "public"

KNOWN_TAGS = """Build 40;Build 41;Build 42;Animals;Audio;Balance;Building;Clothing/Armor;Farming;Food;Framework;Hardmode;
Interface;Items;Language/Translation;Literature;Map;Military;Misc;Models;Multiplayer;Pop Culture;Realistic;Silly/Fun;Skills;
Textures;Traits;Vehicles;QoL;WIP;Weapons""".replace("\n", "").split(";")
REFUSED_ENDINGS = (".exe", ".dll", ".bat", ".app", ".dylib", ".sh", ".so", ".zip")
PREVIEW_SIZES = ((256, 256), (512, 512))
MOST_PREVIEW_BYTES = 1024000

# The number of Project Zomboid on Steam.
GAME_ID = "108600"
UPDATE_KEYS = ["appid", "publishedfileid", "contentfolder", "description", "changenote"]


def main():
    if len(sys.argv) not in (2, 3, 4):
        sys.exit(__doc__)
    folder = Path(sys.argv[1])
    page = read_page(Path(sys.argv[2])) if len(sys.argv) > 2 else {}
    make(folder, page)
    if len(sys.argv) == 4:
        write_update(folder, page["id"], sys.argv[3])
    problems = find_problems(folder)
    for problem in problems:
        print("PROBLEM:", problem)
    files = [path for path in folder.rglob("*") if path.is_file()]
    print(f"{len(files)} files, {sum(path.stat().st_size for path in files)} bytes, {len(problems)} problems")
    sys.exit(bool(problems))


def read_page(uploaded):
    """The number of the page on Steam, and who can see it."""
    lines = (uploaded / "workshop.txt").read_text("utf-8").splitlines()
    page = dict(line.split("=", 1) for line in lines if line.startswith(("id=", "visibility=")))
    if not page.get("id"):
        sys.exit(f"{uploaded / 'workshop.txt'} has no id, so nobody has uploaded this folder yet. Leave UPLOADED out for the first upload.")
    return page


def make(folder, page):
    folder.mkdir(parents=True)
    description = read_text("description.txt")
    lines = ["version=1"] + ([f"id={page['id']}"] if page else []) + [f"title={TITLE}"]
    lines += [f"description={line}" for line in description.split("\n")]
    lines += ["tags=" + ";".join(find_tags(find_categories())), f"visibility={page.get('visibility', VISIBILITY)}"]
    (folder / "workshop.txt").write_text("\n".join(lines) + "\n", "utf-8", newline="\n")
    shutil.copytree(MOD, folder / "Contents" / "mods" / MOD.name)
    shutil.copyfile(PAGE / "change_note.txt", folder / "Change note.txt")
    if (PAGE / "preview.png").exists():
        shutil.copyfile(PAGE / "preview.png", folder / "preview.png")


def read_text(name):
    return (PAGE / name).read_text("utf-8").rstrip("\n")


def find_categories():
    return {category for category, _ in check_texts.read_short_list(read_text("description.txt"))}


def find_tags(categories):
    tags = TAGS_FOR_ALL | {TAG_BY_CATEGORY.get(category) for category in categories}
    return [tag for tag in KNOWN_TAGS if tag in tags]


def write_update(folder, page_id, place):
    """Writes the file for SteamCMD. Steam keeps whatever the file doesn't name."""
    description = read_text("description.txt") + check_texts.ADDED_LINES.format(page_id)
    values = GAME_ID, page_id, place + r"\Contents", description, read_text("change_note.txt")
    lines = [f'\t"{key}"\t"{to_curly_quotes(value)}"' for key, value in zip(UPDATE_KEYS, values, strict=True)]
    (folder / "update.vdf").write_text("\n".join(['"workshopitem"', "{", *lines, "}", ""]), "utf-8", newline="\n")


def to_curly_quotes(text):
    """For SteamCMD, a value ends at the next straight quotation mark, even if there is a backslash in front of it."""
    return re.sub(r'"([^"\n]*)"', "\u201c\\1\u201d", text)


def find_problems(folder):
    """What the uploader would refuse, and what would look wrong on Steam."""
    problems = [f"The category {category} is missing in TAG_BY_CATEGORY. Add it with the tag that fits, or with None."
                for category in find_categories() - TAG_BY_CATEGORY.keys()]
    tags = {tag for tag in TAG_BY_CATEGORY.values() if tag} | TAGS_FOR_ALL
    problems += [f"The game doesn't know the tag {tag}." for tag in tags - set(KNOWN_TAGS)]
    check_texts.check(REPOSITORY, MOD, check_mod.HELPERS, lambda label, is_right, detail="":
                      is_right or problems.append(f"This isn't true: {label}. {detail}"))

    preview = folder / "preview.png"
    if not preview.exists():
        problems.append("workshop/preview.png is missing. You can play with the mod, but the uploader needs the picture.")
    elif preview.stat().st_size > MOST_PREVIEW_BYTES or read_png_size(preview) not in PREVIEW_SIZES:
        problems.append(f"preview.png has to be a PNG of 256 x 256 or 512 x 512 pixels and at most {MOST_PREVIEW_BYTES} bytes.")

    update = folder / "update.vdf"
    if update.exists():
        values = dict(re.findall(r'^\t"(\w+)"\t"([^"]*)"$', update.read_text("utf-8"), re.M))
        if list(values) != UPDATE_KEYS:
            problems.append("SteamCMD can't read update.vdf. Look for a single quotation mark in a line of description.txt or change_note.txt.")
        elif len(values["description"].encode()) > check_texts.MOST_BYTES:
            problems.append("The description in update.vdf is longer than Steam allows, because each curly quotation mark has three bytes.")

    contents = folder / "Contents"
    problems += [f"The game refuses {path.relative_to(folder)}." for path in contents.rglob("*") if path.name.endswith(REFUSED_ENDINGS)]
    if not re.search(r"^id=\w+$", (contents / "mods" / MOD.name / "42" / "mod.info").read_text("utf-8"), re.M):
        problems.append("mod.info has no ID.")
    return problems


def read_png_size(path):
    """Its width and height, or None if it isn't a PNG."""
    start = path.read_bytes()[:24]
    return struct.unpack(">II", start[16:]) if start.startswith(b"\x89PNG\r\n\x1a\n") else None


if __name__ == "__main__":
    main()
