## 0.9.5
- Applied player-facing model alignment and heading-relative movement to every flying mount, not just Ender Dragons.
- Increased forward flight speed for all flying mounts to 1.18 (backward speed -0.78); vertical speed is unified at 0.24.
- A/D no longer independently steer flying mounts; ground-mount steering is unchanged.

## 0.9.4
- Increased Ender Dragon flight speed and vertical movement.
- Ender Dragon model heading continuously follows the player's facing direction, including while stationary; forward/backward movement follows the player's heading.

## 0.9.3
- Increased flying-mount control updates to 0.06 seconds and reduced each movement/turn step for smoother flight.
- Added a pending-command guard so flight controls cannot build up a queue of delayed teleport commands.
- Kept ground mounts on their previous effective 0.12-second cadence and movement speeds.

## 0.9.2
- Expanded flight eligibility to the naturally flying mount species: Happy Ghast, Ghast, Ender Dragon, Phantom and Wither. Ground mounts cannot use vertical flight controls.
- Reduced mount-control command spam by lowering the update rate from 20 to about 8.3 updates per second and combining steering, forward/backward movement and vertical movement into one teleport command.

## 0.9.1
- Removed the successful-capture requirement for mounts. Any known mob owned in the Party or Storage can now be summoned, including mobs added with `/javamonadd`, provided its species is on the mount-eligible list.

## 0.9.0
- Added full directional flight controls for Happy Ghasts, Ghasts and Ender Dragons: W/S forward/back, A/D steering, Space to rise and Ctrl to descend.
- Added a physical mount-eligibility list so only caught species with a suitable rider-carrying build can be mounted. Small humanoid mobs such as Zombies and Skeletons are excluded; Iron Golems and other large mounts remain eligible.
- Preserved visible species-and-level name tags and the existing ground-mount controls.

## 0.8.9
- Restricted summoning and riding to species recorded after a successful JavaBall capture; mobs added through the testing command are not automatically eligible.
- Summoned mounts now display a visible name tag containing their species name and current level.

## 0.8.8
- Added summon-and-ride buttons for owned mobs in Party and Storage.
- Added `/javamonride <species>` and `/javamondismount` commands.
- Summoned mounts have AI disabled, preventing hostile mounts from attacking; custom WASD movement and steering work across supported mob types. Shift dismounts.

## 0.8.7
- Restored normal Minecraft loot drops for wild mobs defeated in JavaMon battles, respecting the world's `doMobLoot` gamerule.
- Kept captured mobs' removal drop-free, so catching a mob does not generate loot or XP.

## 0.8.6
- Removed the repeated chat error when JavaMon cannot pause a wild mob.
- Failed pause attempts are now silent and remembered for that encounter, preventing continuous retry spam.

## 0.8.5
- Applies Resistance V (amplifier 4) and Slowness X (amplifier 9) to both the player and the wild mob when a battle starts.
- Clears both effects from the player and the wild mob when the battle ends, including capture and full-party faint outcomes.

## 0.8.4
- Grants the player Resistance V (effect amplifier 4) when a battle starts.
- Clears the battle Resistance effect when the battle ends through victory, capture or a full-party faint.

## 0.8.3
- Reworked hostile encounters to trigger automatically when a hostile mob can see the player within 10 blocks, without requiring the player to aim at it.
- Hostile mobs have their vanilla AI disabled before the turn-based battle starts, preventing movement and normal attacks during the battle.
- If the player loses the battle, the mob's AI is restored.

## 0.8.2
- Fixed defeated Ender Dragons remaining in the world by searching a much wider area and falling back to the last known position if the dragon moves outside the entity-query radius.
- Added a 5% minimum capture chance for Boss Mobs (Ender Dragon, Wither and Warden); their normal calculated capture chance is halved to keep them harder to catch.
- Battle victories now report when a defeated wild mob could not be removed.

