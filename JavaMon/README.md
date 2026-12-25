# JavaMon 0.5.8

Mob collection and speed-based turn battles for Eaglercraft 26.3 / Zeus Lua.

## Included

- Party, Storage, JavaDex, battle demo and healing.
- Pokémon's 18-type system, including dual types, type effectiveness, immunities and same-type attack bonus (STAB).
- Shared type-based moves: mobs with the same type can learn some of the same moves, alongside their own signature moves.
- Select **View [JavaMon] Stats** in the Party screen to inspect level, XP, HP, typing, all battle stats and move details.
- Wild encounters against supported hostile mobs. Wild levels vary from three below to three above your party's average level (minimum 1, maximum 50).
- JavaBall capture for passive mobs and weakened hostile mobs.
- XP, level progression starting at 20 XP, with the per-level increase growing by 5 XP every five levels, type effectiveness and party switching.
- Newly captured mobs inherit their encounter level when first added. The current species-based save model means duplicates of one species share progression.
- Villagers can be captured and added to the party or storage.
- At level 20, owned Villagers evolve according to Minecraft's world clock:
  - Daytime: Iron Golem (Steel/Fighting-type physical tank).
  - Nighttime: Witch (Psychic-type special attacker with a weakening status move).
- Evolution preserves level, remaining XP and HP percentage.

## Current Pokémon type assignments

| JavaMon | Pokémon typing |
|---|---|
| Zombit | Ghost / Poison |
| Skelshot | Ghost |
| Creevolt | Electric |
| Cow | Normal |
| Pig | Normal |
| Sheep | Grass |
| Chicken | Normal / Flying |
| Spider | Bug / Poison |
| Villager | Normal |
| Iron Golem | Steel / Fighting |
| Witch | Psychic |

## Controls

- Press **P** to open the JavaMon menu.
- Hold a JavaBall in your main hand or offhand and press **O** to throw it at the mob you're looking at.
- Use **/javamon** to open the menu.
- Use **/javamonbattle Skelshot** for a battle demo.
- Craft JavaBalls to capture eligible mobs.

## Notes

The current save model stores progression by species name rather than by unique creature instance. As a result, if multiple Villagers are owned, they evolve together. Existing saves are migrated to include newly available shared-type moves when the mob's move list is accessed.
