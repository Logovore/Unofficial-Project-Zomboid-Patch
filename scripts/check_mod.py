#!/usr/bin/env python3
"""Checks the mod without starting the game.

usage: python3 scripts/check_mod.py GAME [FIX ...] [--all-lines] [--accept]

GAME         the game's folder, with projectzomboid.jar and media in it. It is only read.
FIX          the name of a fix, such as FullHutch. Without a name, this script checks the whole mod.
--all-lines  shows every line of the checks. Without it, you see only what is wrong, and in the last line how much was checked.
--accept     saves the game's functions as they are now, for the fixes that you name. Look at the fixes first.

The checks run the game's own Lua files in the game's own Lua interpreter. Each fix has a file in scripts/checks, and that file runs three
times: without the mod, with the fix, and with the fix switched off. Without the fix it has to find the bug, and with the fix the bug has
to be gone. A check that no longer finds the bug means that the game has repaired it.

Needs Python 3.10 or later, and version 22 or later of the Java Development Kit. The type check also needs EmmyLua, see check_lua.py.
"""
import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ElementTree
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import check_animations
import check_lua
import check_texts
import game_map

SCRIPTS = Path(__file__).resolve().parent
REPOSITORY = SCRIPTS.parent
MOD = REPOSITORY / "mod" / "UnofficialProjectZomboidPatch"
MOD_MEDIA = MOD / "42" / "media"
MOD_LUA = MOD_MEDIA / "lua"
CHECKS = SCRIPTS / "checks"
# The game's own code calls Path.resolve(String, String...) when it looks for the files of a mod. Java 21 doesn't have it.
OLDEST_JAVA = 22
GAME_FUNCTIONS = SCRIPTS / "game_functions.json"
PREFIX = "UnofficialProjectZomboidPatch"

FIX_RUNS = ("without the mod", "with the fix", "with the fix off")
# WholeMod.lua loads all files in the mod's folder media/lua together.
WHOLE_MOD_RUNS = ("single-player", "server", "client")
# These files aren't fixes. The checks of the fixes that use them look at them, too.
HELPERS = {"Switches", "AnimationSwitches", "LootTables", "RecipeInputs"}
# These fixes mainly make the game harder or easier, so the player decides.
OFF_BY_DEFAULT = {"GeneratorLoad", "HelicopterVisits"}

# The game's own files ask for these, but it has no such files.
MISSING_IN_THE_GAME = {"MISSING ISUI/ISVehicleMenu"}

failures = []
# A check that loses some of its results still passes, so the last line has their number.
check_count = result_count = 0
all_lines = False


def main():
    global all_lines
    arguments = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    arguments.add_argument("game", type=Path)
    arguments.add_argument("fixes", nargs="*")
    arguments.add_argument("--all-lines", action="store_true")
    arguments.add_argument("--accept", action="store_true")
    options = arguments.parse_args()
    all_lines = options.all_lines
    game = options.game.resolve()
    for needed in ("projectzomboid.jar", "media/lua", "media/scripts", game_map.MAP):
        if not (game / needed).exists():
            sys.exit(f"The game's folder has no {needed}: {game}")
    for program in ("java", "javac", "javap"):
        if not shutil.which(program):
            sys.exit(f"The program {program} is missing. It is part of the Java Development Kit.")
    java_version = read_java_version()
    if java_version < OLDEST_JAVA:
        sys.exit(f"The game's own code needs version {OLDEST_JAVA} or later of the Java Development Kit. Yours is version {java_version}.")
    known_fixes = sorted(path.stem for path in CHECKS.glob("*.lua"))
    unknown = sorted(set(options.fixes) - set(known_fixes) - set(read_game_functions()))
    if unknown:
        sys.exit(f"No check has the name {', '.join(unknown)}. The names are: {', '.join(known_fixes)}")
    if options.accept:
        if not options.fixes:
            sys.exit("--accept needs the names of the fixes that you have looked at.")
        accept_game_functions(game, options.fixes)
        return

    if not options.fixes:
        print_heading("The mod's files")
        check_mod_info()
        check_switches()
        problems, looked_at = check_lua.check(MOD_LUA, game)
        report(f"the Lua follows the coding rules, and its annotations fit: {looked_at}", not problems, "\n".join(["", *problems]))
        check_coding_standards()
        if "Without EmmyLua" in looked_at:
            print("INFO EmmyLua or Umbrella isn't there, so nobody has checked the types")
        print_heading("The animations")
        check_animations.check(MOD_MEDIA, game / "media", report)
        print_heading("The texts")
        check_texts.check(REPOSITORY, MOD, HELPERS, report)
    print_heading("The game's functions that the fixes rely on")
    check_queued_actions()
    check_game_functions(game, options.fixes)
    print_heading("The fixes, on the game's own code")
    run_checks(game, options.fixes or known_fixes)
    print(f"FAILURES: {len(failures)} of {check_count} checks, with {result_count} results")
    sys.exit(bool(failures))