## 0.8.1
- Fixed defeated wild mobs remaining in the world after JavaMon battles by widening target matching and strengthening the removal command.
- Captured and battle-defeated mobs now have mob loot disabled during removal, with the world's original `doMobLoot` gamerule restored afterward.
- Retained an empty death-loot-table marker as an additional safeguard where the entity accepts the data change.

## 0.8.0
- Replaced generated/custom placeholder attacks with authentic Pokémon moves from across multiple generations.
- Added type-matched move pools for all 18 Pokémon types; dual-typed species can learn from both types.
- Added move category, power, accuracy, and PP data. Accuracy checks and per-battle PP tracking now affect battles.
- Added supported status effects for weakening attacks and healing.

## 0.7.9
- Fixed Move Manager selection: `s:list` supplies the selected item's `data` value as the second `onSelect` argument, not the full item table.
- Added a chat confirmation when a move is selected.

## 0.7.8
- Fixed Move Manager layout: equipped-slot replacement buttons now appear above the scrollable learned-move list, keeping them accessible.
- Made move selection fall back to the selected list index if the list callback omits its item argument.

## 0.7.7
- Fixed wild mob removal so a rejected death-loot data change no longer prevents the kill command from running.
- Increased the target selector radius for Withers to account for their larger hitbox.

## 0.7.6
- Made the Move Manager's learned-move list scrollable using the same selectable list widget as the JavaDex.
- Move replacement now works by selecting a learned move and then choosing an equipped slot.

## 0.7.5
- Added editing commands for species level, XP, HP, wild level ranges, and active battle levels; /javamonadd accepts an optional level.
- Added /javamonhelp.
- Hostile auto-encounters now require clear line of sight within 16 blocks.
- JavaBalls now launch as snowball projectiles and resolve captures after estimated travel time.

## 0.7.4
- Replaced party-scaled wild levels with species-specific level ranges; Pigs now roll levels 1–13.
- Added probabilistic JavaBall captures influenced by the target's level and remaining HP.
- Failed throws consume a JavaBall; a failed capture on a passive mob immediately starts a battle, while a failed in-battle capture keeps the battle going.

## 0.7.3
- Changed wild battle XP rewards to half the XP threshold required to advance from the defeated wild mob's level.
- Kept scripted/demo battle rewards at 20 XP.

## 0.7.2
- Fixed the JavaBall model file location: `items.register` resolves `models/item/javaball.json` from the mod package root, not from `assets/javamon/`.
- Kept the white Shulker Box model parent and all JavaBall behavior unchanged.

## 0.7.1
- Changed the JavaBall visual to use Minecraft's white Shulker Box item model through a bundled model override.
- Kept JavaBall stack size at 32 and preserved its existing capture behavior and item settings.

## 0.7.0
- Increased JavaBall stack size from 16 to 32.
- Kept the Minecraft Jigsaw Block item model and existing snowball-like use handling, capture logic, rarity, cooldown, tooltip and crafting recipe.

## 0.6.8
- Changed the JavaBall visual to use Minecraft's Test Instance Block item model; retained its existing item behavior, stack size, rarity, cooldown, tooltip, capture logic and recipe.

## 0.6.7
- Added a Throw JavaBall button to active wild battles, with inventory-aware disabled state and automatic battle-screen refresh after an attempt.

## 0.6.6
- Prevented captured mobs from dropping their normal loot or XP by assigning an empty death loot table before removal.

## 0.6.5
- Applied a monochrome black, charcoal and silver visual theme to menu labels and JavaDex entries.
- Restyled the party HUD with a dark panel, grey borders, silver text and neutral health indicators.

## 0.6.4
- Reduced the party HUD width, height, spacing and health-bar thickness for a less intrusive on-screen display.
- Reduced the menu's maximum width and allowed more vertical compression on smaller client windows.

## 0.6.3
- Added a compact party HUD on the right side of the screen with each party member's level and HP bar.
- Made menu widgets reflow to the current client window width and height; the layout is recalculated when the screen is rebuilt after resizing or changing GUI scale.
- Made the JavaDex list height and row height adapt to the available screen size.

