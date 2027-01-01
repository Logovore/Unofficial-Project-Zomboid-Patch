# Unofficial Project Zomboid Patch

The Unofficial Project Zomboid Patch is a mod. It repairs bugs of the game itself, and it makes big farms faster. This page tells you
what the mod repairs, how to install it, how to switch a fix on or off, and what has been tested.

- **Version:** 0.4.3 of 1 January 2027, for version 42.23.0 of the game
- **Readers:** players, and people who run a server
- **To get the mod:** go to [its page on the Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3865878566)
- **To report a bug or send a fix:** read [How to contribute](CONTRIBUTING.md) instead

## Overview

- **What it repairs:** 71 bugs of the game, and two causes of lag near big farms. The worst of them cost you a save, an animal or
  a harvest.
- **Where it works:** in single player and multiplayer, in new saves and in running ones.
- **What it needs:** nothing else. It is written in Lua, and it replaces no file of the game. If a later fix needs Java, it will use the
  mod [ZombieBuddy](https://steamcommunity.com/sharedfiles/filedetails/?id=3619862853), and simply do nothing without it.
- **What it leaves alone:** it adds no items, no recipes and no tiles.
- **What it does to the difficulty:** two fixes change it, so they are off by default. With `GeneratorLoad`, a generator always needs
  its normal fuel once the power is out. With `HelicopterVisits`, the helicopter comes only once on its day. Three others change it
  only a little, so they are on by default. With `WetGroundInFrost`, frost no longer slows you down on grass. With `FlyingZombies`, a
  zombie that plays dead can attack you when you come close. With `RestlessRagdolls`, more zombies get up again after a shot.
- **What you can choose:** each fix has its own switch, except the ones for the masks and for joining a server.
- **Why it is unofficial:** a player makes it, and not The Indie Stone, who make the game.

Contents:

1. [What the mod repairs](#what-the-mod-repairs)
2. [Install the mod](#install-the-mod)
3. [Switch a fix on or off](#switch-a-fix-on-or-off)
4. [Use it with other mods](#use-it-with-other-mods)
5. [Know the limits](#know-the-limits)
6. [See what has been tested](#see-what-has-been-tested)
7. [Find your way around the repository](#find-your-way-around-the-repository)
8. [License and credits](#license-and-credits)

## What the mod repairs

The bugs are sorted into categories: [Animals](#animals), [Characters and combat](#characters-and-combat), [Crafting](#crafting),
[Farming](#farming), [Food](#food), [Foraging](#foraging), [Loot](#loot), [Multiplayer](#multiplayer),
[Performance](#performance), [Vehicles](#vehicles), [Windows and menus](#windows-and-menus) and [World](#world). In each category,
the worst bugs come first.

Two columns need an explanation:

- **Technically:** the last lines link to the file of the fix. The name of that file is also the name of the switch in a server's
  settings.
- **Report:** the link leads to a bug report on the forum of The Indie Stone, the makers of the game, or on Steam. The developers have
  already announced a repair for foraging in the dark, the radio of race cars, the iron ingots and the crafting time.

### Animals

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| The game stops when a baby animal grows up at the water's edge | The save is lost, because the game stops again each time you load it. | It moves babies to dry land before they grow up. | `AnimalData.grow()` fails on a water square, because the game leaves the grown animal without its data there. The mod looks at all babies when their land loads, and again before each new hour. Animals only grow up then. [BabyAnimalsOnWater.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/BabyAnimalsOnWater.lua) | [Report 103517](https://theindiestone.com/forums/topic/103517-x/) |
| The game fails when an animal lands hard after a fall | In single player, you are back in the main menu. It can come out of nowhere, for example near the church in Rosewood, where rats fall from the tower. A server gets an error and goes on. | Animals land safely from any height. | After one in four hard falls, `IsoGameCharacter.fallenOnKnees()` tears a hole into the clothes, and an animal has none. Levels in Nimble make the hole less likely, so the mod gives each animal two billion of them. The game doesn't save them. [FallingAnimals.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/FallingAnimals.lua) | [Report on Steam](https://steamcommunity.com/app/108600/discussions/6/837251322967281952/) |
| A trailer with animals can vanish together with the car and everyone in it | On a server, the screen turns black while you drive. The car, the trailer and the animals are gone, and your character can be lost, too. | The trailer stays on the map. | Messages about an animal can arrive in another order than the server has sent them. Then your game has the animal in the trailer and in the world at the same time, and keeps it exactly at the middle of the trailer. When the car moves, the trailer hits its own animal. `BaseVehicle.applyImpulseFromHitObject()` needs a direction for the push, but there is no distance between the two. So the numbers for the trailer's place become NaN, which means "not a number". In each frame, before anything moves, the mod looks for such animals and takes them out of both places. The server's next message puts them where they belong, usually within two seconds. [AnimalTrailers.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/AnimalTrailers.lua) | [Report 104401](https://theindiestone.com/forums/topic/104401-x/) and [Report 103545](https://theindiestone.com/forums/topic/103545-x/) |
| A chicken vanishes when you put it into a full hutch | The chicken is gone for good. | It stays in your hands, and your character says that the hutch is full. | `ISPutAnimalInHutch:complete()` ignores that `IsoHutch.addAnimalInside()` says no. The mod looks for a free place first. [FullHutch.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/FullHutch.lua) | [Report 104363](https://theindiestone.com/forums/topic/104363-x/) |

### Characters and combat

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| You get stuck after you fend off a bite with a knife or screwdriver | You can't move or defend yourself any more. | You push the zombie off and can move again. | Knives and screwdrivers have no animation for the moment after the bite, so the character goes through three animation states in a circle. The mod adds an animation for `BiteDefended` that ends it. [UnofficialProjectZomboidPatchBiteDefended.xml](mod/UnofficialProjectZomboidPatch/42/media/AnimSets/player/hitreaction-biteGeneric/UnofficialProjectZomboidPatchBiteDefended.xml), switch `KnifeDefense` | [Report 103907](https://theindiestone.com/forums/topic/103907-x/) |
| A push doesn't stagger a zombie that gets up after sitting or eating | Your push seems to do nothing. When it takes effect, the zombie already stands and attacks. | The zombie staggers at once. | Two of the game's rules for zombies ask for the variable `useRagdollVehicle`, but its name is `useRagdollVehicleCollision`. So these rules never apply. The game reads them only from its own folder, so the mod sets the missing variable when somebody hits a zombie. [ZombiesGettingUp.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/ZombiesGettingUp.lua) | [Report 103965](https://theindiestone.com/forums/topic/103965-x/) |
| "Switch Outfit" at a mannequin goes wrong when you have a wound or a bandage | On a server, it stops halfway, and your own clothes stay in your bag. In single player, the wound or the bandage moves to the mannequin. | Only clothes change places. | The game keeps wounds and bandages among the clothes that a character wears. The mod takes them out while `MannequinSwitchOutfit` lists the steps. On a server, `ISUnequipAction:complete()` also fails for an item that the server can't find, and the mod lets it go on. [SwitchOutfit.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/SwitchOutfit.lua) and [UnequipOnServer.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/UnequipOnServer.lua) | [Report on Steam](https://steamcommunity.com/app/108600/discussions/6/564798511301865918/) |
| A heavy thing that you take from the ground doesn't stay in your hands | You double-click on a piece of ore, a large stone or an anvil. In single player, it's on the ground again after a few steps. On a server, you can't take it at all. | You carry it until you put it down. | `ISEquipHeavyItem:complete()` is written for things in a container. A thing from the ground gets into the hands, but it also stays on the ground. On a server, it has no container, and that is an error. The mod puts the thing into the inventory first. [HeavyItems.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/HeavyItems.lua) | [Report 104513](https://theindiestone.com/forums/topic/104513-x/) and [Report 104505](https://theindiestone.com/forums/topic/104505-x/) |
| You choose a job while you carry a generator, and your character only puts the generator down | Your character forgets the job and everything else in the queue. It happens with jobs that take a thing in each hand, such as putting a laser on a pistol or cleaning up blood. | Your character puts down the generator and does the job. | `ISInventoryPaneContextMenu.equipWeapon()` queues an `ISUnequipAction` for the generator once for each hand. The second one isn't possible any more, so the game drops the queue. The mod takes the second one out when the first one is done. [JobsWhileCarrying.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/JobsWhileCarrying.lua) | [Report 104521](https://theindiestone.com/forums/topic/104521-x/) |
| Nothing shows that your character can't sprint | You press the sprint key, but your character only runs, and you may think that the key is broken. It happens on wet grass with a backpack, for example, or when you are out of breath and carry a lot. An open umbrella does it on any ground. | The moodle "Restricted Movement" shows up, as it does without shoes. It doesn't make you faster. | `IsoPlayer.updateInternal2()` turns a sprint into a run when a character is too slow or limps too much. But it shows the moodle only if shoes are missing or broken. An umbrella forbids the sprint in another place, `IsoGameCharacter.canSprint()`, which never shows the moodle. The mod compares the character with the same limits, looks at the items in both hands, and shows the moodle. [CantSprintMoodle.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/CantSprintMoodle.lua) | None known |
| Smoking hardly helps smokers against unhappiness | A cigarette takes away 5% of the stress, but only 0.05% of the unhappiness. | It takes away 5% of both. A pipe takes away 15%, and chewing tobacco 10%. | `RecipeCodeOnEat.consumeNicotineLogic()` uses the same number for both. But stress goes up to 1, and unhappiness goes up to 100. [SmokingUnhappiness.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/SmokingUnhappiness.lua) | [Report 104149](https://theindiestone.com/forums/topic/104149-x/) |
| The headache animation for spears never plays | You take one hand off the spear. | Both hands stay on the spear. | The animation asks for the variable `Waepon`, which is misspelled. The mod adds the same animation with `Weapon`. [UnofficialProjectZomboidPatchPainHeadSpear.xml](mod/UnofficialProjectZomboidPatch/42/media/AnimSets/player/ext/UnofficialProjectZomboidPatchPainHeadSpear.xml), switch `HeadacheWithSpear` | [Report 103959](https://theindiestone.com/forums/topic/103959-x/) |

### Crafting

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| A hacksaw cuts steel ingots into blocks, but not iron ingots | The recipe doesn't take your iron ingots. | It takes both. | The recipe `SawIngotIntoBlocks` has a result for iron, but its list of ingots names only the steel one. The mod adds the iron ingot. [IronIngots.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/IronIngots.lua) | [Report 103137](https://theindiestone.com/forums/topic/103137-x/) |
| Silver jewelry with a diamond gives no diamond when you take it apart | The diamonds of four rings and of a long necklace are lost. | You get the diamond. | These five items have the tag `DiamondScrap`, but `RecipeCodeOnCreate.scrapJewellery()` looks for `DiamondJewellery`. The mod adds the right tag. [DiamondJewelry.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/DiamondJewelry.lua) | [Report on Steam](https://steamcommunity.com/app/108600/discussions/6/586188069723663039/) |
| You can't refill a propane torch that is marked as a favorite | The recipe doesn't find your torch. | You can refill it, and it stays a favorite. | The recipe `RefillBlowTorch` swaps the old torch for a full one, and recipes don't use up favorites. The mod gives the torch the flags `AllowFavorite` and `InheritFavorite`. [FavoriteBlowTorch.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/FavoriteBlowTorch.lua) | [Report 104009](https://theindiestone.com/forums/topic/104009-x/) |
| "Consolidate all" stops after the first full item | You have to start it again and again. | It goes on until all items are combined. | `ISConsolidateDrainable:runAgain()` tries to fill the item that has just been used up. The mod takes the next one. [ConsolidateAll.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/ConsolidateAll.lua) | [Report 102181](https://theindiestone.com/forums/topic/102181-x/) |
| Refilling a lighter can leave less in it than before | When your can of lighter fluid is nearly empty, you lose what was in the lighter. | A refill always adds at least 30%, up to a full lighter. | `RecipeCodeOnCreate.refillLighter()` sets the lighter to the level of the can plus 30%. The mod looks at the level of the lighter, too, and takes the higher result. [LighterRefill.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/LighterRefill.lua) | [Report 104179](https://theindiestone.com/forums/topic/104179-x/) |
| A primitive forge has a second, worse recipe for iron from a bloom | It takes 18 pieces of charcoal instead of 4, and it gives no experience. The names are nearly the same. | The forge offers only the better one. | `ExtractIronFromIronBloom` and `ExtractIronFromBloom` give the same iron. The mod takes the first one out of the recipes that a crafting window gives to `HandcraftLogic:setRecipes()`. [DoubleForgeRecipe.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/DoubleForgeRecipe.lua) | [Report on Steam](https://steamcommunity.com/app/108600/discussions/6/563671129707852439/) |

### Farming

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| For crops, it's always sunny and -1 °C (30 °F) | Most crops suffer from the cold all year. Aphids, flies and slugs never come. | Crops feel the real temperature and the real sunshine. | Farming still reads `season.currentTemp` and `getWorld():getWeather()`, which nothing updates any more. The mod sets both from the climate, before `SFarmingSystem:EveryTenMinutes()`. [FarmWeather.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/FarmWeather.lua) | [Report 100057](https://theindiestone.com/forums/topic/100057-x/) |
| Greenhouses don't count while nobody is near | With "Kill Crops Grown Inside" on, your crops wither while you are away. | Greenhouses count from any distance. | `SFarmingSystem:changeHealth()` finds the room by its square, which exists only while the land is loaded. The mod asks the `MetaGrid`, the map of all rooms. [Greenhouses.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/Greenhouses.lua) | [Report 100765](https://theindiestone.com/forums/topic/100765-x/) |
| A seed packet takes 25 pumpkin or sunflower seeds, and gives back 5 | You lose 20 seeds with each packet that you fill and open again. | Five seeds fill a packet, as with all other seeds. | The recipe `PutSeedsInPacket` takes 25 of these two kinds, but `OpenPacketOfSeeds` gives 5 of any kind. The mod changes the first recipe, because the packets that you find have 5 seeds in them, too. [SeedPackets.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/SeedPackets.lua) | [Report 100669](https://theindiestone.com/forums/topic/100669-x/) |
| The sandbox setting "Farming Abundance" does nothing | You get a normal harvest, whatever you have chosen. | The setting changes the harvest. | `getVegetablesNumber()` multiplies the harvest with `FarmingAmountNew`, but it returns the number from before. The mod returns the right one. [FarmingAbundance.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/FarmingAbundance.lua) | [Report 103949](https://theindiestone.com/forums/topic/103949-x/) |
| Dead plants claim to have seeds | The farm window says that they are in bloom. | It doesn't any more. | `SPlantGlobalObject:deadPlant()` sets `hasSeeds`, but the game reads `hasSeed`. The mod sets the right one. [DeadPlantSeeds.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/DeadPlantSeeds.lua) | [Report 103977](https://theindiestone.com/forums/topic/103977-x/) |
| Fertilizing goes wrong when a bag is empty, or when you only have compost | You click on three plants, but the bag is enough for two. Then your character forgets the rest of the queue, even with another bag at hand. And when you only have compost, the cursor for fertilizing takes the tool in your hand, and the tool is gone. | Your character takes the next bag. Without another one, your character goes on with the next job. The cursor works only when you have fertilizer. | All the queued actions belong to the same bag. When it's used up, the next one isn't possible, and the game drops the queue. `ISFarmingMenu:isFertilizeValid()` also counts compost, but the action then uses up what is in the hand. [Fertilizer.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/Fertilizer.lua) | [Report 104515](https://theindiestone.com/forums/topic/104515-x/) |

### Food

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| Fridges ignore "Electricity Shutoff: Disabled" | Food in them spoils as if the power were out. | Fridges and freezers keep food fresh. | The game saves 2,147,483,647 days for "Disabled". `Food.updateAge()` turns them into hours, and the number overflows. The mod sets 1,000,000 days. [PowerShutoff.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/PowerShutoff.lua) | [Report 102691](https://theindiestone.com/forums/topic/102691-x/) |
| The can, pot or bowl of an ingredient vanishes in nine recipes | A bowl of beans costs you the empty can. A cake with sugar from beets costs you the cooking pot. | You get the empty container back. | While you craft, the game doesn't hand out containers (`ItemUser.UseItem()`). So a recipe has to name them as results, and these nine don't. The mod hands them out after `ISHandcraftAction:performRecipe()`. [RecipeContainers.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/RecipeContainers.lua) | [Report on Steam](https://steamcommunity.com/app/108600/discussions/6/581690910205572426/) and [another one](https://steamcommunity.com/app/108600/discussions/6/581690910205718902/) |
| "Open and Eat" rounds a half or a quarter down to nothing | In single player, you open the can, but you eat nothing. | You eat the share that you have picked. | `RecipeCodeOnCreate.openAndEat()` divides 50 or 25 by 100 as whole numbers. The mod hands the right share to `ISEatFoodAction:new()`. [OpenAndEat.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/OpenAndEat.lua) | [Report 103179](https://theindiestone.com/forums/topic/103179-x/) |
| Your character forgets the rest of the queue after a meal out of a fridge | In single player, your character eats something up out of a fridge or another container, and then stands still. The same happens when an ingredient is used up, and then the pot doesn't get back into the fridge either. | Your character goes on with the queue. | After the meal, an `ISInventoryTransferAction` puts back what is left. In single player, it already starts before the food is gone. Then it can't find the food, and that empties the queue. The mod ends the action in that case, as the game does when the food is gone before the start. [FoodFromContainers.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/FoodFromContainers.lua) | [Report 104487](https://theindiestone.com/forums/topic/104487-x/) |
| Only the last portion of coffee or tea in a drink helps against tiredness | A mug with three portions of coffee helps only as much as a mug with one. | Each portion helps. | `EvolvedRecipe.addItem()` adds the calories and most other values of an ingredient to the dish. But the ingredient's value for tiredness replaces the one that is there. The mod adds both up after `ISAddItemInRecipe:complete()`. [CoffeeAndTea.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/CoffeeAndTea.lua) | None known |
| A can of old food gives an empty can with each dish | One can of old tomatoes gives you three empty cans or more. | You get one empty can when the food is used up. | After a dish, `EvolvedRecipe.addItem()` uses a little more of food that is rotten or nearly gone. Each time, `InventoryItem.Use()` hands out an empty can. The mod prevents that, and hands out the can itself at the end. [EmptyCans.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/EmptyCans.lua) | [Report on Steam](https://steamcommunity.com/app/108600/discussions/6/586188528590947577/) |
| The last bit of a spice can last forever | You can season with it without end, and it weighs less than nothing. | It's gone when you have used it up. | When there is less than a portion left, `EvolvedRecipe.useSpice()` takes a whole one anyway. The amount falls below zero, and the game ignores the sign. The mod removes such an item. [UsedUpSpices.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/UsedUpSpices.lua) | [Report 104181](https://theindiestone.com/forums/topic/104181-x/) and [one on Steam](https://steamcommunity.com/app/108600/discussions/6/586188069723600362/) |
| The batters for cakes and muffins take only cow's milk | Milk from sheep, milk from powder and mixed milk don't work, although other recipes take them. | The batters take all kinds of animal milk, also mixed. | `MakeCakeBatter` and `PrepareMuffins` name only the fluid `CowMilk`. The mod adds `SheepMilk` and `AnimalMilk`. [CakeMilk.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/CakeMilk.lua) | [Report 102643](https://theindiestone.com/forums/topic/102643-x/) |
| Burnt or baked food can look raw on the ground | Burnt dough looks raw, and burnt mussels look like cooked ones. Rotten mussels only look a little darker. | Burnt mussels, dough, bread and pancakes look burnt, and baked dough looks baked. Rotten mussels, sugar beets and food in forged pots look moldy. | The game looks for a model with `Cooked`, `Burnt` or `Rotten` at the end of its name (`ModelScript`). For these foods, the model is missing or has the wrong texture. The mod adds the models with `ScriptManager.addModelScript()`, and uses only shapes and textures that the game has already. [FoodModels.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/FoodModels.lua) | None known |

### Foraging

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| Foraging uses the odds for the night all day | You never find some items, such as sunflower heads. | By day, foraging uses the odds for the day. | `forageSystem.getTimeOfDayBonus()` expects true or false, but gets the text `isDay` or `isNight`. The mod translates it. [ForagingOdds.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/ForagingOdds.lua) | [Report 101325](https://theindiestone.com/forums/topic/101325-x/) |
| Foraging in the dark ignores your occupation | Park rangers, veterans, burglars and seven other occupations miss their bonus. | They get it. | `forageSystem.getDarknessEffectReduction()` looks for an object in a list that is sorted by names. The mod puts the entry where the function looks. [ForagingInTheDark.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/ForagingInTheDark.lua) | [Report 103785](https://theindiestone.com/forums/topic/103785-x/) |

### Loot

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| 15 misspelled items never turn up where they should | Some places never have boxes of .308 rounds, car magazines, books about flint knapping and more. | They turn up where the game means them to. | The loot tables have wrong names for these items, and the game skips them without a word. The mod corrects the names and lets the game read its tables again with `IsoWorld.parseDistributions()`. [LootNames.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/LootNames.lua) | [Report 103973](https://theindiestone.com/forums/topic/103973-x/) |
| The tailor's shops in Muldraugh and Rosewood have the loot of any room | You find hardly anything there that a tailor needs. | Their shelves and boxes have fabric, dyes and a tailor's tools. | The map calls their rooms `tailorworkshop` and `tailorstorage`, but the loot tables know only `tailoringworkshop`. The mod adds the two names. [TailorShops.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/TailorShops.lua) | [Report 102435](https://theindiestone.com/forums/topic/102435-x/) |
| Boxes in a leather workshop and showcases in a classroom are empty | In the leather workshop in Rosewood, about 6 of 10 boxes and shelves have nothing in them. In the classroom about the Middle Ages in Louisville, all showcases are empty. | More than 9 of 10 have something in them: also large pieces of leather in Rosewood, and weapons, tools and herbs in Louisville. | The loot tables ask for seven lists that don't exist, for example `CrateLeather_Large` instead of `CrateLeatherLarge`. The mod corrects the names. [LootListNames.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/LootListNames.lua) | [Report 104525](https://theindiestone.com/forums/topic/104525-x/) |
| Hat boxes and some cigar boxes are always empty | You open them for nothing. | They have hats, keepsakes, toys or dice in them. | The game has loot for these four kinds of boxes, but its list of all containers, `SuburbsDistributions`, leaves out three of them. The entry for the hat box takes its loot from a variable that doesn't exist. The mod adds the entries. As the game wants it for these kinds, a box that gets nothing isn't there at all. [EmptyBoxes.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/EmptyBoxes.lua) | None known |

### Multiplayer

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| Servers drop queued actions | You queue three trees, and only the first one gets cut down. "Place All" puts down one can of six. It's the same with about 80 kinds of actions, such as farming, removing grass, taking parts off a car, treating wounds and feeding animals. | Your character does everything that you have queued. | The server sends the result of an action just before the word that the action is done. So `isValid()` finds nothing left to do. That counts as a failure, and the game empties the queue. The mod lets these actions wait up to a second for the server's word. In that second, another player could take the same thing, such as a generator. So the server asks once more whether it's still there before it completes 12 of these actions. [QueuedActions.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/QueuedActions.lua) | [Report 104479](https://theindiestone.com/forums/topic/104479-x/), and [Report 97717](https://theindiestone.com/forums/topic/97717-x/) and [Report 97719](https://theindiestone.com/forums/topic/97719-x/) from version 42.20 |
| A translation or an add-on in your main menu can get you kicked from servers | The loading screen says "File doesn't exist on the client" or "File doesn't exist on the server", although you have the same files as the server. You have to restart the game. | You get in, and your translation still works. The server needs this mod for that. | `ZomboidFileSystem.loadTranslationMods()` loads mods that have nothing but texts, or no files at all, before the server's mods. It also loads the mods that they require, so these get ahead of their place. The Lua checksum depends on the order of the mods, so it no longer matches. The mod restores the server's order before the game makes the checksum. [registries.lua](mod/UnofficialProjectZomboidPatch/42/media/registries.lua), no switch | None known |
| The map can stop loading on a server | The land ends in a straight edge, and nothing loads behind it any more. You have to go a long way back or join again. It's rare. | When land is missing and none arrives for ten seconds, your game asks the server for it again. | `WorldStreamer.updateMain()` sends the requests for land first, and notes them down afterwards. An answer that arrives in between is thrown away, and the game waits for it forever. With more than 20 such requests, it sends no new ones. The mod drops the missing chunks with `IsoChunkMap.removeChunk()` and requests them again with `LoadChunkForLater()`. [MissingLand.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/MissingLand.lua) | [Report 98025](https://theindiestone.com/forums/topic/98025-x/), from version 42.20.0 |
| Zombies on a server can be invisible until they appear out of nowhere | After you have killed some zombies, about as many new ones stay invisible. They stand still and do nothing. When another player comes closer to one of them, it suddenly stands there, also in an area that you have cleared. | You see every zombie that is there. | The server gives each zombie to the game of one player, which moves it. When a zombie dies, `NetworkZombieManager.moveZombie()` often leaves this player noted in it. The server uses the same object again for the next new zombie. If that one goes to the same player, the server takes it for done already, and never tells the player's game about the zombie. The mod clears the note when the object gets used again. [InvisibleZombies.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/InvisibleZombies.lua) | [Report on Steam](https://steamcommunity.com/app/108600/discussions/6/564801682560758175/) |
| You can get stuck when you take a corpse out of a vehicle or container | On a server, the corpse can slip out of your hands and fall to the ground. After that, your character can't walk or do anything else, and no key helps. You have to leave the server and join again. | Your character can move again after a second. The corpse lies on the ground, and you can pick it up there. | The action state `grabCorpseFromContainer` ends only when the character holds the corpse. `pickUpBody`, the one for a corpse on the ground, also has a way back to `idle`. When a player is in the first one without a corpse for a second, the mod calls `setDefaultState()`. [StuckGrabbingCorpse.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/StuckGrabbingCorpse.lua) | None known |
| The invitation to a faction doesn't say which faction it is | The window says "Ann is inviting you to  faction, accept?" | It says the faction's name. | `ISFactionUI.ReceiveFactionInvite()` takes the name from the variable `factionName`, which doesn't exist. The mod puts the name into the window right after that. [FactionInvitation.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/FactionInvitation.lua) | None known |
| Servers forget the presets of your radio | You add, change or delete a preset while the walkie-talkie is on your belt. When you join the server again, the old presets are back. With a radio in a car or on a table, a preset that you delete turns into a copy of the last one for the other players. | The server remembers the presets exactly as you have set them, and everyone sees them. | `DeviceData.transmitPresets()` sends the list to the server. `GameServer.receiveRadioDeviceDataState()` finds a radio that you carry only when it's in a hand. It also only overwrites and adds presets, and it refuses a new one with the same name or frequency as another. After each change, the mod sends the whole list, and the server takes it over. If others can use the radio, too, it also sends the list to them. [RadioPresets.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/RadioPresets.lua) | [Report 104437](https://theindiestone.com/forums/topic/104437-x/) |
| A room stays dark after you take a sheet off a glass door | On a server, you take a closed sheet down, and the room is as dark as before, until something else changes the light. | It gets light at once. | The server tells the players' games that the sheet is gone. `IsoDoor.removeSheet()` then wants to give the sheet to a character, but the message names none. So it ends with an error, just before the light gets calculated again. The mod lets the server open the sheet first, because the players' games calculate the light then. The error stays in the log. [SheetsOnDoors.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/SheetsOnDoors.lua) | [Report 104477](https://theindiestone.com/forums/topic/104477-x/) |
| An animal that has rotted away stays on your screen | On a server, you see the corpse, but you can't do anything with it. It goes only when the land loads again. | It goes from your screen, too. | `IsoDeadBody.updateAnimalRotting()` takes the corpse off the server's map, but it doesn't tell the players' games. Every ten minutes of the game, the mod looks through the land around you, and removes the corpses of animals that are too old to be on the server. That is after five quarters of the time in "Time Before Corpse Removal". [RottedAnimals.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/RottedAnimals.lua) | [Report 104527](https://theindiestone.com/forums/topic/104527-x/) |

### Performance

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| Farm plants are drawn again in every frame | The frame rate is low near a big farm. | The game draws them once and keeps the picture. | All farm plants have the tile property `Translucent`, which keeps them out of the textures of the land. The mod removes it in memory. [FarmDrawing.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/FarmDrawing.lua) | None known |
| Servers send every farm plant every ten game minutes | The server pauses each time when farms are big. | The server sends only plants that have changed, a few at a time. | The mod wraps `SPlantGlobalObject:saveData()` and compares each plant with what the server sent last. [FarmUpdates.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/FarmUpdates.lua) | [Report 103851](https://theindiestone.com/forums/topic/103851-x/) |

### Vehicles

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| "Vehicle Mechanics" fails at trailers and burnt cars | You get an error, and your character walks somewhere else. | Your character walks to the vehicle. | `PathFindBehavior2.pathToVehicleAdjacent()` searches on the floor of the last walk. The mod sets the right floor in `ISPathFindAction:start()`. [VehicleMechanics.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/VehicleMechanics.lua) | [Report 104391](https://theindiestone.com/forums/topic/104391-x/) |
| "Grab Corpse From" and "Drop Corpse Into" do nothing at a vehicle that is closed | Your character only walks to the vehicle. You have to open the door or the trunk yourself first. With a corpse in your hands, you can't. | Your character opens it first. It stays open afterwards. | The functions in `corpseStorageCheck` ask whether the character can unlock the door, and the answer is no for a door that isn't locked. For a trunk, they also look for the door of a seat. The mod opens the right door, and then it calls the game's function. [CorpsesInVehicles.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/CorpsesInVehicles.lua) | None known |
| Race car radios cause an error | You get an error for each race car. | There is no error any more. | The script of their radio asks for `Vehicles.Init.Radio()`, which doesn't exist. The mod adds this function, and it does nothing. [RaceCarRadio.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/RaceCarRadio.lua) | [Report 103707](https://theindiestone.com/forums/topic/103707-x/) |

### Windows and menus

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| A right-click opens no menu when a stack has food and something else in it | You get an error instead of the menu. It happens when both have the same name. | The menu opens. It has everything except "Eat". | `ISInventoryPaneContextMenu.createMenu()` looks only at the first item of a stack to find out whether it is food. The mod puts the other item first. [MixedStacks.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/MixedStacks.lua) | [Report 104317](https://theindiestone.com/forums/topic/104317-x/) |
| "Wear" causes an error when a purse is among the selected clothes | Your character also tries to put on the purse. That does nothing, and the game reports an error. | Your character puts on the clothes and leaves the purse out. | The menu offers "Wear" as soon as one of the selected things can be worn, and then queues all of them. But a purse has no place on the body. The mod skips what has none. [WearingBags.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/WearingBags.lua) | [Report 104517](https://theindiestone.com/forums/topic/104517-x/) |
| Mods can lose their settings when you save the game's options | Mods that are switched off at that moment start with their default settings the next time. | Their settings stay in the file. Settings that the game has mixed up before come back, if they are still in the file. | All mods share one file. `PZAPI.ModOptions:save()` needs the lines of the other mods from an earlier `load()`, which doesn't always run, and it writes them without line breaks. The mod reads the lines right before the game saves. Before the game loads them, it separates the settings that share a line. [ModSettings.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/ModSettings.lua) | [Report 103801](https://theindiestone.com/forums/topic/103801-x/) and [report 103593](https://theindiestone.com/forums/topic/103593-x/) |
| Belt tooltips vanish after a drive or Esc | You can't look up what is on your belt. | They come back. | The tooltip has left the screen for good, but `ISHotbar` keeps it. The mod lets `ISHotbar:update()` create a new one. [BeltTooltips.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/BeltTooltips.lua) | [Report 104129](https://theindiestone.com/forums/topic/104129-x/) |
| The masks of doctors and engineers count as hats | You look for them in vain under "Mask" when you create a character. | They are in the list of masks. | The mod moves them from `Hat` to `Mask` in `ClothingSelectionDefinitions`. [CharacterMasks.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/CharacterMasks.lua), no switch | [Report 104117](https://theindiestone.com/forums/topic/104117-x/) |
| The crafting window can show a minute too much | A minute and a half is "02m 30s" there. | It is "01m 30s". | `ISWidgetHandCraftControl:prerender()` rounds the minutes to the nearest number before it adds the seconds. The mod rounds them down. [CraftingTime.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/CraftingTime.lua) | [Report 104453](https://theindiestone.com/forums/topic/104453-x/) and [report 103641](https://theindiestone.com/forums/topic/103641-x/) |
| The XP boosts of occupations and traits show wrong numbers | The game shows +75%, +100% and +125% for a boost of 1, 2 and 3. So you can't tell how much faster you really learn a skill. | You see how much of the XP you get: 100%, 133% and 166%. Fast Learner, Slow Learner, Crafty and Reluctant Fighter count, too. A skill without a boost gets only 25%. | The numbers are fixed texts in `ISSkillProgressBar:updateTooltip()`, `CharacterCreationProfession:drawXpBoostMap()` and `ISPlayerStatsUI:loadPerks()`. The mod shows the ones from `IsoGameCharacter.XP.AddXP()`. Sprinting gets 125% for a boost of 1, and a boost brings nothing for fitness and strength. [XpBoosts.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/XpBoosts.lua) | None known |

### World

| The bug | What it does to you | What the mod does | Technically | Report |
| --- | --- | --- | --- | --- |
| A crash breaks water containers and drying racks | After a crash of the game or the server, barrels, wells, troughs and pots on the ground lose their options and take no water, for good. | They work again as if they were new, once their land has loaded. | While land isn't loaded, the game keeps the components of these objects in `entity_data.bin`. When they are missing there, it never makes new ones. The mod does that with `GameEntityFactory`, and a joined player's game asks the server for them. [BrokenWaterContainers.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/BrokenWaterContainers.lua) | [Report on Steam](https://steamcommunity.com/app/108600/discussions/6/691996377956426825/) |
| A crate that you move very often leaves a hole in the map | When you have picked up the same crate or shelf and put it down again about 255 times, the game can't load it any more. Then a piece of land of 8 by 8 tiles is missing, with everything on it. If you carry the crate at that moment, only the crate is gone. | You can move furniture as often as you like. | While the thing is an item, `ISMoveableSpriteProps:saveThumpableParameters()` keeps a copy of its modData there. When you put the thing down, that copy gets into its own modData. So each time, there is one more copy inside the last one. The game saves them all, but it refuses to load more than 255. The mod drops the old copies. [MovedFurniture.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/MovedFurniture.lua) | [Report 104393](https://theindiestone.com/forums/topic/104393-x/) |
| Some clothes turn dark when you load a save, such as the veteran's T-shirt | The veteran's green T-shirt is nearly black, and you can't read its print any more. It's the same with 33 other kinds of clothes, such as the T-shirts of police officers, firefighters and rangers. On a server, they are dark from the start. Boilersuits and two kinds of T-shirts lose the color that you have picked for them. | Clothes keep their colors: what you wear, what lies on the ground, and what corpses and mannequins wear. | These clothes have a color in their item script, which is only for the icon. `InventoryItem.save()` saves it with each garment, and `InventoryItem.load()` takes it for a color that somebody has given to the whole garment (`setCustomColor(true)`). The game then paints the garment with it. A server sends each item in the same form. The mod takes this mark off again when the color is the one from the script. `Boilersuit`, `Tshirt_EMD` and `Tshirt_HipHop` can have any color, so the mod removes the one in their script, and the game saves the real one. [ClothingColors.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/ClothingColors.lua) | [Report on Reddit](https://www.reddit.com/r/projectzomboid/comments/1vhlc45/veteran_tshirt_texture_bug_when_you_leave_and/) |
| Zombies near you change their clothes when you load a save | In single player, a soldier at your fence can be a cook after you load the game. What such a zombie carries changes, too. | The zombies wear the same clothes as before. | A zombie gets its clothes when you first see it. By then, the game has already put it on its list of zombies, without a number for the clothes (`VirtualZombieManager.createRealZombieAlways()`). A save keeps only that list. At the event `OnZombieCreate`, the mod gives each of these zombies a number of its own, and the save keeps which clothes belong to it. [ZombieClothes.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/ZombieClothes.lua) | [Report 102045](https://theindiestone.com/forums/topic/102045-x/) |
| Zombies that play dead can be naked | A zombie that only plays dead lies there without clothes, or in the clothes of another zombie. In single player, this happens when you come back to it. On a server, it can also happen when you see it for the first time. | It wears its own clothes. | The game dresses a zombie when it draws it for the first time. For one that plays dead, `IsoZombie.render()` does so only while the zombie still needs random clothes, and not when it already has the number of its clothes. The mod dresses these zombies on the first tick after the event `OnZombieCreate`. [ZombiesPlayingDead.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/ZombiesPlayingDead.lua) | None known |
| Zombies that play dead can fly through the air, and most of them never attack | In single player, a zombie can play dead after a fall from a roof. It can be thrown up to 16 floors high when it comes into view: when you turn around to it, when you load a save, or when you come back from far away. It lands somewhere else. Most of the others lie there for good, and don't attack you even when you stand beside them. | The zombie lies where it has fallen, and it can attack when you come close. | The game lets the zombie fall over as a ragdoll. `RagdollController` takes the way of each bone since the last frame for its movement. A zombie that you don't see has no pose. So in the second frame that shows it, the game takes the whole way of each bone from zero, and that throws the zombie. When you no longer see the zombie, the game takes the ragdoll away. Without it, the zombie stays in the action state `falldown-fakedead-ragdoll`, which has no way to an attack. A save doesn't say that the zombie lies already, so it comes back standing and falls over again. The mod leaves a fall alone that you see from the beginning to the end. In all other cases, it reports the end of the fall (`ActiveAnimFinishing`), and then the game goes on to `fakedead`, its state for zombies that lie there and wait. [FlyingZombies.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/FlyingZombies.lua) | [Report on Steam](https://steamcommunity.com/app/108600/discussions/6/693124570228597197/) |
| Some zombies lie there forever after a shot, and others fall through the floor | In single player, a zombie that you have shot can stay on the ground for good. It doesn't get up, and when it is dead, you can't take anything from it. Others hang in the air or fall through the floor of an upper story, and some corpses lie in the room below. The same can happen when a car or an explosion has thrown a zombie. | The zombie gets up again, or it becomes a corpse, on the floor where it was. | In single player, such a zombie is a ragdoll, and the game goes on with it only when the ragdoll has come to rest. The physics takes the zombie's place only in steps of 1/128 square. Some zombies jump between two steps in each frame, and `RagdollController` takes that for a movement, so they never come to rest. It also rounds the height to 0.1 floors in each frame, so the height can be wrong after a few long frames. The mod puts a zombie that lies still on a whole step. After 12 seconds, it goes on with a ragdoll that still moves. When a ragdoll has come to rest, the mod gives the zombie the height of its floor. [RestlessRagdolls.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/RestlessRagdolls.lua) | [Report on Steam](https://steamcommunity.com/app/108600/discussions/0/84032037661539141/) |
| Frost makes the ground wet without rain | Below 0 °C, the ground gets darker and wetter until it is soaked. At -10 °C, that takes about three minutes of play. On grass, characters then run 17% slower and walk 10% slower, and their clothes get dirty faster. | Frozen ground stays as it is. Rain still makes it wet, and warm air still dries it. This makes winter a little easier. | While no rain falls, `IsoPuddles.update()` dries the ground, and it multiplies by the temperature in °C for that. Below 0 °C, the result is negative, so the ground gets wetter, with or without snow. The similar calculation for drying racks, `DryingCraftLogic.getDryingFactor()`, stops at 0 °C. The mod takes back in each frame what the frost adds. [WetGroundInFrost.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/WetGroundInFrost.lua) | None known |
| The helicopter can come several times on its day (this fix is off by default) | It comes back again and again for up to four hours, and each time it draws zombies to you. | It comes once. This makes the game a little easier, so you decide whether you want it. | `GameTime.update()` should end the helicopter's hours when it comes, but the line that does it changes nothing. The mod ends them. [HelicopterVisits.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/server/UnofficialProjectZomboidPatch/HelicopterVisits.lua) | [Report 104085](https://theindiestone.com/forums/topic/104085-x/) |
| A generator that is running when the power goes out needs next to no fuel (this fix is off by default) | Its fuel lasts for months, until something near it is switched on or off, or until you come back from a trip. | It needs its normal amount of fuel. This makes the game a little harder, so you decide whether you want it. | A generator counts only what the power grid doesn't supply. It doesn't count again when the grid ends, so the mod calls `IsoGenerator.setSurroundingElectricity()`. [GeneratorLoad.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/shared/UnofficialProjectZomboidPatch/GeneratorLoad.lua) | [Report 101555](https://theindiestone.com/forums/topic/101555-x/) |
| Fires can burn another item than the one you click | You click the broken bat, and the good one burns. | The one you click burns. | The menu keeps only the type of an item, and both bats have the same. The mod also looks at the name, in `ISCampingMenu.isValidFuel()` and `isValidTinder()`. [ClickedFuel.lua](mod/UnofficialProjectZomboidPatch/42/media/lua/client/UnofficialProjectZomboidPatch/ClickedFuel.lua) | [Report 103937](https://theindiestone.com/forums/topic/103937-x/) |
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

## Switch a fix on or off

The switches are in the sandbox settings, on the page "Unofficial Project Zomboid Patch". On a server, they count for all players.

All of them are on by default, except `GeneratorLoad` and `HelicopterVisits`, because these two change how hard the game is.

| Your game | Where you change the switches |
| --- | --- |
| New world in single player | In the custom sandbox settings, before the world starts |
| Running world in single player | Only in debug mode, because the game has no other menu for it |
| Server that is running | In the admin panel, under "Sandbox Options" |
| Server that is stopped | In the file `Zomboid/Server/NAME_SandboxVars.lua`, in the part `UnofficialProjectZomboidPatch`. `NAME` is the name of your server |

Most switches count at once. These 14 count from the next start of the game or the server, because the game reads its recipes,
loot tables, models and animations only then:

- **Recipes:** `CakeMilk`, `DiamondJewelry`, `FavoriteBlowTorch`, `IronIngots` and `SeedPackets`
- **Loot tables:** `EmptyBoxes`, `LootListNames`, `LootNames` and `TailorShops`
- **Others:** `FarmDrawing`, `FoodModels`, `HeadacheWithSpear`, `KnifeDefense` and `RaceCarRadio`

## Use it with other mods

The mod wraps functions of the game and calls the original ones, so it should get along with most other mods. It has been tested with
eight other mods by the same author, and with these twelve by others: AutoCook, AutoMechanics, Clean HotBar, CleanUI, Fitted Sheets,
Neat Building, Neat Crafting, NeatUI Framework, Obvious Skill Tapes, PZM Companion, True Line of Sight and Zombie Visibility Fix.

Two of them replace a part of the game that has a bug, and their own part doesn't have it. So these fixes have nothing to do there:

| Fix | Other mod |
| --- | --- |
| `BeltTooltips` | Clean HotBar |
| `CraftingTime` | Neat Crafting |

A mod can also replace a function of the game with its own copy. If a fix belongs to that function, the bug can come back, because the
game uses only one of the two. Nothing else breaks.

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

- **Loot:** `EmptyBoxes`, `LootListNames`, `LootNames` and `TailorShops` can't change a container that already has its loot.
- **Settings of other mods:** in the main menu, `ModSettings` works only while this mod is switched on there, and its switch doesn't
  count there.
- **Wounds on mannequins:** when the game has already moved a wound or a bandage to a mannequin, it stays there. "Switch Outfit" ignores
  it from then on.
- **Corpses in vehicles:** on a server, a corpse can fall to the ground beside the vehicle when you take it out or put it in. That comes
  from the game. It also happens without this mod, and at a vehicle that is open. `StuckGrabbingCorpse` only makes sure that your
  character can move again afterwards.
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
- **Zombies' clothes:** `ZombieClothes` knows only what the last save has. So zombies can still change their clothes when you go on after
  a crash. When you take the mod out of a save, the zombies near you wear ordinary clothes from then on. A server doesn't need this
  fix, because zombies get their clothes at once there.
- **Zombies that play dead:** when one of them falls in front of you, the game's ragdoll moves it, as without the mod. The zombie can sink
  into the ground for a few seconds then, because the game lets it. Until it has come to rest, it can't attack. That usually takes 4 to 8
  seconds on the ground. If it takes longer than 10, the mod gives the zombie a new ragdoll, and you may see it stir. Beside the wall of a
  house, 1 of 45 zombies still stirred like this every ten seconds. Such a zombie lies still once you look away.
- **Zombies after a shot:** it still takes a few seconds until a zombie gets up or becomes a corpse, because the game waits until its
  ragdoll has come to rest. A living zombie under a car gets up only when the car is gone. Corpses that already have a wrong height in
  your save stay as they are. On a server, zombies have no ragdolls, so `RestlessRagdolls` has nothing to do there.
- **Attacks from the ground:** a zombie that plays dead has to notice you before it attacks. So not every one attacks when you stand
  beside it.
- **Colors of clothes:** a boilersuit that has lost its color before you had this fix can't get it back. The same goes for the T-shirts
  `Tshirt_EMD` and `Tshirt_HipHop`.
- **Animals in a trailer:** `AnimalTrailers` can take an animal out of your game for up to two seconds. Until the server's next message, the
  trailer seems to have one animal less.
- **Frozen ground:** ground that was wet when the frost began stays wet until the air is warmer than 0 °C.
- **Masks:** `CharacterMasks` has no switch, because you can create a character before the game knows the sandbox settings.
- **XP boosts:** when you create a character in the main menu, `XpBoosts` is always on. The game doesn't know the sandbox settings yet.
- **Refused sprints:** the text of the moodle is the game's own. It names only heavy clothing, bags and large items, although wet
  ground, a wound or a lack of breath can be the reason too. The moodle doesn't show up when you hold an umbrella and double-tap the
  run key to sprint, which is an option of the game.
- **Joining a server:** `registries.lua` has no switch, because the game runs it before the server's sandbox settings arrive. It works
  only on servers that have this mod. It can't help when two of the server's mods have a file with the same path, and your translation
  changes the order of the two. Then switch the translation off in the main menu before you join. If your translation requires a mod
  that the server doesn't have, your skill window can show a skill of that mod. It stays at 0.
- **Queued actions:** a click on some things empties your queue before it adds the new action, for example a click on a stone, a generator
  or a piece of furniture. That's how the game works, also in single player. `QueuedActions` covers the game's own actions, and the ones
  that another mod derives from them, such as the one with which Neat Crafting puts your tools back. It doesn't cover an action that a mod
  has made in another way. A few of the game's can still drop the queue when they use up the last of something, such as the last water in
  a barrel.
- **Presets of radios:** `RadioPresets` keeps the changes that you make from now on. Presets that the server has forgotten before don't come
  back.
- **Rotted animals:** your game removes the corpse 15 to 25 minutes of the game later than the server, so that it never takes away one that
  is still there.
- **Missing land:** `MissingLand` helps when an answer of the server gets lost on its way. It can't help when the server itself can't
  load the land, or while a player is still joining.
- **Loot names without an item:** five names in the loot tables don't belong to any item of the game, so the mod leaves them out:
  `Antlers`, `FishingTackle`, `FishingTackle2`, `KnifeSmall` and `WoodenCrucibleMold`.

## See what has been tested

The mod's own checks run the game's Lua files in the game's own Lua interpreter, without starting the game. They run three times for
each fix: without the mod, with the fix, and with the fix switched off. The bug has to show without the fix, and with the fix it has to
be gone.

| Test | Result |
| --- | --- |
| Checks outside the game, on 1 January 2027 with version 42.23.0 | All 74 checks of the Lua files and all 13 checks of the animations pass |
| Farm plants that the game draws in every frame | 2,371 pictures without the mod, 0 with it |
| Messages of a server about 175 plants in 12 hours of dry weather | 12,600 without the mod, 1,348 with it |
| The same in two hours of rain | 2,100 without the mod, 760 with it |
| Joining a server with translations and add-ons in the main menu, outside the game | Without the fix, the server kicks the player in 17 of 22 cases. With it, that happens only in the one case that [the limits](#know-the-limits) describe |
| The same with the add-ons of Improved Hair Menu and More Traits Definitive Edition | Without the fix, the server kicks the player in 4 of 4 cases. With it, in none |
| The same in the real game, on a server with two players and small test mods | Without the fix, 4 of 6 joins end with a kick. With it, all 8 joins work |
| Land that never arrives, in the real game on a server with one and with two players | Without the fix, 101 of 361 parts of the map stay missing. With it, the game asks for them again after ten seconds, and all of them are there 2 to 13 seconds later |
| 15,000 tiles of driving there while nothing goes wrong, and 1,500 in single player | The fix never asks again without need, and land loads as fast as without the mod |
| The real game in single player, with version 0.3.4 and seven other mods | 109 of 110 checks passed at once, and the last one after the test was corrected |
| The same with twelve more mods, all by others, and version 0.3.5 before `DoubleForgeRecipe` and `MixedStacks` were changed | 107 of 109 checks passed at once. One failed because of the test, and the other one because `DoubleForgeRecipe` did nothing beside Neat Crafting |
| Both changed fixes beside these 19 mods, in the real game in single player, with version 0.3.5 | All 21 checks passed. Neat Crafting's window of a primitive forge shows only the better recipe, and CleanUI's menu drops all 201 things of a mixed stack |
| The new parts of version 0.3.3 in the real game, in single player and on a server with two players | All 12 checks in single player and all 13 on the server passed |
| The moodle for refused sprints there, tried on its own before it came into version 0.3.3 | All 13 checks in single player and all 15 on the server passed. The test itself made the ground wet, so real rain hasn't been tried |
| The clothes of all zombies near the player, before and after a save is loaded, in the real game in single player with version 0.3.6 | Without the fix, none of 213 zombies wears the same clothes. With it, all 205 do, three times in a row. A second computer gave the same result, with 158 zombies |
| Zombies that play dead, when a player comes back to them, in the real game in single player with version 0.3.6 | Without the fix, all 10 of them are naked. With it, none is |
| The same on a server with two players | Without the fix, up to 9 of 12 are naked for one of the players. With it, all 12 wear the same clothes for the server and for both players, in both tests |
| Zombies that play dead, after a save is loaded, in the real game in single player with version 0.3.9 | Without the fix, 6 of 16 fly through the air, and none of the 8 that the player goes to attacks. With it, all 16 lie still, three times in a row, and the second one that the player goes to attacks. The result is the same beside nineteen other mods, and on a second computer that shows 60 pictures a second |
| Zombies that fall three floors, all around the player, and play dead then, in the real game in single player with version 0.3.9 | Without the fix, 12 of 13 don't come to rest, and 11 of these fly through the air. With it, all 16 lie where they have fallen, also after the save is loaded again, and the first one that the player goes to attacks. The result is the same beside nineteen other mods. On the second computer, none of 401 zombies flew, and all of them lay where they had fallen |
| The same with version 0.4.0, which gives restless ragdolls a new one, on a second computer | All 21 checks passed at 60 and at 240 pictures a second. All 388 zombies that fell on open land came to rest, at 30, 60 and 230 pictures a second. So did 100 more while the player sped up the time 5, 20 and 40 times. Beside the walls of houses, 2 of 53 still hadn't come to rest after 40 seconds. Three of about 600 zombies hung a little above the ground, most likely because the game rounds their height |
| The same with version 0.4.3, on both computers | All 21 checks passed. Without the two fixes, 12 of 16 zombies flew through the air after the save was loaded. With them, none did, three times in a row |
| Zombies that a player shoots beside the walls of houses, on the second computer with the fix `RestlessRagdolls` of version 0.4.3 | Without the fix, 110 of 445 didn't come to rest at 100 to 240 pictures a second, and 4 of 76 at 60. With it, all 143 and all 65 came to rest |
| The height of zombies and their corpses after a shot or a fall, there, while some pictures take long | Without the fix, 35 of 41 zombies and 11 of 14 corpses were too high or too low. With it, all 95 zombies and all 44 corpses lay on their floor |
| Zombies that a bomb or a van throws, zombies under a parked van, and corpses that a player drags, there | Without the fix, some of them didn't come to rest. With it, all of them came to rest on the ground |
| New zombies after others have died, in the real game on a server with two players, with version 0.4.1 | Without the fix, 6 zombies come after 6 others have died, and neither player sees any of them. With it, both see all 6, three times in a row |
| A car that pulls a trailer with animals, there | Without the fix, the car, the trailer and the driver are nowhere after a few seconds of driving. With it, all 14 checks passed: the trailer stays on the road, and the animals are in it for everyone |
| The colors of clothes that the game saves and loads, outside the game | Without the fix, 37 of 146 kinds change their color. With it, none does |
| The veteran's T-shirt, in the real game with version 0.4.1, in single player and on a server with two players | Without the fix, it's dark on a player, on dead zombies, on a mannequin and on the ground. With it, all 5 checks in single player and all 14 on the server passed. Everybody sees its own colors everywhere, also after a save is loaded and after a player has come back from far away |
| Ground in frost, in the real game with version 0.3.4, in single player and on a server with two players | All 11 checks in single player and all 10 on the server passed. At -10 °C, dry ground stays dry with the fix. Without it, the ground is soaked after about three minutes |
| Hat boxes and three kinds of cigar boxes, 200 of each, in the real game with version 0.3.6, in single player and on a server with two players | Without the fix, all of them are empty. With it, all of them have something in them |
| A corpse in the trunk and on the back seat of a closed car, in the real game with version 0.3.6 | All 21 checks in single player and all 24 on a server passed. On the server, the corpse fell to the ground beside the car each time that the player put it in. The unchanged game does the same there |
| An invitation to a faction, in the real game on a server with two players, with version 0.3.6 | Without the fix, the name of the faction is missing. With it, the name is there, and both buttons work |
| The new parts of version 0.4.1 beside nineteen other mods, in the real game | On a server with two players, 76 of 78 checks passed at once. The other two were an error message that the game also gives without mods, and a check that was too strict. In single player, all 29 checks for the clothes passed |
| The new parts of version 0.4.2 beside the same mods, in the real game | All 84 checks on a server with two players and all 65 in single player passed |
| The new parts of version 0.4.3 beside the same mods, in the real game | On a server with two players, 43 of 46 checks passed at once. The other three failed because of the test, and not because of a mod. In single player, all 45 checks passed, among them the 21 for zombies that play dead |
| The new parts of version 0.3.6 beside other mods, in the real game | All 35 checks passed in single player with seven other mods, and all 62 on a server with two players and nineteen other mods. Version 0.3.7 passed all of its checks on that server, too |
| A corpse that slips away from a player, in the real game on a server with two players, with version 0.3.7 | Without the fix, the player got stuck in 2 of 3 tries, and no key helped. With it, the player could walk again after about two seconds, 4 times out of 4 |
| Three queued actions of the same kind, in the real game on a server with two players, with version 0.4.0 | Without the fix, the player removes only one of three patches of grass. It's the same with bushes, trees, stones, curtains, broken glass and chairs, and "Place All" puts down one can of six. With the fix, all of them get done |
| Three actions that a mod has derived from one of the game's, as Neat Crafting does to put your tools back, there with version 0.4.1 | Without the fix, one of three hammers is on the ground. With it, all three are |
| Each of the 83 kinds of actions that this fix covers, there | All of them get done, and the next action in the queue, too |
| Two players who take the same thing at the same moment, there | Only one of them gets it. This was tried with a generator, a car battery charger, a bomb, a curtain, stones, compost, a chair and a burnt car |
| The six new fixes of version 0.4.2, in the real game in single player and on a server with two players | All 17 checks in single player and all 24 on the server passed, some of them after the test was corrected. Without its fix, each bug is there. When both players take the same piece of ore at once, only one of them gets it |
| Loot in the leather workshop in Rosewood and in the classroom in Louisville, filled 60 times in the real game with version 0.4.2 | Without the fix, 35 to 40 of 100 boxes and shelves in the workshop have something in them, and none of the showcases in the classroom. With it, 93 to 96 of 100 do in both rooms |
| A crate that is moved 260 times, in the real game with version 0.4.2, in single player and on a server with two players | Without the fix, 8 by 8 tiles of land are missing after the world is loaded or the server has restarted, together with another crate there. With it, both crates are there, with what was in them |
| Presets of radios, in the real game on a server with two players, with version 0.4.3 | Without the fix, the old presets of a radio on the belt are back after the player has joined again. For a radio on the ground or in a car, the server and the other player get copies of a preset in place of the deleted ones. With it, everybody has the right presets |
| A closed sheet that a player takes off the only glass door of a room, there | Without the fix, the room stays as dark as before, with a light of 0.72 from 0 to 1. With it, the light goes up to 0.84, as without a sheet |
| The corpses of two hens that have rotted away, there | Without the fix, a player still sees them after the server has taken them away. With it, they go about 20 minutes of the game later, and the corpse of a hen that died later stays |
| Settings that the game has mixed up before, in the real game in single player, with version 0.3.5 | Without the fix, the mod starts with its default settings. With it, all settings have their values again |
| The window of a real primitive forge, in the real game in single player, with version 0.3.5 | Without the fix, it shows both recipes for iron from a bloom. With it, it shows only the better one, also after a search and with "Show All Recipes" |
| The real game on a server with two players, with version 0.3.4 and seven other mods | 139 of 143 checks passed at once, and the other 4 after the test was corrected. They also pass after a player has left and come back, and after a restart |
| The same with twelve more mods, all by others | 142 of 149 checks passed at once, and 6 more after the test was corrected. The last one failed because `DoubleForgeRecipe` did nothing beside Neat Crafting. The change of this fix in version 0.3.5 hasn't been tried on a server beside these mods |
| Version 0.3.5 and eight other mods by the same author, for an hour on a server with two players, between two test mods that keep the game busy | 558 of 572 checks passed at once, and the other 14 after the test was corrected. No failure came from a mod |
| 2,000 hard landings of animals in the real game, with version 0.2.0 | 499 errors without the fix, none with it |
| 30 cows that fall in the real game, with version 0.2.0 | Without the fix, the game goes back to the main menu in single player, and a server gets errors, 5 in one test and 14 in another. With it, all cows land without an error |
| Water containers and drying racks in the real game, with version 0.2.0, in single player and on a server with two players | Without the fix, none of them works any more after their file is gone. With it, all of them do, for the server and for both players |
| Time that the mod takes for each piece of land that loads in the real game | About 0.14 milliseconds |

In the real game, most checks look at the bug with the fix off as well. These things haven't been tested:

- **Most mods by others:** only the twelve under [Use it with other mods](#use-it-with-other-mods) have been tested.
- **A real crash:** the tests take away the file `entity_data.bin`, which a crash can leave without its newest data.
- **Frame rate:** how much faster the game is near a big farm. The checks count the pictures instead.
- **Zombies shot on a real roof or balcony:** the tests put them two floors up in the air instead.
- **Controllers:** everything was done with mouse and keyboard.

[How to contribute](CONTRIBUTING.md#run-the-checks) explains how you run the checks yourself.

## Find your way around the repository

| Folder or file | What is in it |
| --- | --- |
| [mod/UnofficialProjectZomboidPatch](mod/UnofficialProjectZomboidPatch) | The mod, as the game loads it. |
| [mod/UnofficialProjectZomboidPatch/42/media/lua](mod/UnofficialProjectZomboidPatch/42/media/lua) | One file for each fix. Each of them starts with a comment that explains the bug and the fix. |
| [mod/UnofficialProjectZomboidPatch/42/media/registries.lua](mod/UnofficialProjectZomboidPatch/42/media/registries.lua) | The fix for joining a server. The game runs this file before all other Lua files. |
| [mod/UnofficialProjectZomboidPatch/42/media/AnimSets](mod/UnofficialProjectZomboidPatch/42/media/AnimSets) | The two fixes that are animations. |
| [scripts](scripts) | The checks, the script that puts the folder for the Workshop upload together, and the one that draws the pictures. They aren't part of the mod. |
| [workshop](workshop) | The text, the picture and the newest change note for the mod's page on the Steam Workshop. |
| [CONTRIBUTING.md](CONTRIBUTING.md) | How to report a bug and how to send a fix. |

## License and credits

You need Logovore's permission before you publish the mod or parts of it elsewhere. The [license](LICENSE.md) says what you may do
without asking.

Thanks to everyone who reported these bugs, and to The Indie Stone for creating Project Zomboid. This is an unofficial fan
production for non-commercial purposes, made under the
[Indie Stone Terms](https://projectzomboid.com/blog/support/terms-conditions/).

The pictures of the mod show a front page of the Knox Knews, the newspaper of the game. Its paper and its masthead belong to The
Indie Stone. The typeface is [Old Standard](https://github.com/google/fonts/tree/main/ofl/oldstandardtt), which is free.
