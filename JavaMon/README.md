# JavaMon 0.9.5

Mob collection and speed-based turn battles for Eaglercraft 26.3 / Zeus Lua.

## Included
- Version 0.9.5: all flying mounts continuously face the player's direction, and W/S flight follows that heading. Forward flight speed is increased to 1.18; A/D no longer independently steer flying mounts.
- Version 0.9.3: flying mounts now update at a faster 0.06-second cadence with smaller movement and steering steps. Movement commands wait for the previous command to finish, preventing queued teleports from causing delayed, jerky controls. Ground mounts keep their previous movement cadence and speeds.
- Version 0.9.2: flight controls are restricted to naturally flying mount species (Happy Ghast, Ghast, Ender Dragon, Phantom and Wither); mount movement batches steering and movement into one command.
- Version 0.9.1: any known mob in your Party or Storage can be summoned if its species is physically suitable for carrying a rider; mobs added with `/javamonadd` are eligible too. The existing mount-eligible species list remains in force.
- Version 0.9.0: mount eligibility is limited to suitably large species (including Iron Golems); small humanoid mobs such as Zombies cannot carry riders. Happy Ghasts, Ghasts, Ender Dragons, Phantoms and Withers support directional flight: W/S move relative to the player's facing direction, Space rises, Ctrl descends, and Shift dismounts. All flying mounts face the player's direction; A/D do not independently steer them. Every mount keeps its visible species-and-level name tag.
- Version 0.8.7: wild mobs defeated in JavaMon battles now drop their normal Minecraft loot (subject to the world's `doMobLoot` gamerule); captured mobs still produce no drops or XP.
- Version 0.8.6: failed mob-pause commands no longer print repeated chat errors or retry continuously for the same encountered mob.
- Version 0.8.5: both the player and the wild mob receive Resistance V and Slowness X for the battle; both effects are cleared when the battle ends.
- Version 0.8.4: the player receives Resistance V for the entire battle; it is cleared when the battle ends through victory, capture or a full-party faint.
- Version 0.8.3: hostile mobs that see the player nearby trigger battles automatically, and the encountered mob's vanilla AI is paused during battle.
- Version 0.8.2: Ender Dragons now receive a much wider removal search after battle victories; Boss Mob capture chances are reduced but have a guaranteed 5% minimum.
- Version 0.8.1: strengthened defeated-mob cleanup, widened target matching, and temporarily disables mob loot around the removal command before restoring the world's original gamerule.
- Scrollable, numbered Pokédex-style JavaDex with selectable entries and detailed registered-species data.
- Fixed Move Manager selection to use the Eaglercraft list callback's actual data argument; selected moves now register before replacement.
- Defeated wild mobs are removed after battles and can drop their normal Minecraft loot; captured mobs are removed without drops or XP.
- Responsive menu reflow for different client window sizes and GUI scales.
- Smaller right-side party strip showing each party member's level and HP.
- Expanded entity recognition across Overworld, Nether, End, cave and aquatic mobs.
- JavaBalls use the white Shulker Box item model while retaining their custom capture behavior, snowball-like use handling, stack size of 32, rarity and cooldown.
- Species-specific wild level ranges independent of party level (for example, Pigs spawn at levels 1–13).
- JavaBall throws can fail; failed throws consume the ball and start a battle when used on a passive mob, while failed battle captures leave the battle active.
- JavaBall capture and wild battles for supported mobs, including a Throw JavaBall button during wild battles; captured mobs are removed without dropping items or XP.
- Pokémon's 18-type system, dual typing, type effectiveness, immunities and STAB.
- Generated signature moves for new species, plus shared type moves.
- Evolution chains that preserve level, XP and remaining HP percentage.
- Ender Dragon, Wither and Warden are standalone Boss Mobs.

## Evolution lines

| Base species | Evolution(s) |
|---|---|
| Zombie | Husk or Drowned |
| Skeleton | Stray, Bogged, Parched or Wither Skeleton |
| Pig | Hoglin or Piglin |
| Piglin | Piglin Brute or Zombie Piglin |
| Cow | Mooshroom |
| Creeper | Charged Creeper (level 25 while raining; no lightning needed) |
| Cave Spider | Spider |
| Slime | Giant Slime |
| Magma Slime | Giant Magma Slime |
| Guardian | Elder Guardian |
| Witch | Evoker |
| Evoker | Illusioner |
| Villager | Iron Golem |

Branch evolutions choose randomly between available outcomes. The Guardian-to-Elder Guardian line remains as previously agreed, with Elder Guardian as its final form. Ender Dragon, Wither and Warden are standalone Boss Mobs with no pre- or post-evolutions. Creeper weather checks use the Zeus world.weather() API.

## Installing the JavaBall model

Keep the `models` folder alongside `main.lua` and `metadata.json` when packaging the mod. The JavaBall model file must be at `models/item/javaball.json` inside the mod package. It inherits Minecraft's `minecraft:item/white_shulker_box` model.

## Controls
- P opens the JavaMon menu. Use the Party or Storage screen's Summon & Ride button to mount a successfully caught mob; W/S move and A/D steer; flying mounts also use Space to rise and Ctrl to descend. Shift dismounts.
- Hold a JavaBall in either hand and press O to throw it at the mob you're looking at.
- /javamon opens the menu.
- /javamonbattle Skeleton starts a battle demo.
- /javamonadd SpeciesName adds a species for testing.
- /javamonheal heals your party.
- /javamonride <species> summons and mounts an owned mob; /javamondismount dismisses it.
- /javamonencounters on/off toggles automatic hostile encounters.

## Notes
- Baby variants are excluded; distinct species such as Tadpole remain.
- The save model stores progression by species, so duplicates share progression.
- Charged Creeper and giant slime forms are JavaMon-only evolution species without separate vanilla entity IDs.
- New species receive generated signature moves based on their primary type.


## Commands (0.7.7)
- /javamonhelp lists commands.
- /javamonadd <species> [level] adds a mob at an optional level.
- /javamonsetlevel <species> <1-50>, /javamonsetxp <species> <xp>, and /javamonsethp <species> <hp> edit species progression.
- /javamonwildrange <species> <min> <max> sets a persistent wild level range.
- /javamonsetbattlelevel player|enemy <1-50> changes a level during battle.
- Hostile encounters now trigger automatically when a hostile mob has line of sight within 10 blocks; its AI is disabled during the battle and restored if the player loses.
- This AI pause uses local commands and therefore works in singleplayer; Eaglercraft's documented command API does not execute commands on multiplayer servers.
- JavaBalls launch as snowball projectiles; the capture attempt resolves after estimated travel time.