def read_java_version():
    # A computer with settings for Java in the environment gets a line about them first.
    answer = subprocess.run(["javac", "-version"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    return int(re.search(r"^javac (\d+)", answer, re.M)[1])


def print_heading(heading):
    if all_lines:
        print(heading)


def report(label, is_right, detail="", results=1):
    global check_count, result_count
    check_count += 1
    result_count += results
    if not is_right:
        failures.append(label)
    if all_lines or not is_right:
        print(("PASS " if is_right else "FAIL ") + label + (f"   {detail}" if detail and not is_right else ""))


# ---------------------------------------------------------------- the mod's files
def check_mod_info():
    lines = (MOD / "42" / "mod.info").read_text("utf-8").splitlines()
    info = dict(line.split("=", 1) for line in lines if "=" in line)
    report("mod.info: each line is one setting", len(info) == len(lines) and all(info.values()), str(lines))
    report("mod.info: the mod's ID is the one that saves know it by", info.get("id") == PREFIX, info.get("id"))
    missing = [name for name in (info.get("icon"), info.get("poster")) if name and not (MOD / "42" / name).exists()]
    report("mod.info: its pictures are there", not missing, str(missing))


def check_switches():
    """Each fix has a switch in the sandbox settings, with a name and an explanation."""
    lua = {path: path.read_text("utf-8") for path in MOD_MEDIA.rglob("*.lua")}
    used = set(re.findall(r'Switches\.isOn\("(\w+)"\)', "".join(lua.values())))
    animations = next(text for path, text in lua.items() if path.stem == "AnimationSwitches")
    used |= set(re.findall(r'^    (\w+) = "\w+",$', animations, re.M))
    other_mods = next(text for path, text in lua.items() if path.stem == "Switches")
    named = set(re.findall(r'^    (\w+) = \{', other_mods, re.M))

    blocks = re.findall(rf"^option {PREFIX}\.(\w+)\n\{{\n(.*?)^\}}", (MOD_MEDIA / "sandbox-options.txt").read_text("utf-8"), re.M | re.S)
    options = {name for name, _ in blocks}
    report("each switch that a fix asks for is in sandbox-options.txt, and the other way around", used == options, str(sorted(used ^ options)))
    report("Switches.lua names only fixes that exist", named <= options, str(sorted(named - options)))
    wrong = [name for name, block in blocks if block.split() != ["type", "=", "boolean,", "default", "=", "false," if name in OFF_BY_DEFAULT else "true,",
                                                                "page", "=", f"{PREFIX},", "translation", "=", f"{PREFIX}_{name},"]]
    report("each switch stands on the mod's own page and is on by default, except the ones that change the difficulty",
           not wrong and OFF_BY_DEFAULT <= options, str(wrong))
    texts = json.loads((MOD_LUA / "shared/Translate/EN/Sandbox.json").read_text("utf-8"))
    expected = {f"Sandbox_{PREFIX}"} | {f"Sandbox_{PREFIX}_{name}{ending}" for name in options for ending in ("", "_tooltip")}
    report("each switch has a name and an explanation", set(texts) == expected and all(texts.values()), str(sorted(set(texts) ^ expected)))
    with_percent = [name for name, text in texts.items() if "%" in text]
    report("no text has a percent sign, because the game takes it for the start of a placeholder", not with_percent, str(with_percent))
    unchecked = [path.stem for path in lua if path.stem not in HELPERS and not (CHECKS / f"{path.stem}.lua").exists()]
    report("each fix has a check in scripts/checks", not unchecked, str(unchecked))


def check_coding_standards():
    """What the description on Steam promises about the code, as far as check_lua.py doesn't look at it."""
    replaced, colliding = [], []
    for path in sorted(MOD_MEDIA.rglob("*.lua")):
        text = path.read_text("utf-8")
        own_tables = re.findall(r"^local (\w+) = \{\}$", text, re.M)
        for table, name in re.findall(r"^ *function (?:(\w+)[.:])?(\w+)\(", text, re.M):
            function = f"{table}.{name}" if table else name
            original = re.search(rf"^ *local (\w+) = {re.escape(function)}$", text, re.M)
            is_original_used = original and len(re.findall(rf"\b{original[1]}\b", text)) > 1
            # RaceCarRadio.lua adds a function that the game lacks, so there is no original.
            is_missing_in_the_game = f"if {function} or " in text
            if table not in own_tables and not is_original_used and not is_missing_in_the_game:
                replaced.append(f"{path.stem}: {function}")
        for constant in re.findall(r"^ *_G\[([\w.]+)\]", text, re.M):
            value = re.search(rf'^(?:local )?{re.escape(constant)} = "(\w+)"$', text, re.M)
            if not value or not value[1].startswith(f"{PREFIX}_"):
                colliding.append(f"{path.stem}: {constant}")
    report("a fix that changes a function of the game keeps the original and uses it", not replaced, str(replaced))
    report("each global name starts with the mod's name, so that it can't collide with other mods", not colliding, str(colliding))


# ---------------------------------------------------------------- the game's functions
def read_game_functions():
    return json.loads(GAME_FUNCTIONS.read_text("utf-8"))["functions"]


def check_queued_actions():
    """The game wouldn't complain about a misspelled name in QueuedActions.lua, and the queue would still drop that action."""
    lua = (MOD_LUA / "shared" / PREFIX / "QueuedActions.lua").read_text("utf-8")
    listed = re.findall(r'"(\w+)"', re.search(r"^local waitingActions = \{(.*?)^\}", lua, re.M | re.S)[1])
    known = {name for functions in read_game_functions()["QueuedActions"].values() for name in functions}
    missing = [name for name in listed if not {f"{name}:isValid", f"{name}:complete"} <= known]
    report(f"{GAME_FUNCTIONS.name} has the functions of each action that QueuedActions.lua names", listed and not missing, str(missing))


def check_game_functions(game, fixes):
    """When an update changes a function that a fix wraps or counts on, somebody has to look at the fix again."""
    known = read_game_functions()
    current = get_current_functions(game, known)
    for fix, functions in known.items():
        if fixes and fix not in fixes:
            continue
        changed = [f"{file} {name}" for file, names in functions.items() for name, fingerprint in names.items()
                   if fingerprint != current[file].get(name)]
        count = sum(map(len, functions.values()))
        report(f"{fix}: {count} function{'s' * (count != 1)} as before", not changed,
               f"The game has changed these. Look at the fix again, and then run this script with {fix} --accept: {', '.join(changed)}")


def accept_game_functions(game, fixes):
    data = json.loads(GAME_FUNCTIONS.read_text("utf-8"))
    current = get_current_functions(game, data["functions"])
    for fix in fixes:
        for file, names in data["functions"].get(fix, {}).items():
            for name in names:
                if name not in current[file]:
                    sys.exit(f"The game has no function {name} in {file}. Correct the name for {fix} in {GAME_FUNCTIONS.name}.")
                names[name] = current[file][name]
        print(f"Saved the game's functions for {fix}.")
    GAME_FUNCTIONS.write_text(json.dumps(data, indent=4) + "\n", "utf-8")


def get_current_functions(game, known):
    """The fingerprints of all functions in the files and classes that the fixes rely on."""
    files = sorted({file for functions in known.values() for file in functions})
    with ThreadPoolExecutor() as pool:
        return dict(zip(files, pool.map(lambda file: get_fingerprints(game, file), files)))


def get_fingerprints(game, file):
    functions = read_lua_functions(game / "media" / "lua" / file) if file.endswith(".lua") else read_java_methods(game, file)
    return {name: hashlib.sha256(code.encode()).hexdigest()[:12] for name, code in functions.items()}


def read_lua_functions(path):
    """The named functions of a Lua file, without spaces and comments."""
    if not path.exists():
        return {}
    words = [match[0] for match in check_lua.TOKENS.finditer(path.read_text("utf-8", "replace"))
             if match.lastgroup not in ("space", "comment") and not match[0].startswith("--")]
    functions = {}
    for start, word in enumerate(words):
        if word != "function":
            continue
        name_start, name_end = start + 1, words.index("(", start)
        if name_start == name_end and start > 0 and words[start - 1] == "=":
            name_start = name_end = start - 1
            while name_start > 1 and words[name_start - 2] in (".", ":"):
                name_start -= 2
            name_start -= 1
        name = "".join(words[name_start:name_end])
        depth, end = 0, start
        while end == start or depth > 0:
            depth += (words[end] in ("function", "if", "do", "repeat")) - (words[end] in ("end", "until"))
            end += 1
        if name:
            functions[name] = " ".join(words[start:end])
    return functions


def read_java_methods(game, name):
    """The methods of a Java class, without the numbers that change whenever another method does. Methods with the same name count as one."""
    listing = subprocess.run(["javap", "-c", "-p", "-cp", str(game / "projectzomboid.jar"), name], capture_output=True, text=True, encoding="utf-8").stdout
    methods = {}
    for found in re.finditer(r"^  (\S[^\n]*?)([\w$<>]+)\(([^\n]*)\n    Code:\n(.*?)(?=^$|\Z)", listing, re.M | re.S):
        lines = [re.sub(r"^\s*\d+: |#\d+(?:,\s*\d+)?", "", line).strip() for line in found[4].splitlines()]
        lines = [re.sub(r"^((?:if\w*|goto)\w*).*", r"\1", line).replace("ldc_w", "ldc") for line in lines if not line.isdigit()]
        methods[found[2]] = methods.get(found[2], "") + "\n".join([found[1] + found[3], *lines])
    return methods


# ---------------------------------------------------------------- the Lua checks
def run_checks(game, fixes):
    with tempfile.TemporaryDirectory() as scratch, ThreadPoolExecutor(max_workers=4) as pool:
        scratch = Path(scratch)
        subprocess.run(["javac", "-nowarn", "-d", str(scratch), str(SCRIPTS / "LuaHost.java")], check=True, stderr=subprocess.DEVNULL)
        (scratch / "game_data.lua").write_text(get_game_data(game), "utf-8")
        results = {fix: [(run, pool.submit(run_check, game, scratch, fix, run)) for run in get_runs(fix)] for fix in fixes}
        for fix, runs in results.items():
            report_check(fix, [(run, future.result()) for run, future in runs])


def get_runs(fix):
    if fix == "Switches":
        return ("with the fix",)
    return WHOLE_MOD_RUNS if fix == "WholeMod" else FIX_RUNS


def run_check(game, scratch, fix, run):
    """Returns the lines that a check has written, and whether it got to its end."""
    side = run if fix == "WholeMod" else ""
    # A dedicated server has no client files.
    parts = ("shared", "server") if side == "server" else ("shared", "client", "server")
    folders = ";".join(str(root / part) for part in parts for root in (game / "media" / "lua", MOD_LUA))
    start = scratch / f"{fix} {run}.lua"
    fix_file = next(MOD_MEDIA.rglob(f"{fix}.lua"), None)
    mod_files = [f"{part}/{path.relative_to(MOD_LUA / part).as_posix()}" for part in parts for path in sorted((MOD_LUA / part).rglob("*.lua"))]
    start.write_text("\n".join([
        f'FIX, RUN = "{fix}", "{"with the fix" if side else run}"',
        f'WHOLE_MOD_SIDE = "{side}"',
        f'TOOLS, MOD_LUA = "{SCRIPTS.as_posix()}", "{MOD_LUA.as_posix()}"',
        f'FIX_FILE = "{fix_file.as_posix() if fix_file else ""}"',
        f"MOD_FILES = {to_lua_list(mod_files)}",
    ]) + "\n", "utf-8")
    files = [scratch / "game_data.lua", start, SCRIPTS / "stand_ins.lua", CHECKS / f"{fix}.lua"]
    # The game unpacks a library into the folder for temporary files. If two runs did that in the same folder at the same moment, Java could crash.
    own_folder = scratch / f"{fix} {run}"
    own_folder.mkdir()
    # Each run is short, so Java shouldn't spend several processors on making its code faster and on cleaning up its memory.
    command = ["java", "-XX:TieredStopAtLevel=1", "-XX:+UseSerialGC", "-Djava.awt.headless=true", f"-Djava.io.tmpdir={own_folder}", "-cp", str(scratch),
               "LuaHost", str(game / "projectzomboid.jar"), folders, *map(str, files)]
    # The interpreter loads its own standard library from the folder that it is started in. The game finds no files there if "media" is a link.
    done = subprocess.run(command, cwd=(game / "media").resolve().parent, capture_output=True, text=True, encoding="utf-8", timeout=900)
    lines = done.stdout.splitlines()
    if done.returncode != 0:
        # Java writes the first line when the computer has settings for it in the environment. The game writes the second one for each piece of
        # clothing, because there is no screen that needs its model.
        error = [line for line in done.stderr.splitlines() if not line.startswith(("Picked up ", "Failed to load ClothingItem: "))]
        lines.append("FAIL the check stops with an error   " + "\n".join(error[-12:]))
    return lines


def report_check(fix, runs):
    counts, wrong, result_total = [], [], 0
    for run, lines in runs:
        results = [line for line in lines if line.startswith(("PASS ", "FAIL ", "MISSING ")) and line not in MISSING_IN_THE_GAME]
        counts.append(f"{len(results)} {run}")
        result_total += len(results)
        wrong += [f"{run}: {line}" for line in results if not line.startswith("PASS ")]
        if not results:
            wrong.append(f"{run}: the check has no results")
        if all_lines:
            print("\n".join(f"     {fix}, {run}: {line}" for line in lines if not line.startswith("SAME ")))
    same = [[line for line in lines if line.startswith("SAME ")] for _, lines in runs]
    for (run, _), values in zip(runs[1:], same[1:]):
        different = [f"{before} / {after}" for before, after in zip(same[0], values) if before != after]
        if different or len(values) != len(same[0]):
            wrong.append(f"{run}: values that have to stay the same are different: {'; '.join(different[:3])}")
    report(f"{fix}: {', '.join(counts)}", not wrong, "\n".join(["", *wrong]), result_total)


def get_game_data(game):
    """What the checks need from the game's files that aren't Lua."""
    vehicle_functions, items, module = set(), set(), ""
    for path in sorted((game / "media" / "scripts").rglob("*.txt")):
        text = path.read_text("utf-8", "replace")
        vehicle_functions.update(re.findall(r"=\s*(Vehicles\.\w+(?:\.\w+)*)", text))
        for kind, name in re.findall(r"^\s*(module|item)\s+([\w\-]+)", text, re.M):
            if kind == "module":
                module = name
            elif module == "Base":
                items.add(name)
    # The corner of the lawn that MapLeftovers repairs
    corner = game_map.read_ground(game, [(x, y) for x in range(814, 817) for y in range(9672, 9675)])
    map_corner = [f'["{x} {y}"] = {to_lua_list(tiles)}' for (x, y), tiles in corner.items()]
    return "\n".join([
        f"VEHICLE_FUNCTIONS = {to_lua_list(sorted(vehicle_functions))}",
        f"ITEMS = {to_lua_list(sorted(items))}",
        f"TRANSLUCENT_TILES = {to_lua_list(read_translucent_tiles(game))}",
        f"MAP_CORNER = {{ {', '.join(map_corner)} }}",
        f"TAILOR_ROOMS = {to_lua_list(game_map.find_rooms(game, 'tailor'))}",
        f"ZOMBIE_RULES = {{ {', '.join(read_zombie_rules(game))} }}",
    ]) + "\n"


def read_zombie_rules(game):
    """The game's rules that lead a zombie from one state to another, as Lua tables."""
    rules = []
    folder = game / "media" / "actiongroups" / "zombie"
    for path in sorted(folder.glob("*/*.xml")):
        for transition in ElementTree.fromstring(path.read_bytes()).iter("transition"):
            conditions = transition.find("conditions")
            conditions = [] if conditions is None else [(condition.tag, (condition.text or "").strip()) for condition in conditions]
            waits = any(tag not in ("isTrue", "isFalse") for tag, _ in conditions)
            rules.append(f'{{ from = {json.dumps(path.parent.name)}, to = {json.dumps((transition.findtext("transitionTo") or "").strip())}, '
                         f'waitsForEvent = {str(waits).lower()}, isTrue = {to_lua_list([name for tag, name in conditions if tag == "isTrue"])}, '
                         f'isFalse = {to_lua_list([name for tag, name in conditions if tag == "isFalse"])} }}')
    return rules


def read_translucent_tiles(game):
    """Every tile with the property "Translucent" in the game's file, as "tileset column row"."""
    tiles, tileset, position = [], "", ("0", "0")
    for line in (game / "media" / "tileGeometry.txt").read_text("utf-8", "replace").splitlines():
        line = line.strip()
        if found := re.match(r"name = (.+),", line):
            tileset = found[1]
        elif found := re.match(r"xy = (\d+)x(\d+),", line):
            position = found.groups()
        elif line == "Translucent = true,":
            tiles.append(f"{tileset} {position[0]} {position[1]}")
    return tiles


def to_lua_list(values):
    return "{ " + ", ".join(json.dumps(value) for value in values) + " }"


if __name__ == "__main__":
    main()
