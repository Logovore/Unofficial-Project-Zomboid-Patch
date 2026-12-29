# Unofficial Project Zomboid Patch

The Unofficial Project Zomboid Patch is a mod. It repairs bugs of the game itself, and it makes big farms faster. This page tells you
what the mod repairs, how to install it, how to switch a fix off, and what has been tested.

- **Version:** 0.2.0 of 29 December 2026, for version 42.23.0 of the game
- **Readers:** players, and people who run a server
- **To get the mod:** go to [its page on the Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3865878566)
- **To report a bug or send a fix:** read [How to contribute](CONTRIBUTING.md) instead

## Overview

- **What it repairs:** 23 bugs of the game, and two causes of lag near big farms. The worst of them cost you a save, an animal or
  a harvest.
- **Where it works:** in single player and multiplayer, in new saves and in running ones.
- **What it needs:** nothing else. It is written in Lua, and it replaces no file of the game. If a later fix needs Java, it will use the
  mod [ZombieBuddy](https://steamcommunity.com/sharedfiles/filedetails/?id=3619862853), and simply do nothing without it.
- **What it leaves alone:** it adds no items and no tiles, and it doesn't change the balance of the game.
- **What you can choose:** each fix has its own switch, except the one for the masks.
- **Why it is unofficial:** a player makes it, and not The Indie Stone, who make the game.

Contents:

1. [What the mod repairs](#what-the-mod-repairs)
2. [Install the mod](#install-the-mod)
3. [Switch a fix off](#switch-a-fix-off)
4. [Use it with other mods](#use-it-with-other-mods)
5. [Know the limits](#know-the-limits)
6. [See what has been tested](#see-what-has-been-tested)
7. [Find your way around the repository](#find-your-way-around-the-repository)
8. [License and credits](#license-and-credits)

## What the mod repairs

The bugs are sorted into categories: [Animals](#animals), [Characters](#characters), [Farming](#farming),
[Food and items](#food-and-items), [Foraging](#foraging), [Performance](#performance), [Vehicles](#vehicles) and [World](#world).
In each category, the worst bugs come first.

Two columns need an explanation:

- **Technically:** the last lines link to the file of the fix. The name of that file is also the name of the switch in a server's
  settings.
- **Report:** the link leads to a bug report on the forum of The Indie Stone, the makers of the game, or on Steam. The developers have
  already announced a repair for foraging in the dark and for the radio of race cars.

### Animals

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| The game stops when a baby animal grows up at the water's edge | The save is lost, because the game stops again each time you load it. | It moves babies to dry land before they grow up. | `AnimalData.grow()` fails on a water square, because the game leaves the grown animal without its data there. The mod looks at all babies when their land loads, and again before each new hour. Animals only grow up then. [BabyAnimalsOnWater.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/BabyAnimalsOnWater.lua) | [Report 103517](https://theindiestone.com/forums/topic/103517-x/) |
| The game fails when an animal lands hard after a fall | In single player, you are back in the main menu. It can come out of nowhere, for example near the church in Rosewood, where rats fall from the tower. A server gets an error and goes on. | Animals land safely from any height. | After one in four hard falls, `IsoGameCharacter.fallenOnKnees()` tears a hole into the clothes, and an animal has none. Levels in Nimble make the hole less likely, so the mod gives each animal two billion of them. The game doesn't save them. [FallingAnimals.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/FallingAnimals.lua) | [Report on Steam](https://steamcommunity.com/app/108600/discussions/6/837251322967281952/) |
| A chicken vanishes when you put it into a full hutch | The chicken is gone for good. | It stays in your hands, and your character says that the hutch is full. | `ISPutAnimalInHutch:complete()` ignores that `IsoHutch.addAnimalInside()` says no. The mod looks for a free place first. [FullHutch.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/FullHutch.lua) | [Report 104363](https://theindiestone.com/forums/topic/104363-x/) |

### Characters

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| You get stuck after you fend off a bite with a knife or screwdriver | You can't move or defend yourself any more. | You push the zombie off and can move again. | Knives and screwdrivers have no animation for the moment after the bite, so the character goes through three animation states in a circle. The mod adds an animation for `BiteDefended` that ends it. [UnofficialProjectZomboidPatchBiteDefended.xml](mod/UnofficialProjectZomboidPatch/42/media/AnimSets/player/hitreaction-biteGeneric/UnofficialProjectZomboidPatchBiteDefended.xml), switch `KnifeDefense` | [Report 103907](https://theindiestone.com/forums/topic/103907-x/) |
| Belt tooltips vanish after a drive or Esc | You can't look up what is on your belt. | They come back. | The tooltip has left the screen for good, but `ISHotbar` keeps it. The mod lets `ISHotbar:update()` create a new one. [BeltTooltips.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/BeltTooltips.lua) | [Report 104129](https://theindiestone.com/forums/topic/104129-x/) |
| The masks of doctors and engineers count as hats | You look for them in vain under "Mask" when you create a character. | They are in the list of masks. | The mod moves them from `Hat` to `Mask` in `ClothingSelectionDefinitions`. [CharacterMasks.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/CharacterMasks.lua), no switch | [Report 104117](https://theindiestone.com/forums/topic/104117-x/) |
| The headache animation for spears never plays | You take one hand off the spear. | Both hands stay on the spear. | The animation asks for the variable `Waepon`, which is misspelled. The mod adds the same animation with `Weapon`. [UnofficialProjectZomboidPatchPainHeadSpear.xml](mod/UnofficialProjectZomboidPatch/42/media/AnimSets/player/ext/UnofficialProjectZomboidPatchPainHeadSpear.xml), switch `HeadacheWithSpear` | [Report 103959](https://theindiestone.com/forums/topic/103959-x/) |

### Farming

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| For crops, it's always sunny and -1 °C (30 °F) | Most crops suffer from the cold all year. Aphids, flies and slugs never come. | Crops feel the real temperature and the real sunshine. | Farming still reads `season.currentTemp` and `getWorld():getWeather()`, which nothing updates any more. The mod sets both from the climate, before `SFarmingSystem:EveryTenMinutes()`. [FarmWeather.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/FarmWeather.lua) | [Report 100057](https://theindiestone.com/forums/topic/100057-x/) |
| Greenhouses don't count while nobody is near | With "Kill Crops Grown Inside" on, your crops wither while you are away. | Greenhouses count from any distance. | `SFarmingSystem:changeHealth()` finds the room by its square, which exists only while the land is loaded. The mod asks the `MetaGrid`, the map of all rooms. [Greenhouses.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/Greenhouses.lua) | [Report 100765](https://theindiestone.com/forums/topic/100765-x/) |
| Servers drop queued farm jobs | You queue three furrows and get one. The same happens when you sow, water, fertilize, cure, harvest or dig up plants. | All of them get done. | The new furrow arrives before the word that the job is done. So `isValid()` fails, and the game empties the queue. The mod waits up to a second for that word. [QueuedFarmJobs.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/QueuedFarmJobs.lua) | None known |
| Dead plants claim to have seeds | The farm window says that they are in bloom. | It doesn't any more. | `SPlantGlobalObject:deadPlant()` sets `hasSeeds`, but the game reads `hasSeed`. The mod sets the right one. [DeadPlantSeeds.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/DeadPlantSeeds.lua) | [Report 103977](https://theindiestone.com/forums/topic/103977-x/) |

### Food and items

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| A crash breaks water containers and drying racks | After a crash of the game or the server, barrels, wells, troughs and pots on the ground lose their options and take no water, for good. | They work again as if they were new, once their land has loaded. | While land isn't loaded, the game keeps the components of these objects in `entity_data.bin`. When they are missing there, it never makes new ones. The mod does that with `GameEntityFactory`, and a joined player's game asks the server for them. [BrokenWaterContainers.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/BrokenWaterContainers.lua) | [Report on Steam](https://steamcommunity.com/app/108600/discussions/6/691996377956426825/) |
| Fridges ignore "Electricity Shutoff: Disabled" | Food in them spoils as if the power were out. | Fridges and freezers keep food fresh. | The game saves 2,147,483,647 days for "Disabled". `Food.updateAge()` turns them into hours, and the number overflows. The mod sets 1,000,000 days. [PowerShutoff.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/PowerShutoff.lua) | [Report 102691](https://theindiestone.com/forums/topic/102691-x/) |
| 15 misspelled items never turn up where they should | Some places never have boxes of .308 rounds, car magazines, books about flint knapping and more. | They turn up where the game means them to. | The loot tables have wrong names for these items, and the game skips them without a word. The mod corrects the names and lets the game read its tables again with `IsoWorld.parseDistributions()`. [LootNames.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/LootNames.lua) | [Report 103973](https://theindiestone.com/forums/topic/103973-x/) |
| Fires can burn another item than the one you click | You click the broken bat, and the good one burns. | The one you click burns. | The menu keeps only the type of an item, and both bats have the same. The mod also looks at the name, in `ISCampingMenu.isValidFuel()` and `isValidTinder()`. [ClickedFuel.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/ClickedFuel.lua) | [Report 103937](https://theindiestone.com/forums/topic/103937-x/) |
| "Open and Eat" rounds a half or a quarter down to nothing | In single player, you open the can, but you eat nothing. | You eat the share that you have picked. | `RecipeCodeOnCreate.openAndEat()` divides 50 or 25 by 100 as whole numbers. The mod hands the right share to `ISEatFoodAction:new()`. [OpenAndEat.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/OpenAndEat.lua) | [Report 103179](https://theindiestone.com/forums/topic/103179-x/) |
| "Consolidate all" stops after the first full item | You have to start it again and again. | It goes on until all items are combined. | `ISConsolidateDrainable:runAgain()` tries to fill the item that has just been used up. The mod takes the next one. [ConsolidateAll.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/ConsolidateAll.lua) | [Report 102181](https://theindiestone.com/forums/topic/102181-x/) |

### Foraging

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| Foraging uses the odds for the night all day | You never find some items, such as sunflower heads. | By day, foraging uses the odds for the day. | `forageSystem.getTimeOfDayBonus()` expects true or false, but gets the text `isDay` or `isNight`. The mod translates it. [ForagingOdds.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/ForagingOdds.lua) | [Report 101325](https://theindiestone.com/forums/topic/101325-x/) |
| Foraging in the dark ignores your occupation | Park rangers, veterans, burglars and seven other occupations miss their bonus. | They get it. | `forageSystem.getDarknessEffectReduction()` looks for an object in a list that is sorted by names. The mod puts the entry where the function looks. [ForagingInTheDark.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/ForagingInTheDark.lua) | [Report 103785](https://theindiestone.com/forums/topic/103785-x/) |

### Performance

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| Farm plants are drawn again in every frame | The frame rate is low near a big farm. | The game draws them once and keeps the picture. | All farm plants have the tile property `Translucent`, which keeps them out of the textures of the land. The mod removes it in memory. [FarmDrawing.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/FarmDrawing.lua) | None known |
| Servers send every farm plant every ten game minutes | The server pauses each time when farms are big. | The server sends only plants that have changed, a few at a time. | The mod wraps `SPlantGlobalObject:saveData()` and compares each plant with what the server sent last. [FarmUpdates.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/FarmUpdates.lua) | [Report 103851](https://theindiestone.com/forums/topic/103851-x/) |

### Vehicles

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| "Vehicle Mechanics" fails at trailers and burnt cars | You get an error, and your character walks somewhere else. | Your character walks to the vehicle. | `PathFindBehavior2.pathToVehicleAdjacent()` searches on the floor of the last walk. The mod sets the right floor in `ISPathFindAction:start()`. [VehicleMechanics.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/VehicleMechanics.lua) | [Report 104391](https://theindiestone.com/forums/topic/104391-x/) |
| Race car radios cause an error | You get an error for each race car. | There is no error any more. | The script of their radio asks for `Vehicles.Init.Radio()`, which doesn't exist. The mod adds this function, and it does nothing. [RaceCarRadio.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/RaceCarRadio.lua) | [Report 103707](https://theindiestone.com/forums/topic/103707-x/) |

### World

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| Radios and TVs cause server errors while players are joining | The server's log gets an error each time a radio or TV speaks at that moment. | Radios wait until the player is there. | The game compares the squares of the radio and the player, but a player who is still joining has none yet. The mod checks that first, in `ISRadioInteractions`. [RadioAtLogin.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/RadioAtLogin.lua) | None known |
| A triangle of grass is left over on a road in Ekron | It catches your eye when you pass x 815, y 9673. | The triangle is gone. | The map covers this corner of the lawn twice, with grass on the road and with road on the lawn. So the grass doesn't touch the lawn any more. The mod removes it from the floor when the land loads. [MapLeftovers.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/MapLeftovers.lua) | None known |

## Install the mod

1. Open [the mod's page on the Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3865878566), and choose
   "Subscribe".
2. Switch the mod on. For a new world, use "Mods" in the main menu. For a running save, select the save under "Load" and use
   "Choose Mods...".

**On a server**, add the mod to two lines of the server's settings file, `Zomboid/Server/NAME.ini`. A semicolon separates it from the
next mod:

- **`WorkshopItems=`** gets the number `3865878566`. The server downloads the mod from Steam, and so does the game of each player who
  joins.
- **`Mods=`** gets the name `\UnofficialProjectZomboidPatch`.

**Without Steam**, choose "Code" and then "Download ZIP" on this page. Unpack the ZIP file, and copy the folder
`mod/UnofficialProjectZomboidPatch` into the folder `Zomboid/mods` in your user folder. For a server without Steam, the server and all
players need this folder, and only the line `Mods=` changes.

You can remove the mod in the same way whenever you like. Your save stays valid, and the bugs come back.

Until version 0.1.2, the mod was called Everyday Bug Fixes. If you have that version, delete its folder `EverydayBugFixes`, and switch
the mod on again under its new name. All switches are on again then.

## Switch a fix off

The switches are in the sandbox settings, on the page "Unofficial Project Zomboid Patch". All of them are on when you start. On a
server, they count for all players.

| Your game | Where you change the switches |
| --- | --- |
| New world in single player | In the custom sandbox settings, before the world starts |
| Running world in single player | Only in debug mode, because the game has no other menu for it |
| Server that is running | In the admin panel, under "Sandbox Options" |
| Server that is stopped | In the file `Zomboid/Server/NAME_SandboxVars.lua`, in the part `UnofficialProjectZomboidPatch`. `NAME` is the name of your server |

Most switches count at once. `FarmDrawing`, `LootNames`, `RaceCarRadio`, `KnifeDefense` and `HeadacheWithSpear` count from the next
start of the game or the server.

## Use it with other mods

The mod wraps functions of the game and calls the original ones, so it should get along with most other mods. It has been tested with
twelve other mods by the same author. It hasn't been tested with mods by others.

Three fixes stay off while another mod with the same repair is active:

| Fix | Other mod |
| --- | --- |
| `BeltTooltips` | [Various Bug Fixes](https://steamcommunity.com/sharedfiles/filedetails/?id=3863230137) |
| `Greenhouses` | [Winter Farming Bugs Fixed](https://steamcommunity.com/sharedfiles/filedetails/?id=3808784846) |
| `KnifeDefense` | [Knife/Short Blade Combat Bug Fix](https://steamcommunity.com/sharedfiles/filedetails/?id=3852925086) |

When a mod sets the temperature for farming itself, `FarmWeather` leaves that value alone.

[Animal Fall Crash Fix](https://steamcommunity.com/sharedfiles/filedetails/?id=3861816118) repairs the falls of animals in single
player in another way. Both repairs should work side by side, but that hasn't been tested.

## Know the limits

- **Loot:** `LootNames` can't change a container that already has its loot.
- **Weather for crops:** `FarmWeather` repairs the temperature and the sunshine. The phase of the moon still has no effect on new
  crops ([Report 100197](https://theindiestone.com/forums/topic/100197-x/)).
- **Broken water containers:** what was in them is lost. A well starts with 20 to 100 percent of its water, and the others are empty or
  nearly so. The mod finds a broken pot only when it lies on the ground while its land loads. So put a pot from your bag down, leave
  the game, and come back.
- **Falling animals:** they survive every fall. Without the mod, a fall of four floors or more kills them. The switch counts for
  animals that load or are born after you have changed it.
- **Baby animals:** a baby can still stop the game if it walks onto the water from land that isn't loaded and has to grow up in that
  same moment. Babies in a trailer aren't covered either.
- **Fridges:** when you switch `PowerShutoff` off or remove the mod, the save keeps 1,000,000 days for "Electricity Shutoff". Fridges
  go on working, because no save lasts that long.
- **Masks:** `CharacterMasks` has no switch, because you can create a character before the game knows the sandbox settings.
- **Loot names without an item:** five names in the loot tables don't belong to any item of the game, so the mod leaves them out:
  `Antlers`, `FishingTackle`, `FishingTackle2`, `KnifeSmall` and `WoodenCrucibleMold`.

## See what has been tested

The mod's own checks run the game's Lua files in the game's own Lua interpreter, without starting the game. They run three times for
each fix: without the mod, with the fix, and with the fix switched off. The bug has to show without the fix, and with the fix it has to
be gone.

| Test | Result |
| --- | --- |
| Checks outside the game, on 29 December 2026 with version 42.23.0 | All 25 checks of the Lua files and all 13 checks of the animations pass |
| Farm plants that the game draws in every frame | 2,371 pictures without the mod, 0 with it |
| Messages of a server about 175 plants in 12 hours of dry weather | 12,600 without the mod, 1,348 with it |
| The same in two hours of rain | 2,100 without the mod, 760 with it |
| The real game in single player, with version 0.2.0 and seven other mods | 45 of 46 checks passed at once, and the last one after the test was corrected |
| The real game on a server with two players, with version 0.2.0 and seven other mods | 75 of 76 checks passed at once, and the last one after the test was corrected. They also pass after a player has left and come back, and after a restart |
| The same with version 0.1.2 and twelve other mods | 53 of 54 checks passed at once, and the last one after the test was corrected. An error in the log came from the mod, and version 0.1.4 repairs it |
| 2,000 hard landings of animals in the real game, with version 0.2.0 | 499 errors without the fix, none with it |
| 30 cows that fall in the real game, with version 0.2.0 | Without the fix, the game goes back to the main menu in single player, and a server gets errors, 5 in one test and 14 in another. With it, all cows land without an error |
| Water containers and drying racks in the real game, with version 0.2.0, in single player and on a server with two players | Without the fix, none of them works any more after their file is gone. With it, all of them do, for the server and for both players |
| Time that the mod takes for each piece of land that loads in the real game | About 0.14 milliseconds |

In the real game, most checks look at the bug with the fix off as well. These things haven't been tested:

- **Mods by others:** all other mods in the tests are by the same author.
- **A real crash:** the tests take away the file `entity_data.bin`, which a crash can leave without its newest data.
- **Frame rate:** how much faster the game is near a big farm. The checks count the pictures instead.
- **Controllers:** everything was done with mouse and keyboard.

[How to contribute](CONTRIBUTING.md#run-the-checks) explains how you run the checks yourself.

## Find your way around the repository

| Folder or file | What is in it |
| --- | --- |
| [mod/UnofficialProjectZomboidPatch](mod/UnofficialProjectZomboidPatch) | The mod, as the game loads it. |
| [mod/UnofficialProjectZomboidPatch/42/media/lua](mod/UnofficialProjectZomboidPatch/42/media/lua) | One file for each fix. Each of them starts with a comment that explains the bug and the fix. |
| [mod/UnofficialProjectZomboidPatch/42/media/AnimSets](mod/UnofficialProjectZomboidPatch/42/media/AnimSets) | The two fixes that are animations. |
| [scripts](scripts) | The checks, the script that puts the folder for the Workshop upload together, and the one that draws the pictures. They aren't part of the mod. |
| [workshop](workshop) | The text and the picture for the mod's page on the Steam Workshop. |
| [CONTRIBUTING.md](CONTRIBUTING.md) | How to report a bug and how to send a fix. |

## License and credits

You need Logovore's permission before you publish the mod or parts of it elsewhere. The [license](LICENSE.md) says what you may do
without asking.

Thanks to everyone who reported these bugs, and to The Indie Stone for creating Project Zomboid. This is an unofficial fan
production for non-commercial purposes, made under the
[Indie Stone Terms](https://projectzomboid.com/blog/support/terms-conditions/).

The pictures of the mod show a front page of the Knox Knews, the newspaper of the game. Its paper and its masthead belong to The
Indie Stone. The typeface is [Old Standard](https://github.com/google/fonts/tree/main/ofl/oldstandardtt), which is free.
