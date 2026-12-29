"""Checks the mod's animation files, the ones in media/AnimSets, against the game's own.

The game puts the animation files of all mods together with its own. When a character's state changes, it plays the one whose conditions
fit best. check_mod.py calls check() from here.
"""
import re
import xml.etree.ElementTree as ElementTree
from pathlib import Path

PREFIX = "UnofficialProjectZomboidPatch"


def check(mod_media, game_media, report):
    """Reports through report(label, is_right, detail)."""
    files = sorted((mod_media / "AnimSets").rglob("*.xml"))
    switches = dict(re.findall(r'(\w+) = "(\w+)",', (mod_media / "lua/client/UnofficialProjectZomboidPatch/AnimationSwitches.lua").read_text("utf-8")))
    used_switches = set()
    known_animations = set(re.findall(r"<m_AnimName>(\w+)</m_AnimName>", "".join(
        path.read_text("utf-8", "replace") for path in (game_media / "AnimSets" / "player").rglob("*.xml"))))
    for path in files:
        node = read_node(path)
        report(f"{path.name}: its own name, so it replaces no file of the game", path.name.startswith(PREFIX) and node["m_Name"] == path.stem, node["m_Name"])
        # The game looks for the other file in the mod only.
        report(f"{path.name}: complete in itself", "x_extends" not in ElementTree.parse(path).getroot().attrib)
        report(f"{path.name}: the game has its animation", node["m_AnimName"] in known_animations, node["m_AnimName"])
        own = [name for name, kind, value in node["conditions"] if name in switches.values() and (kind, value) == ("BOOL", "false")]
        report(f"{path.name}: AnimationSwitches.lua can switch it off", len(own) == 1, str(node["conditions"]))
        used_switches.update(own)
    report("AnimationSwitches.lua has no switch that no animation uses", used_switches == set(switches.values()), str(sorted(switches.values())))
    check_knife_defense(mod_media, game_media, switches["KnifeDefense"], report)
    check_headache_with_spear(mod_media, game_media, switches["HeadacheWithSpear"], report)


def check_knife_defense(mod_media, game_media, switch, report):
    defenses = {}
    for path in (game_media / "AnimSets/player/hitreaction-bite").glob("*.xml"):
        node = read_node(path)
        conditions = {name: value for name, _, value in node["conditions"]}
        if conditions.get("hitreaction") == "BiteDefended":
            defenses[conditions.get("Weapon")] = node
    report("the game's bug: it has an animation of the defense against a bite for other weapons, but not for knives",
           len(defenses) > 4 and "knife" not in defenses, str(sorted(map(str, defenses))))
    empty_hands = defenses.get("") or {}
    own = read_node(mod_media / "AnimSets/player/hitreaction-biteGeneric/UnofficialProjectZomboidPatchBiteDefended.xml")
    report("fixed: knives get the game's animation for empty hands",
           without(own, "m_Name", "conditions") == without(empty_hands, "m_Name", "conditions")
           and own["conditions"] == [("hitreaction", "STRING", "BiteDefended"), (switch, "BOOL", "false")], str(own))


def check_headache_with_spear(mod_media, game_media, switch, report):
    original = read_node(game_media / "AnimSets/player/ext/Ext_PainHead_Spear.xml")
    report("the game's bug: the animation of a headache with a spear waits for a misspelled variable", ("Waepon", "STRING", "spear") in original["conditions"],
           str(original["conditions"]))
    own = read_node(mod_media / "AnimSets/player/ext/UnofficialProjectZomboidPatchPainHeadSpear.xml")
    corrected = [("Weapon", kind, value) if name == "Waepon" else (name, kind, value) for name, kind, value in original["conditions"]]
    report("fixed: the mod has the same animation with the right variable",
           without(own, "m_Name", "conditions") == without(original, "m_Name", "conditions")
           and sorted(own["conditions"]) == sorted([*corrected, (switch, "BOOL", "false")]), str(own))


def without(node, *names):
    return {name: value for name, value in node.items() if name not in names}


def read_node(path):
    """An animation file as a dictionary, together with the files that it extends."""
    parts = read_parts(path)
    node = {"conditions": [], "events": [], "transitions": [], "bones": {}}
    for (tag, _), part in parts.items():
        if tag == "m_Conditions":
            node["conditions"].append((part.get("m_Name", ""), part.get("m_Type", ""), part.get("m_Value", "")))
        elif tag in ("m_Events", "m_Transitions"):
            node[tag[2:].lower()].append(tuple(sorted(part.items())))
        elif tag == "m_SubStateBoneWeights":
            # A bone with the weight 0 takes no part in the animation, just like one that isn't in the list.
            if float(part.get("weight", 1)) > 0:
                node["bones"][part["boneName"]] = part.get("includeDescendants", "true")
        else:
            node[tag] = part
    return node


def read_parts(path):
    """Follows zombie.util.PZXmlUtil: a part replaces the one with the same x_name, or else the one with the same number among its tag."""
    root = ElementTree.parse(path).getroot()
    parts = read_parts(find_file(path.parent / root.attrib["x_extends"])) if root.attrib.get("x_extends") else {}
    counts = {}
    for element in root:
        name = element.attrib.get("x_name")
        if name is None:
            counts[element.tag] = name = counts.get(element.tag, -1) + 1
        content = {child.tag: (child.text or "").strip() for child in element} if len(element) or not (element.text or "").strip() else element.text.strip()
        before = parts.get((element.tag, name))
        parts[element.tag, name] = {**before, **content} if isinstance(before, dict) and isinstance(content, dict) else content
    return parts


def find_file(path):
    """The game doesn't care about upper and lower case in file names."""
    return next((other for other in Path(path).parent.iterdir() if other.name.lower() == path.name.lower()), path)
