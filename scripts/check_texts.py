"""Checks the texts about the mod: the pages in Markdown, and the description and the change note for the Steam Workshop.

README.md has the full list of the bugs, with one row for each fix. The description has only their names, in the same categories, so that
nobody has to maintain two full lists. check_mod.py and workshop_folder.py call check() from here.
"""
import re

MARKDOWN = ("README.md", "CONTRIBUTING.md", "LICENSE.md")
README_ON_GITHUB = "https://github.com/Logovore/Unofficial-Project-Zomboid-Patch#"

MOST_BYTES = 8000
# The game's uploader adds these two lines to the description. The first one gets the number of the page.
ADDED_LINES = "\n\nWorkshop ID: {}\nMod ID: UnofficialProjectZomboidPatch"
# The two lines land beside the picture of the license, because its table stays open.
LICENSE = re.compile(r"\[table\]\[tr\]\[td\]\[url=https://theindiestone\.com/forums/topic/103789-mod-permissions/\].*\[/url\]\[/td\]\[td\]")


def check(repository, mod, helpers, report):
    """helpers are the names of the Lua files that aren't fixes. Reports through report(label, is_right, detail)."""
    pages = {name: (repository / name).read_text("utf-8") for name in MARKDOWN}
    dead_links = [f"{name}: {link}" for name in pages for link in find_dead_links(repository, pages, name)]
    report("the links in the Markdown files lead to a file or a heading", not dead_links, str(dead_links))

    rows = [line for line in pages["README.md"].splitlines() if is_row(line)]
    fix_files = {path.relative_to(repository).as_posix() for path in (mod / "42/media").rglob("*") if is_fix(path, helpers)}
    # Some bugs need two files.
    linked = [link for row in rows for link in re.findall(r"\]\((mod/[^)]+)\)", row)]
    wrong = sorted(fix_files ^ set(linked)) + [link for link in set(linked) if linked.count(link) > 1]
    report("the full list in README.md has one row for each fix", not wrong, str(wrong))

    info = dict(line.split("=", 1) for line in (mod / "42/mod.info").read_text("utf-8").splitlines())
    versions = re.search(r"^- \*\*Version:\*\* (\S+) .*, for version (\S+) of the game$", pages["README.md"], re.M)
    report("README.md has the versions from mod.info", versions and versions.groups() == (info["modversion"], info["versionMin"]), str(versions))
    check_description((repository / "workshop/description.txt").read_text("utf-8").rstrip("\n"), pages["README.md"], report)
    change_note = (repository / "workshop/change_note.txt").read_text("utf-8")
    report("change_note.txt is about the version from mod.info", change_note.startswith(f"{info['modversion']}: "), change_note[:40])


def is_row(line):
    """Whether the line is a bug in the full list."""
    return line.startswith("| ") and line.count(" | ") == 4 and "(mod/UnofficialProjectZomboidPatch/42/media/" in line


def is_fix(path, helpers):
    return path.suffix == ".xml" or path.suffix == ".lua" and path.stem not in helpers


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


def check_description(description, readme, report):
    text = description + ADDED_LINES.format("0123456789")
    # A browser sends each line break as two bytes. The game's uploader sends one, but the text should fit on Steam's web page too.
    size = len(text.encode()) + text.count("\n")
    report("the description has only plain letters, because the game's uploader can't handle others", description.isascii())
    report(f"the description isn't longer than Steam allows: {size} of {MOST_BYTES} bytes", size <= MOST_BYTES)
    report("the description ends with the license", bool(LICENSE.fullmatch(description.rpartition("\n")[2])))
    report("the tags of the description are closed", not find_open_tags(description + "[/td][/tr][/table]"), str(find_open_tags(description)))
    lists = re.findall(r"^\[list\]\n(.*?)\n\[/list\]$", description, re.M | re.S)
    without_bullet = [line for lines in lists for line in lines.split("\n") if not line.startswith("[*]")]
    report("each line of a list starts with [*], because Steam drops the line breaks otherwise", not without_bullet, str(without_bullet))

    headings = [to_anchor(heading) for heading in re.findall(r"^#+ (.+)$", readme, re.M)]
    links = re.findall(re.escape(README_ON_GITHUB) + r"([^\]]+)\]", description)
    report("the description links to a heading of README.md", links and set(links) <= set(headings), str(links))

    full_list = list(read_full_list(readme))
    short_list = list(read_short_list(description))
    differences = [f"only in README.md: {bug}" for bug in full_list if bug not in short_list]
    differences += [f"only in description.txt: {bug}" for bug in short_list if bug not in full_list]
    report("the description has the same bugs as README.md, in the same order", full_list and full_list == short_list,
           "; ".join(differences) or "only the order is different")


def read_full_list(readme):
    """The category and the name of each bug in README.md."""
    category = None
    for line in readme.splitlines():
        if line.startswith("### "):
            category = line.removeprefix("### ")
        elif is_row(line):
            # The uploader can't handle the degree sign.
            yield category, line.removeprefix("| ").split(" | ")[0].replace("°", "")


def read_short_list(description):
    """The category and the name of each bug in the description. Only the categories have small headings there."""
    category = None
    for line in description.splitlines():
        if line.startswith(("[h2]", "[h3]")):
            category = line[4:-5] if line.startswith("[h3]") else None
        elif line.startswith("[*]") and category:
            yield category, line.removeprefix("[*]")


def find_open_tags(text):
    open_tags = []
    for closes, tag in re.findall(r"\[(/?)(\w+)[^\]]*\]", text):
        if not closes:
            open_tags.append(tag)
        elif not open_tags or open_tags.pop() != tag:
            return [f"[/{tag}] closes nothing"]
    return open_tags