## 0.6.2
- Reworked JavaDex into a numbered, scrollable Pokédex with selectable species entries.
- Added registration status, detailed type and base-stat panels, HP, learnable moves and evolution information.
- Undiscovered entries remain hidden as question marks until captured; Boss Mobs are clearly marked.

## 0.6.1
- Made the JavaDex species list vertically scrollable using the built-in list widget.
- Sorted JavaDex entries alphabetically for easier browsing.
- Replaced the incorrect Legendary classification with the Boss Mob label for Ender Dragon, Wither and Warden only.

## 0.6.0
- Expanded the species database and mob ID map across Overworld, Nether, End, caves and aquatic mobs; baby variants are excluded.
- Added evolution chains for Zombie, Skeleton, Pig, Piglin, Cow, Creeper, Cave Spider, Slime, Magma Slime, Guardian, Witch, Evoker and Villager.
- Creeper evolution requires level 25 while raining; lightning is not required.
- Reworked evolution to preserve level, XP and HP percentage through evolution chains.
- Added standalone Boss Mob classification for Ender Dragon, Wither and Warden.
- Added generated signature moves and type-based stats for new species.
- Updated JavaDex, metadata, startup text and documentation.

## 0.5.9
- Renamed Zombit, Skelshot and Creevolt to Zombie, Skeleton and Creeper, matching their original Minecraft mob names.
- Added automatic save migration for existing parties, storage, levels, XP, HP and move data.
- Display Iron Golem with its properly spaced original name.

## 0.5.8
- Replaced JavaMon's custom types with Pokémon's 18 official types.
- Added dual typing, the Pokémon type-effectiveness chart, type immunities and same-type attack bonus (STAB).
- Assigned Pokémon typings to all current mobs.
- Added shared move pools for each supported type, so mobs sharing a type can learn common moves as well as signature moves.
- Added save migration so existing mobs can learn newly introduced shared-type moves.
- Updated JavaDex typing display and project documentation.

## 0.5.7
- Expanded every species' learnset with two additional moves unlocked at levels 8 and 15.
- Added learned-move storage and a four-slot equipped move limit.
- Added a Move Management screen under each mob's Stats page, allowing learned moves to replace equipped moves at any time.
- Added healing status moves and retained weakening status moves.

## 0.5.6
- Replaced the exponential XP curve with a stepped linear curve: level 1 requires 20 XP; the requirement rises by 10 XP per level, and that per-level increase grows by 5 XP every five levels.

## 0.5.5
- Changed the level-up XP curve to 20 × 1.5^(level−1): level 1 requires 20 XP, and each following level requires 1.5 times the previous level's amount.

## 0.5.4
- Changed level-up XP requirements to an exponential curve: 20 × 2^(level−1).
- The XP progress display now shows the same requirement used by the level-up system.

## 0.5.3
- Added variable wild mob levels based on the party's average level (±3, clamped to levels 1–50).
- Wild battle HP, stats, speed and damage use the rolled encounter level.
- Newly captured mobs inherit their encounter level when first added.
- Updated player-facing terminology to refer to collected creatures as mobs.

## 0.5.2
- Added a Party-screen button to inspect each JavaMon's details.
- Stats screen displays type, level, current/max HP, XP progress, Attack, Defense, Special Attack, Special Defense, Speed, and all four moves with category and power.

# JavaMon changelog

## 0.5.1

- Rebound JavaBall throwing to **O**.
- Press O while holding a JavaBall in either hand to capture the mob you're looking at, including passive Villagers.
- The O key also attempts capture during an active wild battle.


## 0.5.0

- Added Villager as a capturable passive species.
- Added level-20 evolution: Iron Golem during daytime or Witch during nighttime.
- Evolution carries over level, XP and HP percentage.
- Added Steel and Arcane types.
- Added Iron Golem and Witch species with distinct stat profiles and moves.
- Added Weakening Hex, a status move that reduces enemy attack damage for three enemy turns.
- Updated menu, startup version and project metadata.
