"""Checks the texts about the mod: the pages in Markdown, and the description for the Steam Workshop.

The table in README.md needs a row for each fix. The description has the same table in a shorter form, because Steam takes 8,000 bytes at
most. It is only complete again when a new version gets ready for the Workshop. check_mod.py calls check() from here.
"""
import re

MARKDOWN = ("README.md", "CONTRIBUTING.md", "LICENSE.md")
REPORT = re.compile(r"https://theindiestone\.com/forums/topic/(\d+)-x/")

MOST_BYTES = 8000
# The game's uploader adds these two lines to the description. A number on the Workshop has ten digits.
ADDED_LINES = "\n\nWorkshop ID: 0000000000\nMod ID: UnofficialProjectZomboidPatch"
# The two lines land beside the picture of the license, because its table stays open.
LICENSE = re.compile(r"\[table\]\[tr\]\[td\]\[url=https://theindiestone\.com/forums/topic/103789-mod-permissions/\].*\[/url\]\[/td\]\[td\]")


def check(repository, mod, report):
    """Reports through report(label, is_right, detail)."""
    pages = {name: (repository / name).read_text("utf-8") for name in MARKDOWN}
    dead_links = [f"{name}: {link}" for name in pages for link in find_dead_links(repository, pages, name)]
    report("the links in the Markdown files lead to a file or a heading", not dead_links, str(dead_links))

    rows = [line for line in pages["README.md"].splitlines() if line.startswith("| ") and "(mod/UnofficialProjectZomboidPatch/42/media/" in line]
    rows = [row for row in rows if row.count(" | ") == 4]
    fix_files = [path for path in sorted((mod / "42/media").rglob("*")) if is_fix(path)]
    without_row = [path.name for path in fix_files if sum(f"]({path.relative_to(repository).as_posix()})" in row for row in rows) != 1]
    report("the table in README.md has one row for each fix", not without_row and len(rows) == len(fix_files), str(without_row))

    info = dict(line.split("=", 1) for line in (mod / "42/mod.info").read_text("utf-8").splitlines())
    versions = re.search(r"^- \*\*Version:\*\* (\S+) .*, for version (\S+) of the game$", pages["README.md"], re.M)
    report("README.md has the versions from mod.info", versions and versions.groups() == (info["modversion"], info["versionMin"]), str(versions))
    check_description((repository / "workshop/description.txt").read_text("utf-8").rstrip("\n"), REPORT.findall("\n".join(rows)), len(rows), report)


def is_fix(path):
    return path.suffix == ".xml" or path.suffix == ".lua" and path.stem not in ("Switches", "AnimationSwitches")


def find_dead_links(repository, pages, name):
    for link in re.findall(r"\]\((?!https?://)([^)]+)\)", pages[name]):
        file, _, heading = link.partition("#")
        file = file or name
        if not (repository / file).exists():
            yield link
        elif heading and heading not in map(to_anchor, re.findall(r"^#+ (.+)$", pages.get(file, ""), re.M)):
            yield link


def to_anchor(heading):
    """The name that GitHub gives a heading."""
    return re.sub(r"[^\w\- ]", "", heading.lower()).replace(" ", "-")


def check_description(description, reports, row_count, report):
    text = description + ADDED_LINES
    size = len(text.encode())
    # A browser sends each line break as two bytes, and the game's uploader as one.
    size_in_browser = size + text.count("\n")
    report("the description has only plain letters, because the game's uploader can't handle others", description.isascii())
    report(f"the description isn't longer than Steam allows: {size} of {MOST_BYTES} bytes", size <= MOST_BYTES)
    if size_in_browser > MOST_BYTES:
        print(f"     In a browser, it has {size_in_browser} bytes, so Steam refuses it there. Send it with the game's uploader.")
    report("the description ends with the license", bool(LICENSE.fullmatch(description.rpartition("\n")[2])))
    report("the tags of the description are closed", not find_open_tags(description + "[/td][/tr][/table]"), str(find_open_tags(description)))
    unknown = set(REPORT.findall(description)) - set(reports)
    report("the description links only to reports that README.md has too", not unknown, str(unknown))
    # The head of the table and the license have a row each.
    count = description.count("[tr]") - 2
    if count != row_count:
        print(f"     The description has {count} of the {row_count} bugs in README.md. Complete it before the next upload to the Workshop.")


def find_open_tags(text):
    open_tags = []
    for closes, tag in re.findall(r"\[(/?)(\w+)[^\]]*\]", text):
        if not closes:
            open_tags.append(tag)
        elif not open_tags or open_tags.pop() != tag:
            return [f"[/{tag}] closes nothing"]
    return open_tags
