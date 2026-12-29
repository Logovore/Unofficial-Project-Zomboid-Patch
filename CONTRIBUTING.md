# How to contribute to the Unofficial Project Zomboid Patch

This page tells you how to report a bug, how to send a fix, and what happens to it then.

- **Date:** 29 December 2026, for version 0.3.2 of the mod and version 42.23.0 of the game
- **Readers:** players who have found a bug, and modders who want to repair one
- **To install the mod or to switch a fix on or off:** read the [README](README.md) instead

## Overview

- **You have found a bug:** report it. You don't need to know any code.
- **You have a fix:** make sure that it fits the mod, write it, and open a pull request. Run the checks if you can.
- **What happens then:** Logovore reads each submission, tests it, and adds it to the mod if it fits. This happens in free time, so
  an answer can take a while.

Contents:

1. [Report a bug](#report-a-bug)
2. [Make sure that your fix fits the mod](#make-sure-that-your-fix-fits-the-mod)
3. [Write the fix](#write-the-fix)
4. [Write a check for it](#write-a-check-for-it)
5. [Run the checks](#run-the-checks)
6. [Open a pull request](#open-a-pull-request)
7. [What happens to your submission](#what-happens-to-your-submission)

## Report a bug

[Open a new issue](https://github.com/Logovore/Unofficial-Project-Zomboid-Patch/issues/new/choose) and choose one of the two
forms:

- **Bug of the game:** something goes wrong without any mods, and this mod doesn't repair it yet.
- **Problem with this mod:** something goes wrong only while this mod is on.

Write one issue for each bug. Please report a bug of the game on [the forum of The Indie Stone](https://theindiestone.com/forums/) too.
Then the developers can repair it for everyone, and the mod can link to your report.

## Make sure that your fix fits the mod

A fix belongs in this mod if all of this is true:

- **It repairs the game itself:** the bug happens in the current version of the game, without any mods.
- **It matters to players:** the bug costs them something, stands in their way, or causes errors.
- **It only repairs:** it adds no content, and it doesn't change the balance or a decision of the developers.
- **It is written in Lua, or it is an animation file:** a fix that needs Java can't go in yet, so please open an issue for it. Later,
  such a fix will use the mod ZombieBuddy, and do nothing without it.
- **It is safe for saves:** players can add it to a running save, and take it out again.
- **It is yours to share:** it contains no files of the game, and nothing from another mod without the permission of its author.

If you aren't sure, open an issue before you write the fix.

## Write the fix

Each fix is one Lua file. It keeps the game's function in a local, puts its own function in that place, and calls the game's function
from there. This is a whole fix,
[DeadPlantSeeds.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/DeadPlantSeeds.lua):

```lua
-- Unofficial Project Zomboid Patch: a dead plant doesn't claim to have seeds.
--
-- SPlantGlobalObject:deadPlant() writes "hasSeeds", but the game reads "hasSeed".

if isClient() then return end

require("Farming/SPlantGlobalObject")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local originalDeadPlant = SPlantGlobalObject.deadPlant

function SPlantGlobalObject:deadPlant()
    -- Before the original, because that one saves the plant.
    if Switches.isOn("DeadPlantSeeds") then self.hasSeed = false end
    originalDeadPlant(self)
end
```

To write your own:

1. Fork this repository, and create a branch for the fix.
2. Choose a name for the fix, such as `DeadPlantSeeds`. The file, the switch and the check all have this name.
3. Put the file into the folder `UnofficialProjectZomboidPatch` in `shared`, `client` or `server`. The table below shows which one.
4. Start the file with a comment that explains the bug, its cause, and the fix.
5. Ask `Switches.isOn()` when the fix is about to do something, and not while the file loads. The game doesn't know the settings
   earlier.
6. Make sure that the fix does no harm when an update of the game has repaired the bug.
7. Add the switch to [sandbox-options.txt](mod/UnofficialProjectZomboidPatch/42/media/sandbox-options.txt), and its name and
   explanation to [Sandbox.json](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/Translate/EN/Sandbox.json). A fix is on by
   default. If it mainly makes the game harder or easier, it is off by default, and `OFF_BY_DEFAULT` in `scripts/check_mod.py` has its
   name.
8. Add a row for the bug to its category in the [README](README.md#what-the-mod-repairs). This is the full list.
9. Add only the name of the bug to the same category in [description.txt](workshop/description.txt), the text for the Steam Workshop.
   The name has to be the same in both files.

| Folder | Where the game loads it |
| --- | --- |
| `shared` | Everywhere |
| `client` | In the game of each player, and not on a dedicated server |
| `server` | On a server, in single player, and also in the game of a player who has joined a server |

So a file in `server` starts with `if isClient() then return end` if only the server needs it.

One fix is in another place, [registries.lua](mod/UnofficialProjectZomboidPatch/42/media/registries.lua). The game runs this file before
it compares the files of a player with those of the server. It can't have a switch or use `require`, because the settings and the other
Lua files come later.

Please follow these rules for the code:

- **Avoid globals:** a file that others need returns a local table, and they fetch it with `require`. If the game has to find a function
  by its name, the name starts with `UnofficialProjectZomboidPatch_`, so that it can't collide with other mods.
- **Annotate functions:** a named function has `---@param` for each parameter, and `---@return` for its result.
- **Use numbered loops:** write `for i = 1, #list do` instead of `ipairs`, and `list[#list + 1] = value` instead of `table.insert`.
- **Explain the reason:** a comment says why the code does something. It doesn't repeat what the line says.
- **Write useful messages:** a message starts with `[UnofficialProjectZomboidPatch]`, names the problem, and says what to do.
- **Use plain language:** names, comments and messages follow the principles of ISO 24495-1, the standard for plain language. Readers find
  what they need, understand it, and can use it. So take everyday words, and always call the same thing by the same name. The standard is
  about documents, so nobody certifies code with it.

## Write a check for it

A check shows two things without starting the game: the bug is there without the fix, and it is gone with it. Each fix has a file for
that in [scripts/checks](scripts/checks), and [DeadPlantSeeds.lua](scripts/checks/DeadPlantSeeds.lua) is a short example.

The file runs three times: without the mod, with the fix, and with the fix switched off. It uses the game's own code for whatever has
the bug. [stand_ins.lua](scripts/stand_ins.lua) has replacements for what isn't there outside the game, such as events and settings. It
also gives you these functions:

| Function | What it is for |
| --- | --- |
| `loadFix()` | Loads the fix, except in the run without the mod. |
| `checkBug(bug, isThere, detail)` | The bug has to be there without the fix, and it has to be gone with it. |
| `check(label, isRight, detail)` | This has to be right in all three runs. |
| `SAME(label, value)` | The value has to be the same in all three runs. |

Does your fix change an item, a recipe or a dish? Then load [game_items.lua](scripts/game_items.lua) in your check. It reads the game's
own scripts, and a character can craft and cook with them. Each run takes about ten seconds longer then.
[RecipeContainers.lua](scripts/checks/RecipeContainers.lua) is an example. These are the main functions:

| Function | What it is for |
| --- | --- |
| `startGameWorld()` | Starts a world, after `loadFix()`. The fixes for recipes do their work at that moment. |
| `newGameCharacter()` | Returns a character with empty pockets. |
| `give(character, itemName, count)` | Puts items into the pockets. |
| `craft(character, recipeName)` | Lets the character craft once with everything in the pockets. |
| `addToDish(character, dishName, base, item)` | Lets the character add an ingredient to a dish. |

Then tell the checks which functions of the game your fix counts on. After an update of the game, they show which fixes somebody has to
look at again:

1. Add your fix to [game_functions.json](scripts/game_functions.json), with an empty text for each function.
2. Let the script fill in the texts: `python3 scripts/check_mod.py GAME DeadPlantSeeds --accept`, with the name of your fix.

You don't know how to write a check? Send the fix without one, and say so in the pull request.

## Run the checks

You need:

- **The game:** your own complete copy of version 42.23.0. The script only reads it.
- **Python:** version 3.10 or later.
- **Java:** the Java Development Kit, version 22 or later. The game itself uses version 25.
- **For the type check, if you like:** [EmmyLua's emmylua_check](https://github.com/EmmyLuaLs/emmylua-analyzer-rust/releases) on the
  `PATH`, and [Umbrella](https://github.com/PZ-Umbrella/Umbrella/releases). The environment variable `PZ_UMBRELLA` holds the path of
  Umbrella's folder `library`. The script leaves this part out if one of them is missing.

Run this in the folder of the repository. `GAME` stands for the folder of the game, the one with `projectzomboid.jar` in it:

```
python3 scripts/check_mod.py GAME
```

This takes several minutes. You see only what is wrong, and the last line has to begin with `FAILURES: 0`. To check only one fix and see
every line, use its name:

```
python3 scripts/check_mod.py GAME DeadPlantSeeds --all-lines
```

The script has only run on Linux so far. If you can't run it, say so in the pull request, and Logovore runs it for you.

## Open a pull request

Send one fix in each pull request. The template asks for the same facts as the list in the README:

- the bug, and what it does to players
- what the fix does, in plain words and technically
- the link to a report, if there is one
- what you have tried in the real game

Tell us there which name you want to see among the contributors. With the pull request, you allow Logovore to publish your work as part
of the mod, and you keep your rights to it. The exact terms are in section 3 of the [license](LICENSE.md), "Contributions".

## What happens to your submission

1. **Reading:** Logovore looks at whether the fix fits the mod, and whether the code does what the text says and nothing else.
2. **Checks:** the claims are compared with the files of the game, and the checks run.
3. **The real game:** the fix is tried in single player, and on a server with two players if it matters there.
4. **Decision:** the fix goes into the mod with your name, or you get an answer that says what is missing or why it doesn't fit.
