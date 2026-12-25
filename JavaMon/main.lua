-- =========================================================
-- JAVAMON 0.9.4
-- Eaglercraft 26.3 / Zeus Lua Mod
-- =========================================================

-- -------------------------
-- STORAGE
-- -------------------------

storage.party = storage.party or {"Zombie"}
storage.box = storage.box or {}
storage.levels = storage.levels or {}
storage.xp = storage.xp or {}
storage.hp = storage.hp or {}
storage.learnedMoves = storage.learnedMoves or {}
storage.equippedMoves = storage.equippedMoves or {}
storage.caught = storage.caught or {}
storage.encounters = storage.encounters ~= false

-- Rename the original custom JavaMon labels to their Minecraft mob names.
-- Migrate existing saves so previously collected mobs and progression are preserved.
local legacyNames = {
    Zombit="Zombie",
    Skelshot="Skeleton",
    Creevolt="Creeper"
}
for oldName,newName in pairs(legacyNames) do
    for _,list in ipairs({storage.party,storage.box}) do
        for i,name in ipairs(list) do
            if name == oldName then list[i] = newName end
        end
    end
    for _,bucket in ipairs({
        storage.levels,storage.xp,storage.hp,
        storage.learnedMoves,storage.equippedMoves
    }) do
        if bucket[newName] == nil and bucket[oldName] ~= nil then
            bucket[newName] = bucket[oldName]
        end
        bucket[oldName] = nil
    end
end

local MAX_PARTY = 3
local page = "home"
local selectedMon = nil
local selectedDexName = "Allay"
local selectedMoveToEquip = nil
local battle = nil
local encounterTimer = 0
local encounterMessage = ""
local lastEncounterUUID = nil

-- Battle buffs use zero-based amplifiers: Resistance V = 4, Slowness X = 9.
-- Long duration keeps both effects active until the battle explicitly ends.
local function battleMobSelector(target)
    if not target or not target.type or not target.x or not target.y or not target.z then
        return nil
    end
    local radius = target.type=="minecraft:ender_dragon" and 128 or 4
    return string.format(
        "execute positioned %.3f %.3f %.3f run effect",
        target.x,target.y,target.z
    ),string.format(
        "@e[type=%s,distance=..%d,limit=1,sort=nearest]",
        target.type,radius
    )
end

local function grantBattleEffects(wildTarget)
    commands.run("effect give @s minecraft:resistance 999999 4 true",function(ok,output)
        if not ok then chat.print("JavaMon: could not apply player Resistance V: "..tostring(output)) end
    end)
    commands.run("effect give @s minecraft:slowness 999999 9 true",function(ok,output)
        if not ok then chat.print("JavaMon: could not apply player Slowness X: "..tostring(output)) end
    end)

    if wildTarget then
        local prefix,selector=battleMobSelector(wildTarget)
        if prefix and selector then
            commands.run(prefix.." give "..selector.." minecraft:resistance 999999 4 true",function(ok,output)
                if not ok then chat.print("JavaMon: could not apply mob Resistance V: "..tostring(output)) end
            end)
            commands.run(prefix.." give "..selector.." minecraft:slowness 999999 9 true",function(ok,output)
                if not ok then chat.print("JavaMon: could not apply mob Slowness X: "..tostring(output)) end
            end)
        else
            chat.print("JavaMon: could not apply battle effects to the wild mob; target data unavailable.")
        end
    end
end

local function clearBattleEffects(wildTarget)
    commands.run("effect clear @s minecraft:resistance",function(ok,output)
        if not ok then chat.print("JavaMon: could not clear player Resistance: "..tostring(output)) end
    end)
    commands.run("effect clear @s minecraft:slowness",function(ok,output)
        if not ok then chat.print("JavaMon: could not clear player Slowness: "..tostring(output)) end
    end)

    if wildTarget then
        local prefix,selector=battleMobSelector(wildTarget)
        if prefix and selector then
            commands.run(prefix.." clear "..selector.." minecraft:resistance")
            commands.run(prefix.." clear "..selector.." minecraft:slowness")
        end
    end
end

local function save()
    mod.save()
end

-- -------------------------
-- SPECIES DATABASE
-- -------------------------

local species = {
    Zombie = {
        types={"Ghost","Poison"}, hp=55, attack=65, defense=60,
        specialAttack=35, specialDefense=45, speed=35,
        moves={
            {name="Rotten Claw",power=18,category="physical"},
            {name="Grave Slam",power=25,category="physical"},
            {name="Toxic Breath",power=20,category="special"},
            {name="Dark Pulse",power=28,category="special"},
            {name="Grave Howl",power=32,category="special",level=8},
            {name="Crypt Crusher",power=40,category="physical",level=15}
        }
    },

    Skeleton = {
        types={"Ghost","Poison"}, hp=45, attack=55, defense=40,
        specialAttack=65, specialDefense=50, speed=65,
        moves={
            {name="Bone Shot",power=20,category="physical"},
            {name="Bone Barrage",power=27,category="physical"},
            {name="Shadow Bolt",power=25,category="special"},
            {name="Soul Arrow",power=32,category="special"},
            {name="Ribcage Trap",power=0,category="status",effect="weaken",level=8},
            {name="Phantom Volley",power=40,category="special",level=15}
        }
    },

    Creeper = {
        types={"Electric"}, hp=50, attack=70, defense=45,
        specialAttack=75, specialDefense=45, speed=55,
        moves={
            {name="Body Slam",power=20,category="physical"},
            {name="Spark Bite",power=25,category="physical"},
            {name="Static Burst",power=28,category="special"},
            {name="Explosion",power=38,category="special"},
            {name="Fuse Rush",power=34,category="physical",level=8},
            {name="Mega Detonation",power=48,category="special",level=15}
        }
    },

    Cow = {
        types={"Normal"}, hp=75, attack=40, defense=65,
        specialAttack=25, specialDefense=55, speed=30,
        moves={
            {name="Headbutt",power=20,category="physical"},
            {name="Stomp",power=24,category="physical"},
            {name="Milk Spray",power=15,category="special"},
            {name="Heavy Charge",power=30,category="physical"},
            {name="Pasture Slam",power=35,category="physical",level=8},
            {name="Restoring Moo",power=0,category="status",effect="heal",level=15}
        }
    },

    Pig = {
        types={"Normal"}, hp=65, attack=55, defense=50,
        specialAttack=25, specialDefense=40, speed=45,
        moves={
            {name="Tackle",power=18,category="physical"},
            {name="Tusks",power=25,category="physical"},
            {name="Mud Shot",power=20,category="special"},
            {name="Wild Charge",power=30,category="physical"},
            {name="Mud Barrage",power=34,category="special",level=8},
            {name="Boar Rush",power=42,category="physical",level=15}
        }
    },

    Sheep = {
        types={"Grass"}, hp=60, attack=40, defense=55,
        specialAttack=35, specialDefense=60, speed=35,
        moves={
            {name="Headbutt",power=18,category="physical"},
            {name="Woolly Slam",power=23,category="physical"},
            {name="Leaf Puff",power=20,category="special"},
            {name="Nature Burst",power=28,category="special"},
            {name="Bramble Guard",power=0,category="status",effect="weaken",level=8},
            {name="Verdant Crash",power=40,category="special",level=15}
        }
    },

    Chicken = {
        types={"Normal","Flying"}, hp=40, attack=35, defense=35,
        specialAttack=30, specialDefense=40, speed=70,
        moves={
            {name="Peck",power=18,category="physical"},
            {name="Wing Flap",power=20,category="physical"},
            {name="Feather Shot",power=23,category="special"},
            {name="Quick Peck",power=27,category="physical"},
            {name="Feather Storm",power=33,category="special",level=8},
            {name="Skystrike",power=42,category="physical",level=15}
        }
    },

    Spider = {
        types={"Bug","Poison"}, hp=55, attack=65, defense=45,
        specialAttack=55, specialDefense=45, speed=75,
        moves={
            {name="Bite",power=20,category="physical"},
            {name="Web Strike",power=23,category="physical"},
            {name="Venom Spit",power=28,category="special"},
            {name="Poison Fang",power=32,category="physical"},
            {name="Web Snare",power=0,category="status",effect="weaken",level=8},
            {name="Venom Burst",power=42,category="special",level=15}
        }
    },

    Villager = {
        types={"Normal"}, hp=70, attack=35, defense=60,
        specialAttack=40, specialDefense=65, speed=30,
        moves={
            {name="Trade Bonk",power=18,category="physical"},
            {name="Emerald Toss",power=22,category="special"},
            {name="Bell Chime",power=20,category="special"},
            {name="Desperate Strike",power=27,category="physical"},
            {name="Supply Drop",power=33,category="special",level=8},
            {name="Iron Gavel",power=40,category="physical",level=15}
        }
    },

    IronGolem = {
        types={"Steel","Fighting"}, hp=110, attack=100, defense=120,
        specialAttack=30, specialDefense=85, speed=20,
        moves={
            {name="Iron Fist",power=28,category="physical"},
            {name="Heavy Slam",power=35,category="physical"},
            {name="Crushing Blow",power=40,category="physical"},
            {name="Groundbreaker",power=32,category="physical"},
            {name="Fortress Stance",power=0,category="status",effect="weaken",level=8},
            {name="Colossus Quake",power=48,category="physical",level=15}
        }
    },

    Witch = {
        types={"Psychic"}, hp=65, attack=35, defense=50,
        specialAttack=95, specialDefense=85, speed=55,
        moves={
            {name="Hex Bolt",power=25,category="special"},
            {name="Weakening Hex",power=0,category="status",effect="weaken"},
            {name="Potion Burst",power=30,category="special"},
            {name="Arcane Storm",power=38,category="special"},
            {name="Cursed Mist",power=0,category="status",effect="weaken",level=8},
            {name="Eldritch Burst",power=48,category="special",level=15}
        }
    }
}


-- Expanded vanilla roster. Baby variants are intentionally omitted.
local extraSpecies = {
    Husk={"Ghost","Ground"}, Drowned={"Water","Ghost"}, Stray={"Ice","Ghost"}, CaveSpider={"Bug","Poison"},
    Bogged={"Grass","Poison"}, Parched={"Ground","Ghost"}, WitherSkeleton={"Ghost","Fire"},
    ZombieVillager={"Ghost","Poison"}, ZombiePiglin={"Ghost","Fire"},
    Piglin={"Dark","Fire"}, PiglinBrute={"Dark","Fighting"}, Hoglin={"Normal","Fighting"},
    Zoglin={"Ghost","Fighting"}, Blaze={"Fire"}, Ghast={"Ghost","Flying"},
    MagmaSlime={"Fire"}, Strider={"Fire","Ground"}, Enderman={"Dark","Psychic"},
    Endermite={"Bug"}, Silverfish={"Bug"}, Phantom={"Ghost","Flying"}, Slime={"Normal"},
    Guardian={"Water","Psychic"}, ElderGuardian={"Water","Psychic"}, Evoker={"Psychic"},
    Vindicator={"Fighting"}, Pillager={"Normal"}, Ravager={"Normal","Fighting"},
    Vex={"Ghost","Flying"}, Shulker={"Steel","Psychic"}, Breeze={"Electric","Flying"},
    Axolotl={"Water"}, Bat={"Flying"}, Bee={"Bug","Flying"}, Camel={"Ground"},
    Cat={"Normal"}, Donkey={"Ground"}, Fox={"Normal"}, Frog={"Water"}, Goat={"Normal"},
    Horse={"Normal"}, Llama={"Normal"}, Mule={"Ground"}, Ocelot={"Normal"},
    Panda={"Normal"}, Parrot={"Flying"}, PolarBear={"Ice"}, Rabbit={"Normal"}, Allay={"Fairy","Flying"}, Armadillo={"Normal"}, Creaking={"Ghost","Grass"}, HappyGhast={"Ghost","Flying"},
    Sniffer={"Grass"}, Squid={"Water"}, GlowSquid={"Water","Psychic"},
    Tadpole={"Water"}, Turtle={"Water","Ground"}, Wolf={"Normal"}, Dolphin={"Water"}, SnowGolem={"Ice"}, TraderLlama={"Normal"}, WanderingTrader={"Normal"},
    Pufferfish={"Water","Poison"}, Salmon={"Water"}, Cod={"Water"}, TropicalFish={"Water"},
    SkeletonHorse={"Ghost"}, ZombieHorse={"Ghost"},
    EnderDragon={"Dragon","Flying"}, Wither={"Ghost","Dark"}, Warden={"Dark","Fighting"}
}
local statSeeds = {
    Normal={65,55,55,40,50,50}, Fire={55,75,50,85,55,65}, Water={65,55,65,60,65,50},
    Electric={55,60,50,75,60,85}, Grass={65,55,60,65,65,45}, Ice={60,65,60,65,60,45},
    Fighting={70,85,70,45,60,55}, Poison={60,65,55,60,55,60}, Ground={75,75,75,45,55,40},
    Flying={55,60,50,60,55,80}, Psychic={60,45,55,85,80,60}, Bug={55,65,50,55,55,70},
    Rock={75,75,90,45,60,30}, Ghost={60,65,60,70,65,55}, Dragon={85,85,75,75,70,65},
    Dark={65,75,60,65,60,65}, Steel={75,80,90,55,75,35}, Fairy={65,50,65,75,80,60}
}
-- Authentic Pokémon move pools, drawing from multiple generations.
-- Each species receives moves matching its JavaMon type(s).
local pokemonMovePools = {
    Normal={
        {name="Tackle",type="Normal",power=40,category="physical",accuracy=100,pp=35,level=1},
        {name="Quick Attack",type="Normal",power=40,category="physical",accuracy=100,pp=30,level=6},
        {name="Body Slam",type="Normal",power=85,category="physical",accuracy=100,pp=15,level=12},
        {name="Hyper Beam",type="Normal",power=150,category="special",accuracy=90,pp=5,level=25},
        {name="Growl",type="Normal",power=0,category="status",accuracy=100,pp=40,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Fire={
        {name="Ember",type="Fire",power=40,category="special",accuracy=100,pp=25,level=1},
        {name="Flame Charge",type="Fire",power=50,category="physical",accuracy=100,pp=20,level=6},
        {name="Flamethrower",type="Fire",power=90,category="special",accuracy=100,pp=15,level=12},
        {name="Fire Blast",type="Fire",power=110,category="special",accuracy=85,pp=5,level=25},
        {name="Leer",type="Normal",power=0,category="status",accuracy=100,pp=30,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Water={
        {name="Water Gun",type="Water",power=40,category="special",accuracy=100,pp=25,level=1},
        {name="Aqua Jet",type="Water",power=40,category="physical",accuracy=100,pp=20,level=6},
        {name="Surf",type="Water",power=90,category="special",accuracy=100,pp=15,level=12},
        {name="Hydro Pump",type="Water",power=110,category="special",accuracy=80,pp=5,level=25},
        {name="Tail Whip",type="Normal",power=0,category="status",accuracy=100,pp=30,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Electric={
        {name="Thunder Shock",type="Electric",power=40,category="special",accuracy=100,pp=30,level=1},
        {name="Spark",type="Electric",power=65,category="physical",accuracy=100,pp=20,level=6},
        {name="Thunderbolt",type="Electric",power=90,category="special",accuracy=100,pp=15,level=12},
        {name="Thunder",type="Electric",power=110,category="special",accuracy=70,pp=10,level=25},
        {name="Thunder Wave",type="Electric",power=0,category="status",accuracy=90,pp=20,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Grass={
        {name="Vine Whip",type="Grass",power=45,category="physical",accuracy=100,pp=25,level=1},
        {name="Razor Leaf",type="Grass",power=55,category="physical",accuracy=95,pp=25,level=6},
        {name="Energy Ball",type="Grass",power=90,category="special",accuracy=100,pp=10,level=12},
        {name="Solar Beam",type="Grass",power=120,category="special",accuracy=100,pp=10,level=25},
        {name="Growl",type="Normal",power=0,category="status",accuracy=100,pp=40,effect="weaken",level=8},
        {name="Synthesis",type="Grass",power=0,category="status",accuracy=100,pp=5,effect="heal",level=18}
    },
    Ice={
        {name="Powder Snow",type="Ice",power=40,category="special",accuracy=100,pp=25,level=1},
        {name="Ice Shard",type="Ice",power=40,category="physical",accuracy=100,pp=30,level=6},
        {name="Ice Beam",type="Ice",power=90,category="special",accuracy=100,pp=10,level=12},
        {name="Blizzard",type="Ice",power=110,category="special",accuracy=70,pp=5,level=25},
        {name="Leer",type="Normal",power=0,category="status",accuracy=100,pp=30,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Fighting={
        {name="Low Kick",type="Fighting",power=50,category="physical",accuracy=100,pp=20,level=1},
        {name="Brick Break",type="Fighting",power=75,category="physical",accuracy=100,pp=15,level=6},
        {name="Close Combat",type="Fighting",power=120,category="physical",accuracy=100,pp=5,level=12},
        {name="Focus Blast",type="Fighting",power=120,category="special",accuracy=70,pp=5,level=25},
        {name="Leer",type="Normal",power=0,category="status",accuracy=100,pp=30,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Poison={
        {name="Poison Sting",type="Poison",power=15,category="physical",accuracy=100,pp=35,level=1},
        {name="Acid",type="Poison",power=40,category="special",accuracy=100,pp=30,level=6},
        {name="Sludge Bomb",type="Poison",power=90,category="special",accuracy=100,pp=10,level=12},
        {name="Gunk Shot",type="Poison",power=120,category="physical",accuracy=80,pp=5,level=25},
        {name="Toxic",type="Poison",power=0,category="status",accuracy=90,pp=10,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Ground={
        {name="Mud-Slap",type="Ground",power=20,category="special",accuracy=100,pp=10,level=1},
        {name="Bulldoze",type="Ground",power=60,category="physical",accuracy=100,pp=20,level=6},
        {name="Earthquake",type="Ground",power=100,category="physical",accuracy=100,pp=10,level=12},
        {name="Drill Run",type="Ground",power=80,category="physical",accuracy=95,pp=10,level=25},
        {name="Sand Attack",type="Ground",power=0,category="status",accuracy=100,pp=15,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Flying={
        {name="Gust",type="Flying",power=40,category="special",accuracy=100,pp=35,level=1},
        {name="Wing Attack",type="Flying",power=60,category="physical",accuracy=100,pp=35,level=6},
        {name="Air Slash",type="Flying",power=75,category="special",accuracy=95,pp=15,level=12},
        {name="Brave Bird",type="Flying",power=120,category="physical",accuracy=100,pp=15,level=25},
        {name="Tailwind",type="Flying",power=0,category="status",accuracy=100,pp=15,effect="weaken",level=8},
        {name="Roost",type="Flying",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Psychic={
        {name="Confusion",type="Psychic",power=50,category="special",accuracy=100,pp=25,level=1},
        {name="Psybeam",type="Psychic",power=65,category="special",accuracy=100,pp=20,level=6},
        {name="Psychic",type="Psychic",power=90,category="special",accuracy=100,pp=10,level=12},
        {name="Psyshock",type="Psychic",power=80,category="special",accuracy=100,pp=10,level=25},
        {name="Calm Mind",type="Psychic",power=0,category="status",accuracy=100,pp=20,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Bug={
        {name="Bug Bite",type="Bug",power=60,category="physical",accuracy=100,pp=20,level=1},
        {name="Struggle Bug",type="Bug",power=50,category="special",accuracy=100,pp=20,level=6},
        {name="X-Scissor",type="Bug",power=80,category="physical",accuracy=100,pp=15,level=12},
        {name="Bug Buzz",type="Bug",power=90,category="special",accuracy=100,pp=10,level=25},
        {name="String Shot",type="Bug",power=0,category="status",accuracy=95,pp=40,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Rock={
        {name="Rock Throw",type="Rock",power=50,category="physical",accuracy=90,pp=15,level=1},
        {name="Rock Tomb",type="Rock",power=60,category="physical",accuracy=95,pp=15,level=6},
        {name="Rock Slide",type="Rock",power=75,category="physical",accuracy=90,pp=10,level=12},
        {name="Stone Edge",type="Rock",power=100,category="physical",accuracy=80,pp=5,level=25},
        {name="Leer",type="Normal",power=0,category="status",accuracy=100,pp=30,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Ghost={
        {name="Astonish",type="Ghost",power=30,category="physical",accuracy=100,pp=15,level=1},
        {name="Shadow Sneak",type="Ghost",power=40,category="physical",accuracy=100,pp=30,level=6},
        {name="Shadow Ball",type="Ghost",power=80,category="special",accuracy=100,pp=15,level=12},
        {name="Phantom Force",type="Ghost",power=90,category="physical",accuracy=100,pp=10,level=25},
        {name="Confuse Ray",type="Ghost",power=0,category="status",accuracy=100,pp=10,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Dragon={
        {name="Dragon Breath",type="Dragon",power=60,category="special",accuracy=100,pp=20,level=1},
        {name="Dragon Claw",type="Dragon",power=80,category="physical",accuracy=100,pp=15,level=6},
        {name="Dragon Pulse",type="Dragon",power=85,category="special",accuracy=100,pp=10,level=12},
        {name="Outrage",type="Dragon",power=120,category="physical",accuracy=100,pp=10,level=25},
        {name="Scary Face",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Dark={
        {name="Bite",type="Dark",power=60,category="physical",accuracy=100,pp=25,level=1},
        {name="Feint Attack",type="Dark",power=60,category="physical",accuracy=100,pp=20,level=6},
        {name="Dark Pulse",type="Dark",power=80,category="special",accuracy=100,pp=15,level=12},
        {name="Crunch",type="Dark",power=80,category="physical",accuracy=100,pp=15,level=25},
        {name="Snarl",type="Dark",power=55,category="special",accuracy=95,pp=15,level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Steel={
        {name="Metal Claw",type="Steel",power=50,category="physical",accuracy=95,pp=35,level=1},
        {name="Bullet Punch",type="Steel",power=40,category="physical",accuracy=100,pp=30,level=6},
        {name="Iron Head",type="Steel",power=80,category="physical",accuracy=100,pp=15,level=12},
        {name="Flash Cannon",type="Steel",power=80,category="special",accuracy=100,pp=10,level=25},
        {name="Metal Sound",type="Steel",power=0,category="status",accuracy=85,pp=40,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    },
    Fairy={
        {name="Fairy Wind",type="Fairy",power=40,category="special",accuracy=100,pp=30,level=1},
        {name="Draining Kiss",type="Fairy",power=50,category="special",accuracy=100,pp=10,level=6},
        {name="Moonblast",type="Fairy",power=95,category="special",accuracy=100,pp=15,level=12},
        {name="Play Rough",type="Fairy",power=90,category="physical",accuracy=90,pp=10,level=25},
        {name="Charm",type="Fairy",power=0,category="status",accuracy=100,pp=20,effect="weaken",level=8},
        {name="Recover",type="Normal",power=0,category="status",accuracy=100,pp=10,effect="heal",level=18}
    }
}
local function generatedMoves(name,types)
    local moves={}
    local seen={}
    for _,typeName in ipairs(types) do
        for _,move in ipairs(pokemonMovePools[typeName] or pokemonMovePools.Normal) do
            if not seen[move.name] then
                local copy={}
                for key,value in pairs(move) do copy[key]=value end
                table.insert(moves,copy)
                seen[move.name]=true
            end
        end
    end
    return moves
end
for name,types in pairs(extraSpecies) do
    if not species[name] then
        local s=statSeeds[types[1]] or statSeeds.Normal
        species[name]={types=types,hp=s[1],attack=s[2],defense=s[3],specialAttack=s[4],
            specialDefense=s[5],speed=s[6],moves=generatedMoves(name,types),
            }
    end
end
local evolutionOnly={
    ["Charged Creeper"]={"Electric"},["Giant Slime"]={"Normal"},
    ["Giant Magma Slime"]={"Fire"},Mooshroom={"Grass","Normal"},
    Illusioner={"Psychic"}
}
for name,types in pairs(evolutionOnly) do
    local s=statSeeds[types[1]] or statSeeds.Normal
    species[name]={types=types,hp=s[1]+15,attack=s[2]+15,defense=s[3]+10,
        specialAttack=s[4]+10,specialDefense=s[5]+5,speed=s[6],
        moves=generatedMoves(name,types)}
end
-- Replace the old placeholder/signature attacks with authentic Pokémon moves.
for name,data in pairs(species) do
    data.moves=generatedMoves(name,data.types)
end


-- Shared moves are added to every species with the matching Pokémon type.
-- Level requirements use the same learnset progression as signature moves.
local sharedTypeMoves = {}

local function getTypes(name)
    return (species[name] or species.Zombie).types
end

local function getLearnset(name)
    local data = species[name] or species.Zombie
    local result = {}
    local seen = {}

    local function addMove(move,defaultType)
        if not seen[move.name] then
            local copy = {}
            for key,value in pairs(move) do copy[key] = value end
            copy.type = copy.type or defaultType
            table.insert(result,copy)
            seen[copy.name] = true
        end
    end

    for _,move in ipairs(data.moves) do
        addMove(move,getTypes(name)[1])
    end
    for _,typeName in ipairs(getTypes(name)) do
        for _,move in ipairs(sharedTypeMoves[typeName] or {}) do
            addMove(move,typeName)
        end
    end
    return result
end

-- Minecraft entity IDs mapped to JavaMon species.

local mobMap = {
    ["minecraft:zombie"]="Zombie",["minecraft:skeleton"]="Skeleton",
    ["minecraft:creeper"]="Creeper",["minecraft:cow"]="Cow",["minecraft:pig"]="Pig",
    ["minecraft:sheep"]="Sheep",["minecraft:chicken"]="Chicken",["minecraft:spider"]="Spider",
    ["minecraft:cave_spider"]="CaveSpider",["minecraft:villager"]="Villager",
    ["minecraft:iron_golem"]="IronGolem",["minecraft:witch"]="Witch",["minecraft:mooshroom"]="Mooshroom",["minecraft:illusioner"]="Illusioner",
    ["minecraft:husk"]="Husk",["minecraft:drowned"]="Drowned",["minecraft:stray"]="Stray",
    ["minecraft:bogged"]="Bogged",["minecraft:parched"]="Parched",
    ["minecraft:wither_skeleton"]="WitherSkeleton",["minecraft:zombie_villager"]="ZombieVillager",
    ["minecraft:zombified_piglin"]="ZombiePiglin",["minecraft:piglin"]="Piglin",
    ["minecraft:piglin_brute"]="PiglinBrute",["minecraft:hoglin"]="Hoglin",
    ["minecraft:zoglin"]="Zoglin",["minecraft:blaze"]="Blaze",["minecraft:ghast"]="Ghast",
    ["minecraft:magma_cube"]="MagmaSlime",["minecraft:strider"]="Strider",
    ["minecraft:enderman"]="Enderman",["minecraft:endermite"]="Endermite",
    ["minecraft:silverfish"]="Silverfish",["minecraft:phantom"]="Phantom",
    ["minecraft:slime"]="Slime",["minecraft:guardian"]="Guardian",
    ["minecraft:elder_guardian"]="ElderGuardian",["minecraft:evoker"]="Evoker",
    ["minecraft:vindicator"]="Vindicator",["minecraft:pillager"]="Pillager",
    ["minecraft:ravager"]="Ravager",["minecraft:vex"]="Vex",["minecraft:shulker"]="Shulker",
    ["minecraft:breeze"]="Breeze",["minecraft:axolotl"]="Axolotl",["minecraft:bat"]="Bat",["minecraft:allay"]="Allay",["minecraft:armadillo"]="Armadillo",["minecraft:creaking"]="Creaking",["minecraft:happy_ghast"]="HappyGhast",
    ["minecraft:bee"]="Bee",["minecraft:camel"]="Camel",["minecraft:cat"]="Cat",
    ["minecraft:donkey"]="Donkey",["minecraft:fox"]="Fox",["minecraft:frog"]="Frog",
    ["minecraft:goat"]="Goat",["minecraft:horse"]="Horse",["minecraft:llama"]="Llama",
    ["minecraft:mule"]="Mule",["minecraft:ocelot"]="Ocelot",["minecraft:panda"]="Panda",
    ["minecraft:parrot"]="Parrot",["minecraft:polar_bear"]="PolarBear",
    ["minecraft:rabbit"]="Rabbit",["minecraft:sniffer"]="Sniffer",["minecraft:squid"]="Squid",
    ["minecraft:glow_squid"]="GlowSquid",["minecraft:tadpole"]="Tadpole",
    ["minecraft:turtle"]="Turtle",["minecraft:wolf"]="Wolf",["minecraft:dolphin"]="Dolphin",["minecraft:snow_golem"]="SnowGolem",["minecraft:trader_llama"]="TraderLlama",["minecraft:wandering_trader"]="WanderingTrader",
    ["minecraft:pufferfish"]="Pufferfish",["minecraft:salmon"]="Salmon",
    ["minecraft:cod"]="Cod",["minecraft:tropical_fish"]="TropicalFish",
    ["minecraft:skeleton_horse"]="SkeletonHorse",["minecraft:zombie_horse"]="ZombieHorse",
    ["minecraft:ender_dragon"]="EnderDragon",["minecraft:wither"]="Wither",
    ["minecraft:warden"]="Warden"
}
local passiveMobs={}
for id in pairs(mobMap) do passiveMobs[id]=true end
for _,id in ipairs({
    "minecraft:zombie","minecraft:skeleton","minecraft:creeper","minecraft:spider",
    "minecraft:cave_spider","minecraft:husk","minecraft:drowned","minecraft:stray",
    "minecraft:bogged","minecraft:parched","minecraft:wither_skeleton",
    "minecraft:zombie_villager","minecraft:zombified_piglin","minecraft:piglin",
    "minecraft:piglin_brute","minecraft:hoglin","minecraft:zoglin","minecraft:blaze",
    "minecraft:ghast","minecraft:enderman","minecraft:endermite","minecraft:silverfish",
    "minecraft:phantom","minecraft:slime","minecraft:guardian","minecraft:elder_guardian",
    "minecraft:evoker","minecraft:vindicator","minecraft:pillager","minecraft:ravager",
    "minecraft:vex","minecraft:shulker","minecraft:breeze","minecraft:ender_dragon",
    "minecraft:wither","minecraft:warden","minecraft:enderman","minecraft:witch","minecraft:illusioner","minecraft:creaking"
}) do passiveMobs[id]=nil end
local hostileMobs={}
for id in pairs(mobMap) do if not passiveMobs[id] then hostileMobs[id]=true end end

-- -------------------------
-- BASIC FUNCTIONS
-- -------------------------

local function knownSpecies(name)
    return species[name] ~= nil
end
-- -------------------------
-- SUMMONED MOUNTS
-- -------------------------

local MOUNT_TAG = "javamon_active_mount"
local activeMountName = nil
local activeMountCanFly = false
local mountBusy = false
local mountMovePending = false
local mountControlTick = 0
local getLevel

-- Only larger creatures with a plausible rider-carrying build are mountable.
-- Ordinary humanoid-sized mobs such as Zombies and Skeletons are excluded.
local mountableSpecies = {
    Horse=true,Donkey=true,Mule=true,Camel=true,Llama=true,TraderLlama=true,
    Pig=true,Strider=true,IronGolem=true,Ravager=true,PolarBear=true,
    HappyGhast=true,Ghast=true,EnderDragon=true,Phantom=true,Wither=true
}
-- These large flying creatures receive full 3D directional controls.
local flyingMountSpecies = {
    HappyGhast=true,Ghast=true,EnderDragon=true,Phantom=true,Wither=true
}

local function ownedSpecies(name)
    for _,list in ipairs({storage.party,storage.box}) do
        for _,owned in ipairs(list) do
            if owned==name then return true end
        end
    end
    return false
end

local function caughtSpecies(name)
    for _,caughtName in ipairs(storage.caught) do
        if caughtName==name then return true end
    end
    return false
end

local function recordCaughtSpecies(name)
    if not caughtSpecies(name) then
        table.insert(storage.caught,name)
        save()
    end
end

local function entityIdForSpecies(name)
    if name=="Charged Creeper" then return "minecraft:creeper" end
    if name=="Giant Slime" then return "minecraft:slime" end
    if name=="Giant Magma Slime" then return "minecraft:magma_cube" end
    for entityId,speciesName in pairs(mobMap) do
        if speciesName==name then return entityId end
    end
    return nil
end

local function canMountSpecies(name)
    return mountableSpecies[name] == true
end

local function canFlyAsMount(name)
    return flyingMountSpecies[name] == true
end

local function mountExtraData(name)
    if name=="Charged Creeper" then return "powered:1b," end
    if name=="Giant Slime" or name=="Giant Magma Slime" then return "Size:4," end
    return ""
end

local function dismissMount(silent)
    if mountBusy then return end
    mountBusy=true
    activeMountName=nil
    activeMountCanFly=false
    commands.run("ride @s dismount",function()
        commands.run("kill @e[tag="..MOUNT_TAG.."]",function(ok,output)
            mountBusy=false
            if not silent then
                if ok then chat.print("Your summoned mob has been dismissed.")
                else chat.print("JavaMon: could not dismiss the mount: "..tostring(output)) end
            end
        end)
    end)
end

local function summonMount(name)
    if not world.exists() then return end
    if battle and not battle.over then
        chat.print("You cannot summon a mount during a battle.")
        return
    end
    if not knownSpecies(name) or not ownedSpecies(name) then
        chat.print("You can only summon a mob that is in your Party or Storage.")
        return
    end
    if not canMountSpecies(name) then
        chat.print(name.." is not built to carry a rider, so it cannot be used as a mount.")
        return
    end
    local entityId=entityIdForSpecies(name)
    if not entityId then
        chat.print(name.." does not have a rideable Minecraft entity model.")
        return
    end
    if mountBusy then return end
    mountBusy=true

    local mountLevel=getLevel(name)
    local displayName=name.." Lv."..mountLevel
    local customName='{"text":"'..displayName..'"}'
    local nbt="{Tags:["..string.format("%q",MOUNT_TAG).."],NoAI:1b,PersistenceRequired:1b,CustomName:"..string.format("%q",customName)..",CustomNameVisible:1b,"..mountExtraData(name).."}"
    commands.run("kill @e[tag="..MOUNT_TAG.."]",function()
        commands.run("execute at @s run summon "..entityId.." ~ ~ ~ "..nbt,function(spawned,spawnOutput)
            if not spawned then
                mountBusy=false
                chat.print("JavaMon: could not summon "..name..": "..tostring(spawnOutput))
                return
            end
            commands.run("ride @s mount @e[tag="..MOUNT_TAG..",limit=1,sort=nearest]",function(ridden,rideOutput)
                mountBusy=false
                if ridden then
                    activeMountName=name
                    activeMountCanFly=canFlyAsMount(name)
                    if activeMountCanFly then
                        chat.print("Riding "..name..". W/S move, A/D steer, Space rise, Ctrl descend, Shift dismounts.")
                    else
                        chat.print("Riding "..name..". W/S move, A/D steer, Shift dismounts.")
                    end
                else
                    commands.run("kill @e[tag="..MOUNT_TAG.."]")
                    chat.print("JavaMon: could not mount "..name..": "..tostring(rideOutput))
                end
            end)
        end)
    end)
end

-- Flying mounts use responsive controls; Ender Dragons are faster and
-- continuously align their heading to the player's facing direction.
timer.every(0.06,function()
    if not activeMountName or not world.exists() or game.isPaused() or mountBusy then return end
    if keys.isDown("left.shift") or keys.isDown("right.shift") then
        local dismountedName=activeMountName
        dismissMount(true)
        chat.print("Dismounted "..tostring(dismountedName)..".")
        return
    end

    mountControlTick=mountControlTick+1
    if not activeMountCanFly and mountControlTick%2==1 then return end
    if mountMovePending then return end

    local isDragon=activeMountName=="Ender Dragon"
    local forward=keys.isDown("w")
    local backward=keys.isDown("s")
    local left=keys.isDown("a")
    local right=keys.isDown("d")
    local rise=activeMountCanFly and keys.isDown("space")
    local descend=activeMountCanFly and (keys.isDown("left.ctrl") or keys.isDown("right.ctrl"))

    local localY="0"
    local localZ="0"
    local yaw="~"
    if activeMountCanFly then
        if isDragon then
            if rise and not descend then localY="0.24"
            elseif descend and not rise then localY="-0.24" end
            if forward and not backward then localZ="0.42"
            elseif backward and not forward then localZ="-0.28" end
            -- A/D do not rotate the dragon independently: its heading follows
            -- the player's camera yaw, so forward travel follows the player.
        else
            if rise and not descend then localY="0.15"
            elseif descend and not rise then localY="-0.15" end
            if forward and not backward then localZ="0.18"
            elseif backward and not forward then localZ="-0.14" end
            if left and not right then yaw="~-4.5"
            elseif right and not left then yaw="~4.5" end
        end
    else
        if forward and not backward then localZ="0.22"
        elseif backward and not forward then localZ="-0.16" end
        if left and not right then yaw="~-7"
        elseif right and not left then yaw="~7" end
    end

    -- Dragon rotation is refreshed even while stationary, keeping its model
    -- pointed where the player is looking.
    if localY~="0" or localZ~="0" or yaw~="~" or isDragon then
        mountMovePending=true
        local command
        if isDragon then
            command="execute as @e[tag="..MOUNT_TAG..",limit=1] at @s rotated as @p run tp @s ^ ^"..localY.." ^"..localZ.." ~ ~"
        else
            command="execute as @e[tag="..MOUNT_TAG..",limit=1] at @s run tp @s ^ ^"..localY.." ^"..localZ.." "..yaw.." ~"
        end
        commands.run(command,function()
            mountMovePending=false
        end)
    end
end)


getLevel=function(name)
    return storage.levels[name] or 5
end

local function getXP(name)
    return storage.xp[name] or 0
end

-- XP needed to advance from the current level:
-- Level 1 = 20, level 2 = 40, level 3 = 80, and so on.
local function xpForNextLevel(level)
    -- Starts at 20 XP. The increase is +10 per level,
    -- and that increase grows by +5 every five levels.
    local required = 20
    for currentLevel = 1, level - 1 do
        local increase = 10 + (5 * math.floor(currentLevel / 5))
        required = required + increase
    end
    return required
end

local function getStats(name,levelOverride)
    local base = species[name] or species.Zombie
    local level = levelOverride or getLevel(name)

    return {
        maxHP=base.hp + level * 5,
        attack=base.attack + level * 2,
        defense=base.defense + level * 2,
        specialAttack=base.specialAttack + level * 2,
        specialDefense=base.specialDefense + level * 2,
        speed=base.speed + level
    }
end

local function getMoves(name)
    storage.equippedMoves[name] = storage.equippedMoves[name] or {}
    storage.learnedMoves[name] = storage.learnedMoves[name] or {}
    local learned = storage.learnedMoves[name]
    local equipped = storage.equippedMoves[name]
    local changed = false

    -- Remove retired custom/generated attacks from existing saves.
    local validMoves={}
    for _,move in ipairs(getLearnset(name)) do validMoves[move.name]=true end
    for i=#learned,1,-1 do
        if not validMoves[learned[i]] then table.remove(learned,i); changed=true end
    end
    for i=#equipped,1,-1 do
        if not validMoves[equipped[i]] then table.remove(equipped,i); changed=true end
    end

    -- Teach every authentic move this species has reached the level for.
    for _,move in ipairs(getLearnset(name)) do
        if (move.level or 1) <= getLevel(name) then
            local alreadyKnown = false
            for _,known in ipairs(learned) do
                if known == move.name then alreadyKnown = true break end
            end
            if not alreadyKnown then
                table.insert(learned,move.name)
                if #equipped < 4 then
                    table.insert(equipped,move.name)
                    chat.print(name.." learned "..move.name.."!")
                else
                    chat.print(name.." can learn "..move.name.."! Manage its moves in the Stats menu.")
                end
                changed = true
            end
        end
    end

    if changed then save() end
    return equipped
end

local function findMove(name,moveName)
    for _,move in ipairs(getLearnset(name)) do
        if move.name == moveName then return move end
    end
    return nil
end

local function getMoveDetails(name)
    local result = {}
    for _,moveName in ipairs(getMoves(name)) do
        local move = findMove(name,moveName)
        if move then table.insert(result,move) end
    end
    return result
end

local function learnMovesAtLevel(name,level)
    storage.learnedMoves[name] = storage.learnedMoves[name] or {}
    local learned = storage.learnedMoves[name]
    local equipped = getMoves(name)

    for _,move in ipairs(getLearnset(name)) do
        if move.level == level then
            local alreadyKnown = false
            for _,known in ipairs(learned) do
                if known == move.name then alreadyKnown = true end
            end
            if not alreadyKnown then
                table.insert(learned,move.name)
                if #equipped < 4 then
                    table.insert(equipped,move.name)
                    chat.print(name.." learned "..move.name.."!")
                else
                    chat.print(name.." can learn "..move.name.."! Manage its moves in the Stats menu.")
                end
            end
        end
    end
    save()
end

local function equipMove(name,moveName,slot)
    local learned = storage.learnedMoves[name] or {}
    local isLearned = false
    for _,known in ipairs(learned) do
        if known == moveName then isLearned = true end
    end
    if not isLearned or not findMove(name,moveName) then return false end

    local equipped = getMoves(name)
    if not equipped[slot] then return false end
    for i,known in ipairs(equipped) do
        if known == moveName then
            chat.print(name.." already has "..moveName.." equipped.")
            return false
        end
    end
    equipped[slot] = moveName
    save()
    return true
end

local function getType(name)
    return table.concat(getTypes(name),"/")
end

local function getMaxHP(name)
    return getStats(name).maxHP
end

local function getHP(name)
    if storage.hp[name] == nil then
        storage.hp[name] = getMaxHP(name)
    end

    return math.min(storage.hp[name],getMaxHP(name))
end

local function setHP(name,amount)
    storage.hp[name] = math.max(
        0,
        math.min(amount,getMaxHP(name))
    )
    save()
end

-- Evolution rules. Branches are selected randomly between available outcomes.
-- Creepers require level 25 while raining; lightning is not required.
local evolutionRules={
    Zombie={{to="Husk",level=25},{to="Drowned",level=25}},
    Skeleton={{to="Stray",level=25},{to="Bogged",level=25},{to="Parched",level=25},{to="WitherSkeleton",level=25}},
    Pig={{to="Hoglin",level=25},{to="Piglin",level=25}},
    Piglin={{to="PiglinBrute",level=35},{to="ZombiePiglin",level=35}},
    Cow={{to="Mooshroom",level=25}},
    Creeper={{to="Charged Creeper",level=25,weather="rain"}},
    CaveSpider={{to="Spider",level=20}},
    Slime={{to="Giant Slime",level=25}},
    MagmaSlime={{to="Giant Magma Slime",level=25}},
    Guardian={{to="ElderGuardian",level=30}},
    Witch={{to="Evoker",level=30}},
    Evoker={{to="Illusioner",level=40}},
    Villager={{to="IronGolem",level=20}}
}
local function rainingNow()
    local ok,weather=pcall(world.weather)
    return ok and (weather=="rain" or weather=="thunder")
end
local function evolveSpecies(oldName,newName)
    local oldMax=getMaxHP(oldName)
    local oldHP=storage.hp[oldName]
    if oldHP==nil then oldHP=oldMax end
    local ratio=math.max(0,math.min(1,oldHP/math.max(1,oldMax)))
    local level,xp=getLevel(oldName),getXP(oldName)
    for i,n in ipairs(storage.party) do if n==oldName then storage.party[i]=newName end end
    for i,n in ipairs(storage.box) do if n==oldName then storage.box[i]=newName end end
    storage.levels[newName]=level
    storage.xp[newName]=xp
    storage.hp[newName]=math.floor(getStats(newName,level).maxHP*ratio)
    storage.learnedMoves[newName]=nil
    storage.equippedMoves[newName]=nil
    storage.levels[oldName]=nil;storage.xp[oldName]=nil;storage.hp[oldName]=nil
    storage.learnedMoves[oldName]=nil;storage.equippedMoves[oldName]=nil
    if battle then
        if battle.playerName==oldName then battle.playerName=newName;battle.playerHP=storage.hp[newName] end
        if battle.enemyName==oldName then
            local r=battle.enemyHP/math.max(1,battle.enemyMaxHP)
            battle.enemyName=newName
            battle.enemyMaxHP=getStats(newName,battle.enemyLevel).maxHP
            battle.enemyHP=math.floor(battle.enemyMaxHP*r)
        end
    end
    save()
    chat.print(oldName.." evolved into "..newName.."!")
end
local function tryEvolve(name)
    local rules=evolutionRules[name]
    if not rules or getLevel(name)<rules[1].level then return nil end
    local eligible={}
    for _,rule in ipairs(rules) do
        local ok=(getLevel(name)>=rule.level)
        if rule.weather=="rain" then ok=ok and rainingNow() end
        if ok then table.insert(eligible,rule) end
    end
    if #eligible==0 then return nil end
    local chosen=eligible[math.random(1,#eligible)]
    evolveSpecies(name,chosen.to)
    return chosen.to
end

local function checkOwnedEvolutions()
    local names={}
    local seen={}
    for _,list in ipairs({storage.party,storage.box}) do
        for _,name in ipairs(list) do
            if not seen[name] then
                seen[name]=true
                table.insert(names,name)
            end
        end
    end
    for _,name in ipairs(names) do
        local count=0
        local nextName=tryEvolve(name)
        while nextName and count<4 do
            count=count+1
            nextName=tryEvolve(nextName)
        end
    end
end

local function isInParty(name)
    for _,mon in ipairs(storage.party) do
        if mon == name then return true end
    end
    return false
end

local function isOwned(name)
    if isInParty(name) then return true end

    for _,mon in ipairs(storage.box) do
        if mon == name then return true end
    end

    return false
end

local function addJavaMon(name,startingLevel)
    if not knownSpecies(name) then
        chat.print("Unknown mob: "..tostring(name))
        return
    end

    if #storage.party < MAX_PARTY then
        table.insert(storage.party,name)
        chat.print(name.." joined your party!")
    else
        table.insert(storage.box,name)
        chat.print(name.." was sent to Storage!")
    end

    if storage.levels[name] == nil then
        storage.levels[name] = math.max(1,math.min(50,startingLevel or 5))
        storage.xp[name] = 0
        storage.hp[name] = getMaxHP(name)
    end

    save()
end

local function averagePartyLevel()
    if #storage.party == 0 then return 5 end
    local total = 0
    for _,name in ipairs(storage.party) do
        total = total + getLevel(name)
    end
    return math.max(1,math.floor(total/#storage.party))
end

-- Each species has its own wild level range. Wild levels never scale
-- with the player's party; the same species uses the same range everywhere.
local wildLevelRanges = {}
local function assignWildRange(names,minimum,maximum)
    for name in string.gmatch(names,"[^,]+") do
        name = string.gsub(name,"^%s+","")
        wildLevelRanges[name]= {minimum,maximum}
    end
end

-- Common passive mobs and early-game encounters.
assignWildRange("Pig,Cow,Sheep,Chicken,Cat,Donkey,Fox,Rabbit,Bat,Parrot,Ocelot",1,13)
assignWildRange("Villager,WanderingTrader,TraderLlama,Allay,Axolotl,Tadpole,Cod,Salmon,TropicalFish,Squid,GlowSquid",3,15)
assignWildRange("Horse,Mule,Llama,Goat,Wolf,PolarBear,Panda,Camel,Armadillo,Frog,Turtle,Dolphin,Bee,Sniffer,SnowGolem",5,18)

-- Common Overworld hostile mobs.
assignWildRange("Zombie,Skeleton,Creeper,Spider,CaveSpider,Husk,Drowned,Stray,Bogged,Parched,ZombieVillager,Slime,Silverfish,Endermite",5,20)
assignWildRange("Witch,Pillager,Vindicator,Vex,Phantom,Shulker,Breeze,Creaking",12,27)
assignWildRange("IronGolem,Guardian,ElderGuardian,Ravager",18,32)

-- Nether and End encounters.
assignWildRange("Piglin,ZombiePiglin,Hoglin,Strider,Blaze,MagmaSlime,Ghast,Zoglin,WitherSkeleton",15,32)
assignWildRange("PiglinBrute,Enderman",20,38)
assignWildRange("EnderDragon,Wither,Warden",40,50)

-- Species not explicitly listed use a modest default range.
local function rollWildLevel(speciesName)
    local savedRange = storage.wildLevelRanges and storage.wildLevelRanges[speciesName]
    local range = savedRange or wildLevelRanges[speciesName] or {5,20}
    return math.random(range[1],range[2])
end

-- -------------------------
-- TYPE EFFECTIVENESS
-- -------------------------

local typeChart = {
    Normal={Rock=0.5,Steel=0.5,Ghost=0},
    Fire={Fire=0.5,Water=0.5,Grass=2,Ice=2,Bug=2,Rock=0.5,Dragon=0.5,Steel=2},
    Water={Fire=2,Water=0.5,Grass=0.5,Ground=2,Rock=2,Dragon=0.5},
    Electric={Water=2,Electric=0.5,Grass=0.5,Ground=0,Flying=2,Dragon=0.5},
    Grass={Fire=0.5,Water=2,Grass=0.5,Poison=0.5,Ground=2,Flying=0.5,Bug=0.5,Rock=2,Dragon=0.5,Steel=0.5},
    Ice={Fire=0.5,Water=0.5,Grass=2,Ground=2,Flying=2,Dragon=2,Ice=0.5,Steel=0.5},
    Fighting={Normal=2,Ice=2,Rock=2,Dark=2,Steel=2,Poison=0.5,Flying=0.5,Psychic=0.5,Bug=0.5,Ghost=0,Fairy=0.5},
    Poison={Grass=2,Poison=0.5,Ground=0.5,Rock=0.5,Ghost=0.5,Steel=0,Fairy=2},
    Ground={Fire=2,Electric=2,Grass=0.5,Poison=2,Flying=0,Bug=0.5,Rock=2,Steel=2},
    Flying={Electric=0.5,Grass=2,Fighting=2,Bug=2,Rock=0.5,Steel=0.5},
    Psychic={Fighting=2,Poison=2,Psychic=0.5,Steel=0.5,Dark=0},
    Bug={Fire=0.5,Grass=2,Fighting=0.5,Poison=0.5,Flying=0.5,Psychic=2,Ghost=0.5,Dark=2,Steel=0.5,Fairy=0.5},
    Rock={Fire=2,Ice=2,Fighting=0.5,Ground=0.5,Flying=2,Bug=2,Steel=0.5},
    Ghost={Normal=0,Fighting=0,Ghost=2,Psychic=2,Dark=0.5},
    Dragon={Dragon=2,Steel=0.5,Fairy=0},
    Dark={Fighting=0.5,Psychic=2,Ghost=2,Dark=0.5,Fairy=0.5},
    Steel={Fire=0.5,Water=0.5,Electric=0.5,Ice=2,Rock=2,Fairy=2,Steel=0.5},
    Fairy={Fire=0.5,Fighting=2,Poison=0.5,Dragon=2,Dark=2,Steel=0.5}
}

local function effectiveness(attacker,defender)
    local multiplier = 1
    local attackType = nil
    local moveTypes = getTypes(attacker)
    -- The move's type is applied separately by calculateDamage when available.
    -- This helper accepts species names and uses the first type for legacy callers.
    attackType = moveTypes[1]
    for _,defenderType in ipairs(getTypes(defender)) do
        local row = typeChart[attackType]
        multiplier = multiplier * ((row and row[defenderType]) or 1)
    end
    return multiplier
end

local function calculateDamage(attacker,defender,move,attackerLevel,defenderLevel)
    local a = getStats(attacker,attackerLevel)
    local d = getStats(defender,defenderLevel)

    local offense
    local defense

    if move.category == "special" then
        offense = a.specialAttack
        defense = d.specialDefense
    else
        offense = a.attack
        defense = d.defense
    end

    local damage = move.power *
        (offense/math.max(1,defense))

    local moveType = move.type or getTypes(attacker)[1]
    local multiplier = 1
    for _,defenderType in ipairs(getTypes(defender)) do
        local row = typeChart[moveType]
        multiplier = multiplier * ((row and row[defenderType]) or 1)
    end
    damage = damage * multiplier

    for _,attackerType in ipairs(getTypes(attacker)) do
        if attackerType == moveType then
            damage = damage * 1.5
            break
        end
    end
    damage = damage + math.random(0,3)

    return math.max(1,math.floor(damage))
end

-- -------------------------
-- EXPERIENCE
-- -------------------------

local function gainXP(name,amount)
    storage.xp[name] = getXP(name) + amount

    local level = getLevel(name)
    local leveled = false

    while storage.xp[name] >= xpForNextLevel(level) do
        storage.xp[name] = storage.xp[name] - xpForNextLevel(level)
        level = level + 1
        storage.levels[name] = level
        leveled = true

        chat.print(name.." reached level "..level.."!")
        learnMovesAtLevel(name,level)
    end

    if leveled then
        storage.hp[name] = getMaxHP(name)
        chat.print(name.." recovered its HP!")
    end

    local evolutionCount=0
    local evolvedTo=tryEvolve(name)
    while evolvedTo and evolutionCount<4 do
        name=evolvedTo
        evolutionCount=evolutionCount+1
        evolvedTo=tryEvolve(name)
    end

    save()
end

-- -------------------------
-- MOB TARGET HELPERS
-- -------------------------

local function validMobType(id)
    return mobMap[id] ~= nil
end

local function targetFromEntity(entity)
    if not entity or not validMobType(entity.type) then
        return nil
    end

    return {
        type=entity.type,
        x=entity.x,
        y=entity.y,
        z=entity.z,
        health=entity.health,
        maxHealth=entity.maxHealth,
        uuid=entity.uuid,
        distance=entity.distance,
        species=mobMap[entity.type]
    }
end

local function targetFromLookingAt()
    if not player.exists() then return nil end

    local looking = player.lookingAt()

    if not looking or looking.type ~= "entity" then
        return nil
    end

    local target = {
        type=looking.entity,
        x=looking.x,
        y=looking.y,
        z=looking.z,
        health=looking.health,
        maxHealth=looking.maxHealth,
        uuid=looking.uuid,
        distance=looking.distance
    }

    if not validMobType(target.type) then
        return nil
    end

    target.species = mobMap[target.type]
    return target
end

local function removeWildMob(target,callback,allowDrops)
    if not target or not target.type then
        if callback then callback(false,"Invalid target") end
        return
    end

    local currentTarget = target

    -- Bosses, especially the Ender Dragon, can travel far from their
    -- encounter position during a turn-based battle. Search a wider area.
    local isDragon = target.type == "minecraft:ender_dragon"
    local entities = world.entities(isDragon and 256 or 64)

    -- Wild mobs can move during a battle, so refresh their coordinates
    -- by UUID before trying to remove them.
    if target.uuid then
        local found = nil

        if entities then
            for _,entity in ipairs(entities) do
                if entity.uuid == target.uuid and entity.type == target.type then
                    found = entity
                    break
                end
            end
        end

        if not found then
            -- The Ender Dragon can leave the normal entity-query radius while
            -- the battle is running. Fall back to its last known coordinates;
            -- the expanded kill selector below will search around that point.
            if not isDragon then
                if callback then callback(false,"The targeted mob could not be found nearby") end
                return
            end
        end

        if found then currentTarget = {
            type=found.type,
            x=found.x,
            y=found.y,
            z=found.z,
            uuid=found.uuid
        } end
    end

    if not currentTarget.x or not currentTarget.y or not currentTarget.z then
        if callback then callback(false,"Target coordinates unavailable") end
        return
    end

    -- Use a forgiving radius because entity coordinates can shift between
    -- the battle starting and the removal command being processed.
    local selectorRadius = currentTarget.type == "minecraft:ender_dragon" and 128
        or (currentTarget.type == "minecraft:wither" and 16 or 4)
    local selector = string.format(
        "@e[type=%s,distance=..%d,limit=1,sort=nearest]",
        currentTarget.type,
        selectorRadius
    )
    local positioned = string.format(
        "execute positioned %.3f %.3f %.3f run ",
        currentTarget.x,
        currentTarget.y,
        currentTarget.z
    )

    -- Battle defeats should use normal Minecraft loot rules. Captures
    -- still suppress drops and XP so catching a mob never creates free loot.
    if allowDrops then
        commands.run(positioned.."kill "..selector,function(killed,killOutput)
            if killed then
                if callback then callback(true,killOutput) end
                return
            end

            local retryRadius = currentTarget.type == "minecraft:ender_dragon" and 256
                or (currentTarget.type == "minecraft:wither" and 24 or 8)
            local retrySelector = string.format(
                "@e[type=%s,distance=..%d,limit=1,sort=nearest]",
                currentTarget.type,
                retryRadius
            )
            commands.run(positioned.."kill "..retrySelector,function(retryOK,retryOutput)
                if callback then callback(retryOK,retryOutput or killOutput) end
            end)
        end)
        return
    end

    -- Captured mobs must not drop items or XP when removed.
    local markLootTable = function(done)
        commands.run(
            positioned.."data merge entity "..selector..
                " {DeathLootTable:\"minecraft:empty\"}",
            function(marked,markOutput)
                done(marked,markOutput)
            end
        )
    end

    commands.run("gamerule doMobLoot",function(queryOK,queryOutput)
        local previousValue = nil
        if queryOK then
            previousValue = string.match(
                string.lower(tostring(queryOutput)),
                "domobloot%s*=%s*(true)"
            ) and "true" or (
                string.match(
                    string.lower(tostring(queryOutput)),
                    "domobloot%s*=%s*(false)"
                ) and "false" or nil
            )
        end

        local function killAndRestore(lootDisabled)
            local function restoreAndFinish(killed,killOutput)
                local function finish()
                    if callback then callback(killed,killOutput) end
                end

                if lootDisabled and previousValue then
                    commands.run("gamerule doMobLoot "..previousValue,function(restored,restoreOutput)
                        if not restored then
                            chat.print("JavaMon warning: could not restore doMobLoot: "..tostring(restoreOutput))
                        end
                        finish()
                    end)
                else
                    finish()
                end
            end

            commands.run(positioned.."kill "..selector,function(killed,killOutput)
                if killed then
                    restoreAndFinish(true,killOutput)
                    return
                end

                -- Retry with a larger radius if the mob moved or its hitbox
                -- was outside the first selector's range.
                local retryRadius = currentTarget.type == "minecraft:ender_dragon" and 256
                    or (currentTarget.type == "minecraft:wither" and 24 or 8)
                local retrySelector = string.format(
                    "@e[type=%s,distance=..%d,limit=1,sort=nearest]",
                    currentTarget.type,
                    retryRadius
                )
                commands.run(positioned.."kill "..retrySelector,function(retryOK,retryOutput)
                    restoreAndFinish(retryOK,retryOutput or killOutput)
                end)
            end)
        end

        if previousValue == "true" then
            commands.run("gamerule doMobLoot false",function(disabled,disableOutput)
                if disabled then
                    killAndRestore(true)
                else
                    markLootTable(function(marked)
                        if marked then
                            killAndRestore(false)
                        elseif callback then
                            callback(false,"Could not suppress mob drops: "..tostring(disableOutput))
                        end
                    end)
                end
            end)
        elseif previousValue == "false" then
            markLootTable(function(marked,markOutput)
                -- doMobLoot is already disabled, so the kill remains safe even
                -- if a special entity refuses the DeathLootTable data change.
                killAndRestore(false)
            end)
        else
            -- If the gamerule query is unavailable, only proceed when the
            -- target accepted the empty loot table. Never knowingly kill it
            -- with its normal drops enabled.
            markLootTable(function(marked,markOutput)
                if marked then
                    killAndRestore(false)
                elseif callback then
                    callback(false,"Could not suppress mob drops: "..tostring(markOutput or queryOutput))
                end
            end)
        end
    end)
end

-- -------------------------
-- CAPTURE SYSTEM
-- -------------------------

local function hasJavaBall()
    local inventory = player.inventory()

    for _,item in ipairs(inventory) do
        if item.id == "javamon:javaball" and item.count > 0 then
            return true
        end
    end

    return false
end

local startBattle
local setWildMobAI

local function captureTarget(target,fromBattle,onComplete,ballAlreadyConsumed)
    local function finishAttempt(success) if onComplete then onComplete(success) end end
    if not target then chat.print('No valid mob target found!'); finishAttempt(false); return end
    local name=target.species
    if not knownSpecies(name) then chat.print('This mob cannot be captured.'); finishAttempt(false); return end
    if not ballAlreadyConsumed and not hasJavaBall() then chat.print('You need a JavaBall!'); finishAttempt(false); return end
    if fromBattle then
        if not battle or battle.over or not battle.wildTarget then finishAttempt(false); return end
        if battle.enemyHP > battle.enemyMaxHP*0.35 then chat.print('Weaken the wild mob before capturing it!'); finishAttempt(false); return end
    elseif not passiveMobs[target.type] then chat.print('Hostile mobs must be weakened in battle!'); finishAttempt(false); return end
    local captureLevel=fromBattle and battle.enemyLevel or rollWildLevel(name)
    local healthRatio=1
    if fromBattle then healthRatio=battle.enemyHP/math.max(1,battle.enemyMaxHP)
    elseif target.health and target.maxHealth and target.maxHealth>0 then healthRatio=target.health/target.maxHealth end
    local chance=0.30+((1-math.max(0,math.min(1,healthRatio)))*0.65)-(captureLevel*0.004)
    local isBoss = name=="EnderDragon" or name=="Wither" or name=="Warden"
    if isBoss then
        -- Boss Mobs are deliberately harder to catch, but never impossible:
        -- even at full HP and high levels, the chance cannot fall below 5%.
        chance=math.max(0.05,math.min(0.90,chance*0.5))
    else
        chance=math.max(0.10,math.min(0.90,chance))
    end
    local function resolveThrow()
        if math.random()>=chance then
            chat.print(name..' broke free of the JavaBall!')
            if not fromBattle then startBattle(name,target); if battle then battle.log=name..' broke free! A battle has started.'; page='battle' end
            elseif battle and not battle.over then battle.log=name..' broke free of the JavaBall!'; battle.turn=battle.turn+1 end
            finishAttempt(false); return
        end
        removeWildMob(target,function(ok,output)
            if not ok then chat.print('Capture failed: '..tostring(output)); finishAttempt(false); return end
            recordCaughtSpecies(name)
            addJavaMon(name,captureLevel)
            if fromBattle and battle and not battle.over then battle.over=true; clearBattleEffects(battle.wildTarget); battle.log='You captured '..name..'!'; battle.captured=true; battle.wildTarget=nil end
            save(); finishAttempt(true)
        end)
    end
    if ballAlreadyConsumed then resolveThrow()
    else commands.run('clear @s javamon:javaball 1',function(ok,output)
        if not ok then chat.print('Could not use JavaBall: '..tostring(output)); finishAttempt(false); return end
        resolveThrow()
    end) end
end
local hasHeldJavaBall
local mobCanSeePlayer

local function findTargetByUUID(uuid)
    if not uuid then return nil end
    for _,entity in ipairs(world.entities(64)) do if entity.uuid==uuid then return targetFromEntity(entity) end end
    return nil
end

local function throwJavaBall(target,fromBattle)
    if not target then chat.print('Aim at a mob before throwing a JavaBall.'); return end
    if not hasHeldJavaBall() then chat.print('Hold a JavaBall in your main hand or offhand first!'); return end
    if fromBattle and (not battle or battle.over or not battle.wildTarget) then return end
    if fromBattle and battle.enemyHP>battle.enemyMaxHP*0.35 then chat.print('Weaken the wild mob before capturing it!'); return end
    if not fromBattle and not passiveMobs[target.type] then chat.print('Hostile mobs must be weakened in battle!'); return end
    local ox,oy,oz=player.eyePos()
    local yaw,pitch=math.rad(camera.yaw()),math.rad(camera.pitch())
    local speed=1.5
    local vx=-math.sin(yaw)*math.cos(pitch)*speed
    local vy=-math.sin(pitch)*speed
    local vz=math.cos(yaw)*math.cos(pitch)*speed
    local summon=string.format('summon minecraft:snowball %.3f %.3f %.3f {Motion:[%.4f,%.4f,%.4f],Tags:["javamon_ball"]}',ox,oy,oz,vx,vy,vz)
    commands.run('clear @s javamon:javaball 1',function(ok,output)
        if not ok then chat.print('Could not throw JavaBall: '..tostring(output)); return end
        commands.run(summon,function(spawned,spawnOutput)
            if not spawned then chat.print('Could not launch JavaBall: '..tostring(spawnOutput)); return end
            chat.print('JavaBall thrown!')
            local distance=target.distance or 4
            timer.after(math.max(0.15,math.min(1.5,distance/24)),function()
                local current=findTargetByUUID(target.uuid)
                if not current then
                    chat.print('The JavaBall missed!')
                    if fromBattle and battle and not battle.over then battle.log='The JavaBall missed!'; battle.turn=battle.turn+1 end
                    return
                end
                if fromBattle and battle and not battle.over then battle.wildTarget=current end
                captureTarget(current,fromBattle,nil,true)
            end)
        end)
    end)
end
-- A JavaBall must be in the player's main hand or offhand to use O.
hasHeldJavaBall = function()
    local held = player.heldItem()
    local offhand = player.offhandItem()

    return (held and held.id == "javamon:javaball" and held.count > 0)
        or (offhand and offhand.id == "javamon:javaball" and offhand.count > 0)
end

-- -------------------------
-- JAVABALL ITEM
-- -------------------------

items.register("javaball",{
    name="JavaBall",
    model="models/item/javaball.json",
    stack=32,
    rarity="uncommon",
    cooldown=0.5,
    tooltip="Capture weakened or passive mobs",

    onUse=function(e)
        if not world.exists() then return end

        if battle and not battle.over then
            if battle.wildTarget then
                throwJavaBall(battle.wildTarget,true)
            else
                chat.print("This battle has no capturable wild target.")
            end
            return
        end

        local target = targetFromLookingAt()

        if not target then
            chat.print("Look directly at a mob to capture it!")
            return
        end

        throwJavaBall(target,false)
    end
})

-- -------------------------
-- CRAFTING RECIPE
-- -------------------------

recipes.shaped({
    pattern={
        "IRI",
        "RGR",
        "IRI"
    },
    key={
        I="minecraft:iron_ingot",
        R="minecraft:redstone",
        G="minecraft:gold_ingot"
    },
    result="javamon:javaball",
    count=2
})

-- -------------------------
-- BATTLE SYSTEM
-- -------------------------

local function firstUsablePartyMember()
    for _,name in ipairs(storage.party) do
        if getHP(name) > 0 then
            return name
        end
    end

    return nil
end

local function hasOtherUsableMember(current)
    for _,name in ipairs(storage.party) do
        if name ~= current and getHP(name) > 0 then
            return true
        end
    end

    return false
end

startBattle = function(enemyName,wildTarget)
    enemyName = enemyName or "Skeleton"

    if not knownSpecies(enemyName) then
        chat.print("Unknown opponent!")
        return
    end

    local playerName = firstUsablePartyMember()

    if not playerName then
        chat.print("You have no usable mobs!")
        return
    end

    local enemyLevel = wildTarget and rollWildLevel(enemyName) or getLevel(enemyName)
    local enemyMaxHP = getStats(enemyName,enemyLevel).maxHP
    local enemyHP = enemyMaxHP

    if wildTarget and wildTarget.health and wildTarget.maxHealth
        and wildTarget.maxHealth > 0 then

        local ratio = wildTarget.health / wildTarget.maxHealth
        enemyHP = math.max(1,math.floor(enemyMaxHP * ratio))
    end

    battle = {
        playerName=playerName,
        enemyName=enemyName,
        enemyLevel=enemyLevel,
        playerHP=getHP(playerName),
        enemyHP=enemyHP,
        enemyMaxHP=enemyMaxHP,
        wildTarget=wildTarget,
        enemyAttackDownTurns=0,
        playerPP={},
        enemyPP={},
        over=false,
        needsSwitch=false,
        turn=1,
        log="A wild "..enemyName.." (Lv."..enemyLevel..") appeared!"
    }

    page = "battle"
    grantBattleEffects(wildTarget)

    -- Any wild mob involved in a battle must remain still, including
    -- passive mobs whose JavaBall capture attempt failed.
    if wildTarget and setWildMobAI then
        battle.aiFrozen=true
        setWildMobAI(wildTarget,true)
    end
end

local function finishBattle()
    if not battle then return end

    battle.over = true
    battle.needsSwitch = false
    clearBattleEffects(battle.wildTarget)

    -- Wild mobs award half the XP needed to advance from their level.
    -- Scripted/demo battles keep their original fixed 20 XP reward.
    local xpReward = battle.wildTarget and math.floor(xpForNextLevel(battle.enemyLevel) / 2) or 20
    gainXP(battle.playerName,xpReward)

    battle.log = "Victory! "..battle.enemyName..
        " (Lv."..battle.enemyLevel..") was defeated. You gained "..xpReward.." XP!"

    if battle.wildTarget then
        local defeatedTarget = battle.wildTarget
        battle.wildTarget = nil
        removeWildMob(defeatedTarget,function(removed,output)
            if not removed then
                chat.print("JavaMon: could not remove defeated "..battle.enemyName..": "..tostring(output))
            end
        end,true)
    end
end

local restoreBattleMob

local function checkFaint()
    if not battle then return end

    if battle.playerHP <= 0 then
        battle.needsSwitch = true

        if not hasOtherUsableMember(battle.playerName) then
            battle.over = true
            battle.needsSwitch = false
            clearBattleEffects(battle.wildTarget)
            battle.log = "All your mobs have fainted!"
            restoreBattleMob()
        else
            battle.log = battle.playerName..
                " fainted! Choose another mob."
        end
    end
end

local function getRemainingPP(side,move)
    local bucket=side=="player" and battle.playerPP or battle.enemyPP
    local maxPP=move.pp or 20
    if bucket[move.name]==nil then bucket[move.name]=maxPP end
    return bucket[move.name]
end

local function spendPP(side,move)
    local bucket=side=="player" and battle.playerPP or battle.enemyPP
    local remaining=getRemainingPP(side,move)
    if remaining<=0 then return false end
    bucket[move.name]=remaining-1
    return true
end

local function enemyAttack()
    if not battle or battle.over then return end
    if battle.enemyHP <= 0 then return end
    if battle.playerHP <= 0 then return end

    local moves = getMoveDetails(battle.enemyName)
    local available={}
    for _,candidate in ipairs(moves) do
        if getRemainingPP("enemy",candidate)>0 then table.insert(available,candidate) end
    end
    if #available==0 then
        battle.enemyPP={}
        available=moves
    end
    local move = available[math.random(1,#available)]
    spendPP("enemy",move)
    if math.random(1,100)>(move.accuracy or 100) then
        battle.log=battle.enemyName.." used "..move.name.." but missed!"
        battle.turn=battle.turn+1
        return
    end
    if move.category=="status" then
        if move.effect=="weaken" then battle.playerAttackDownTurns=3 end
        if move.effect=="heal" then
            local heal=math.max(10,math.floor(getStats(battle.enemyName,battle.enemyLevel).maxHP*0.2))
            battle.enemyHP=math.min(battle.enemyMaxHP,battle.enemyHP+heal)
        end
        battle.log=battle.enemyName.." used "..move.name.."!"
        battle.turn=battle.turn+1
        return
    end

    local damage = calculateDamage(
        battle.enemyName,
        battle.playerName,
        move,
        battle.enemyLevel,
        getLevel(battle.playerName)
    )

    if battle.enemyAttackDownTurns and battle.enemyAttackDownTurns > 0 then
        damage = math.max(1,math.floor(damage*0.65))
        battle.enemyAttackDownTurns = battle.enemyAttackDownTurns - 1
    end
    if battle.playerAttackDownTurns and battle.playerAttackDownTurns>0 then
        damage=math.max(1,math.floor(damage*0.65))
        battle.playerAttackDownTurns=battle.playerAttackDownTurns-1
    end

    battle.playerHP = math.max(0,battle.playerHP-damage)

    setHP(battle.playerName,battle.playerHP)

    battle.log = battle.enemyName.." used "..move.name..
        "! "..damage.." damage!"

    battle.turn = battle.turn + 1

    checkFaint()
end

local function useMove(moveIndex)
    if not battle or battle.over then return end
    if battle.needsSwitch then return end
    if battle.playerHP <= 0 or battle.enemyHP <= 0 then return end

    local moves = getMoveDetails(battle.playerName)
    local move = moves[moveIndex]

    if not move then return end

    local playerSpeed = getStats(battle.playerName).speed
    local enemySpeed = getStats(battle.enemyName,battle.enemyLevel).speed

    if enemySpeed > playerSpeed then
        enemyAttack()
        if battle.playerHP <= 0 or battle.over then return end
    end

    if not spendPP("player",move) then
        battle.log=move.name.." has no PP left!"
        if playerSpeed>=enemySpeed then enemyAttack() end
        return
    end
    if math.random(1,100)>(move.accuracy or 100) then
        battle.log=battle.playerName.." used "..move.name.." but missed!"
        if playerSpeed>=enemySpeed then enemyAttack() end
        return
    end

    if move.category == "status" then
        if move.effect == "weaken" then
            battle.enemyAttackDownTurns = 3
            battle.log = battle.playerName.." used "..move.name..
                "! The enemy's attacks were weakened for 3 turns."
        elseif move.effect == "heal" then
            local healAmount = math.max(10,math.floor(getStats(battle.playerName).maxHP*0.25))
            battle.playerHP = math.min(getStats(battle.playerName).maxHP,battle.playerHP+healAmount)
            setHP(battle.playerName,battle.playerHP)
            battle.log = battle.playerName.." used "..move.name.." and recovered "..healAmount.." HP!"
        else
            battle.log = battle.playerName.." used "..move.name.."!"
        end
    else
        local damage = calculateDamage(
            battle.playerName,
            battle.enemyName,
            move,
            getLevel(battle.playerName),
            battle.enemyLevel
        )

        battle.enemyHP = math.max(0,battle.enemyHP-damage)

        local effectivenessValue=1
        local attackingType=move.type or getTypes(battle.playerName)[1]
        for _,defenderType in ipairs(getTypes(battle.enemyName)) do
            local row=typeChart[attackingType]
            effectivenessValue=effectivenessValue*((row and row[defenderType]) or 1)
        end

        local effectText = ""

        if effectivenessValue > 1 then
            effectText = " It's super effective!"
        elseif effectivenessValue < 1 then
            effectText = " It's not very effective."
        end

        battle.log = battle.playerName.." used "..move.name..
            "! It dealt "..damage.." damage."..effectText
    end

    if battle.enemyHP <= 0 then
        finishBattle()
        return
    end

    if playerSpeed >= enemySpeed then
        enemyAttack()
    end

    if battle.enemyHP <= 0 then
        finishBattle()
    end
end

local function switchJavaMon(name,forced)
    if not battle or battle.over then return end
    if not isInParty(name) then return end
    if name == battle.playerName then return end

    if getHP(name) <= 0 then
        chat.print(name.." has fainted!")
        return
    end

    battle.playerName = name
    battle.playerHP = getHP(name)
    battle.needsSwitch = false

    battle.log = "You switched to "..name.."!"

    -- Forced switches do not give the enemy a second attack.
    if not forced then
        enemyAttack()
    end
end

-- -------------------------
-- HEALING
-- -------------------------

local function healParty()
    for _,name in ipairs(storage.party) do
        setHP(name,getMaxHP(name))
    end

    chat.print("Your party has been healed!")
end

-- Check whether a hostile mob has a clear line to the player's eyes.
local transparentSightBlocks = {
    ["minecraft:air"]=true,["minecraft:cave_air"]=true,["minecraft:void_air"]=true,
    ["minecraft:short_grass"]=true,["minecraft:tall_grass"]=true,
    ["minecraft:fern"]=true,["minecraft:large_fern"]=true,["minecraft:dead_bush"]=true,
    ["minecraft:snow"]=true,["minecraft:torch"]=true,["minecraft:wall_torch"]=true,
    ["minecraft:vine"]=true,["minecraft:glow_lichen"]=true
}
mobCanSeePlayer = function(target)
    if not target or not player.exists() then return false end
    local px,py,pz = player.eyePos()
    local mx,my,mz = target.x,target.y+1.0,target.z
    if not px or not mx then return false end
    local dx,dy,dz = px-mx,py-my,pz-mz
    local distance = math.sqrt(dx*dx+dy*dy+dz*dz)
    if distance > 16 then return false end
    local steps = math.max(1,math.ceil(distance*2))
    for step=1,steps-1 do
        local t=step/steps
        local block=world.block(mx+dx*t,my+dy*t,mz+dz*t)
        if block and not transparentSightBlocks[block] then return false end
    end
    return true
end
-- -------------------------
-- HOSTILE ENCOUNTERS AND BATTLE FREEZE
-- -------------------------

-- Eaglercraft exposes no event for damage dealt by a mob to the player.
-- Instead, hostile mobs are detected before they reach melee range, then
-- their vanilla AI is disabled for the duration of the turn-based battle.
setWildMobAI = function(target,enabled,callback)
    if not target or not target.type or not target.x or not target.y or not target.z then
        if callback then callback(false,"Target data unavailable") end
        return
    end

    local radius = target.type=="minecraft:ender_dragon" and 128 or 4
    local selector = string.format(
        "@e[type=%s,distance=..%d,limit=1,sort=nearest]",
        target.type,radius
    )
    local command = string.format(
        "execute positioned %.3f %.3f %.3f run data merge entity %s {NoAI:%s}",
        target.x,target.y,target.z,selector,enabled and "1b" or "0b"
    )
    commands.run(command,function(ok,output)
        if callback then callback(ok,output) end
    end)
end

restoreBattleMob = function()
    if battle and battle.wildTarget then
        local target=battle.wildTarget
        battle.wildTarget=nil
        clearBattleEffects(target)
        setWildMobAI(target,false)
    end
end

on("tick",function()
    if not world.exists() then return end
    checkOwnedEvolutions()

    if not storage.encounters then
        lastEncounterUUID=nil
        return
    end
    if battle~=nil or page=="battle" then return end

    encounterTimer=encounterTimer+1
    if encounterTimer<2 then return end
    encounterTimer=0
    if not firstUsablePartyMember() then return end

    -- Start a battle when a hostile mob can see the player nearby. The
    -- encounter radius is shorter than the sight radius to give NoAI time
    -- to be applied before the mob can land a melee hit.
    local nearby=world.entities(16) or {}
    for _,entity in ipairs(nearby) do
        if hostileMobs[entity.type] then
            local target=targetFromEntity(entity)
            local targetKey = target and (target.uuid or string.format(
                "%s:%.1f:%.1f:%.1f",target.species,target.x or 0,target.y or 0,target.z or 0
            ))
            if target and (not target.distance or target.distance<=10)
                and mobCanSeePlayer(target)
                and targetKey~=lastEncounterUUID then

                lastEncounterUUID=targetKey
                setWildMobAI(target,true,function(frozen,output)
                    if not frozen then
                        -- Keep this encounter marked as attempted and fail silently.
                        -- Otherwise a command failure would print/retry every few ticks.
                        return
                    end
                    if battle==nil and page~="battle" then
                        startBattle(target.species,target)
                        if battle then
                            battle.aiFrozen=true
                            chat.print("A wild "..target.species.." appeared! Its movement is paused during battle.")
                        else
                            setWildMobAI(target,false)
                        end
                    else
                        setWildMobAI(target,false)
                    end
                end)
                return
            end
        end
    end
end)

-- -------------------------
-- MENU
-- -------------------------

local function openMenu()
    local screen

    screen = ui.screen({
        title="JavaMon | Collection",
        background=true,
        pause=true,

        init=function(s)
        local function styledLabel(options)
            local labelText = tostring(options.text or "")
            local upperText = string.upper(labelText)
            options.color = options.color or (
                labelText == "JAVAMON" and "#FFFFFFFF" or
                (upperText == labelText and #labelText > 2 and "#FFD0D0D0" or "#FFAAAAAA")
            )
            options.shadow = true
            return s:label(options)
        end

            styledLabel({
                text="JAVAMON",
                centered=true
            })

            styledLabel({
                text="VERSION 0.8.8  /  MOB COLLECTION",
                centered=true
            })

            -- HOME
            if page == "home" then
                styledLabel({
                    text="Welcome to the mob collection!",
                    centered=true
                })

                s:button({
                    text="Party",
                    onClick=function()
                        page="party"
                        s:rebuild()
                    end
                })

                s:button({
                    text="Storage",
                    onClick=function()
                        page="storage"
                        s:rebuild()
                    end
                })

                s:button({
                    text="JavaDex",
                    onClick=function()
                        page="dex"
                        s:rebuild()
                    end
                })

                s:button({
                    text="Battle Demo",
                    onClick=function()
                        startBattle("Skeleton")
                        s:rebuild()
                    end
                })

                s:button({
                    text="Heal Party",
                    onClick=function()
                        healParty()
                        s:rebuild()
                    end
                })

                s:button({
                    text="Wild Encounters: "..(
                        storage.encounters and "ON" or "OFF"
                    ),
                    onClick=function()
                        storage.encounters = not storage.encounters
                        save()
                        s:rebuild()
                    end
                })

                styledLabel({
                    text="Craft JavaBalls using iron, gold and redstone."
                })

            -- PARTY
            elseif page == "party" then
                styledLabel({
                    text="ACTIVE MOBS ("..#storage.party.."/3)"
                })

                if #storage.party == 0 then
                    styledLabel({text="Your party is empty."})
                end

                for i,name in ipairs(storage.party) do
                    local mon = name
                    local index = i

                    styledLabel({
                        text=mon.." Lv."..getLevel(mon)..
                            " HP "..getHP(mon).."/"..getMaxHP(mon)
                    })

                    s:button({
                        text="View "..mon.." Stats",
                        onClick=function()
                            selectedMon=mon
                            page="mon_stats"
                            s:rebuild()
                        end
                    })

                    s:button({
                        text="Summon & Ride "..mon,
                        onClick=function()
                            summonMount(mon)
                        end
                    })

                    s:button({
                        text="Move "..mon.." to Storage",
                        onClick=function()
                            if #storage.party <= 1 then
                                chat.print("Keep at least one mob!")
                                return
                            end

                            table.insert(storage.box,mon)
                            table.remove(storage.party,index)

                            save()
                            s:rebuild()
                        end
                    })
                end

                styledLabel({text="ADD FROM STORAGE"})

                for i,name in ipairs(storage.box) do
                    local mon = name
                    local index = i

                    if #storage.party < MAX_PARTY then
                        s:button({
                            text="Add "..mon.." to Party",
                            onClick=function()
                                table.insert(storage.party,mon)
                                table.remove(storage.box,index)

                                save()
                                s:rebuild()
                            end
                        })
                    end
                end

            -- JAVAMON STATS
            elseif page == "mon_stats" and selectedMon and knownSpecies(selectedMon) then
                local mon = selectedMon
                local stats = getStats(mon)
                local base = species[mon]
                local level = getLevel(mon)
                local xp = getXP(mon)
                local xpNeeded = xpForNextLevel(level)

                styledLabel({text=mon.." - MOB DETAILS"})
                styledLabel({text="Type: "..getType(mon)})
                styledLabel({text="Level: "..level})
                styledLabel({text="HP: "..getHP(mon).."/"..stats.maxHP})
                styledLabel({text="XP: "..xp.."/"..xpNeeded.." (next level)"})
                styledLabel({text="BATTLE STATS"})
                styledLabel({text="Attack: "..stats.attack})
                styledLabel({text="Defense: "..stats.defense})
                styledLabel({text="Special Attack: "..stats.specialAttack})
                styledLabel({text="Special Defense: "..stats.specialDefense})
                styledLabel({text="Speed: "..stats.speed})
                styledLabel({text="MOVES"})
                for i,move in ipairs(getMoveDetails(mon)) do
                    styledLabel({
                        text=i..". "..move.name.." | "..move.category..
                            " | Power: "..move.power
                    })
                end

                s:button({
                    text="Manage Moves",
                    onClick=function()
                        selectedMoveToEquip = nil
                        page="move_manage"
                        s:rebuild()
                    end
                })

            -- MOVE MANAGEMENT
            elseif page == "move_manage" and selectedMon and knownSpecies(selectedMon) then
                local mon = selectedMon
                local equipped = getMoves(mon)
                local learned = storage.learnedMoves[mon] or {}
                local moveItems = {}

                for _,moveName in ipairs(learned) do
                    local move = findMove(mon,moveName)
                    if move then
                        local isEquipped = false
                        for _,equippedName in ipairs(equipped) do
                            if equippedName == moveName then isEquipped = true break end
                        end
                        table.insert(moveItems,{
                            title=move.name,
                            subtitle=move.category.." | Power: "..move.power..(isEquipped and " | EQUIPPED" or " | LEARNED"),
                            color=isEquipped and "#FFAAAAAA" or "#FFE0E0E0",
                            data=moveName
                        })
                    end
                end

                local selectedMoveName = selectedMoveToEquip
                local selectedMoveData = selectedMoveName and findMove(mon,selectedMoveName) or nil
                local alreadyEquipped = false
                if selectedMoveData then
                    for _,equippedName in ipairs(equipped) do
                        if equippedName == selectedMoveName then alreadyEquipped = true break end
                    end
                end

                styledLabel({text=mon.." - MOVE MANAGEMENT"})
                styledLabel({text="EQUIPPED MOVES (MAXIMUM 4)"})
                for slot=1,4 do
                    local moveName = equipped[slot]
                    styledLabel({text=slot..". "..(moveName or "[Empty]")})
                end

                -- Keep replacement controls above the scrollable list so they
                -- remain visible even when the list occupies most of the menu.
                if selectedMoveData and not alreadyEquipped then
                    styledLabel({text="SELECTED: "..selectedMoveName.."  |  Choose a slot"})
                elseif selectedMoveData then
                    styledLabel({text=selectedMoveName.." is already equipped."})
                else
                    styledLabel({text="Select a learned move below, then choose a slot."})
                end

                for slot=1,#equipped do
                    local replaceSlot = slot
                    s:button({
                        text="Replace slot "..slot.." ("..equipped[slot]..")",
                        onClick=function()
                            local moveName = selectedMoveToEquip
                            if not moveName then
                                chat.print("Select a learned move first.")
                            elseif equipMove(mon,moveName,replaceSlot) then
                                chat.print(mon.." equipped "..moveName.."!")
                                selectedMoveToEquip = nil
                            end
                            s:rebuild()
                        end
                    })
                end

                styledLabel({text="LEARNED MOVES  |  Select a move"})
                s:list({
                    items=moveItems,
                    height=math.max(72,math.min(150,math.floor((s.height or game.height())*0.22))),
                    itemHeight=math.max(18,math.min(22,math.floor((s.height or game.height())*0.035))),
                    -- Eaglercraft passes the item's data field as the
                    -- second callback argument, not the full item table.
                    onSelect=function(index,data)
                        local moveName = data
                        if type(moveName) == "table" then
                            moveName = moveName.data or moveName.title
                        end
                        if not moveName and moveItems[index] then
                            moveName = moveItems[index].data
                        end
                        if moveName then
                            selectedMoveToEquip = moveName
                            chat.print("Selected move: "..moveName)
                            s:rebuild()
                        end
                    end
                })

                styledLabel({text="New moves unlock as your mob levels up. Select a learned move, then press the slot button above to replace an equipped move."})

            -- STORAGE
            elseif page == "storage" then
                styledLabel({text="JAVAMON STORAGE"})
                styledLabel({text="Stored: "..#storage.box})

                if #storage.box == 0 then
                    styledLabel({text="Your storage is empty."})
                end

                for _,name in ipairs(storage.box) do
                    local storedName=name
                    styledLabel({
                        text=(storedName == "IronGolem" and "Iron Golem" or storedName).." Lv."..getLevel(storedName)..
                            " HP "..getHP(storedName).."/"..getMaxHP(storedName)
                    })
                    s:button({
                        text="Summon & Ride "..storedName,
                        onClick=function() summonMount(storedName) end
                    })
                end

            -- JAVADEX
            elseif page == "dex" then
                styledLabel({text="JAV ADEX",centered=true})

                local discovered = 0
                local total = 0
                local dexItems = {}
                local names = {}
                local bossMobs = {
                    EnderDragon=true,
                    Wither=true,
                    Warden=true
                }

                -- Build a stable numbered Pokédex, with undiscovered entries hidden.
                for name in pairs(species) do
                    table.insert(names,name)
                end
                table.sort(names)

                for index,name in ipairs(names) do
                    local data = species[name]
                    total = total + 1
                    local owned = isOwned(name)
                    if owned then discovered = discovered + 1 end

                    local displayName = name == "IronGolem" and "Iron Golem" or name
                    local status = owned and "REGISTERED" or "UNDISCOVERED"
                    local title = string.format("#%03d  %s",index,owned and displayName or "?????")
                    local subtitle = owned and (table.concat(data.types," / ").." - "..status) or status
                    if bossMobs[name] then
                        subtitle = owned and ("BOSS MOB - "..subtitle) or "BOSS MOB - UNDISCOVERED"
                    end

                    table.insert(dexItems,{
                        title=title,
                        subtitle=subtitle,
                        color=owned and "#FFE0E0E0" or "#FF777777",
                        data=name
                    })
                end

                local selectedIndex = 1
                for index,name in ipairs(names) do
                    if name == selectedDexName then selectedIndex = index break end
                end
                if not names[selectedIndex] then
                    selectedIndex = 1
                    selectedDexName = names[1]
                end

                styledLabel({text="SPECIES LIST  |  Select an entry to inspect it"})
                s:list({
                    items=dexItems,
                    height=math.max(72,math.min(150,math.floor((s.height or game.height())*0.22))),
                    itemHeight=math.max(18,math.min(22,math.floor((s.height or game.height())*0.035))),
                    onSelect=function(index,item)
                        if item and item.data then
                            selectedDexName = item.data
                            s:rebuild()
                        end
                    end
                })

                local name = selectedDexName
                local data = species[name]
                local owned = isOwned(name)
                local displayName = name == "IronGolem" and "Iron Golem" or name
                styledLabel({text="--------------------------------"})
                styledLabel({text=string.format("ENTRY #%03d",selectedIndex),centered=true})
                styledLabel({text=owned and displayName or "?????",centered=true})

                if owned then
                    local stats = getStats(name)
                    local typeText = table.concat(data.types," / ")
                    styledLabel({text="TYPE: "..typeText,centered=true})
                    if bossMobs[name] then
                        styledLabel({text="BOSS MOB",centered=true})
                    end
                    styledLabel({text="BASE DATA  |  Lv."..getLevel(name)})
                    styledLabel({text="HP "..data.hp.."   ATK "..data.attack.."   DEF "..data.defense})
                    styledLabel({text="SP.ATK "..data.specialAttack.."   SP.DEF "..data.specialDefense.."   SPD "..data.speed})
                    styledLabel({text="CURRENT  |  HP "..getHP(name).."/"..stats.maxHP})
                    styledLabel({text="MOVES"})
                    local moveCount = 0
                    for _,move in ipairs(getLearnset(name)) do
                        moveCount = moveCount + 1
                        if moveCount <= 6 then
                            styledLabel({text=move.name.."  ["..move.type.."]"})
                        end
                    end
                    if moveCount > 6 then
                        styledLabel({text="...and "..(moveCount-6).." more learnable moves"})
                    end

                    local evolutions = evolutionRules[name]
                    if evolutions and #evolutions > 0 then
                        local targets = {}
                        for _,rule in ipairs(evolutions) do
                            local targetName = rule.to == "IronGolem" and "Iron Golem" or rule.to
                            table.insert(targets,targetName)
                        end
                        styledLabel({text="EVOLVES INTO: "..table.concat(targets," / ")})
                    else
                        local previous = {}
                        for source,rules in pairs(evolutionRules) do
                            for _,rule in ipairs(rules) do
                                if rule.to == name then
                                    table.insert(previous,source == "IronGolem" and "Iron Golem" or source)
                                end
                            end
                        end
                        if #previous > 0 then
                            styledLabel({text="FINAL FORM"})
                            styledLabel({text="EVOLVED FROM: "..table.concat(previous," / ")})
                        else
                            styledLabel({text=bossMobs[name] and "Standalone Boss Mob" or "No recorded evolution"})
                        end
                    end
                else
                    styledLabel({text="Not registered yet.",centered=true})
                    styledLabel({text="Capture this mob to reveal its Pokédex data.",centered=true})
                    styledLabel({text="Type, stats, moves and evolution data will appear here."})
                end

                styledLabel({text="REGISTERED SPECIES: "..discovered.."/"..total})
            -- BATTLE
            elseif page == "battle" and battle then
                local playerStats = getStats(battle.playerName)

                styledLabel({
                    text="WILD "..(battle.enemyName == "IronGolem" and "Iron Golem" or battle.enemyName)..
                        " - LEVEL "..battle.enemyLevel
                })

                styledLabel({
                    text="Enemy HP: "..battle.enemyHP..
                        "/"..battle.enemyMaxHP
                })

                styledLabel({
                    text="YOUR "..(battle.playerName == "IronGolem" and "Iron Golem" or battle.playerName)..
                        " - LEVEL "..getLevel(battle.playerName)
                })

                styledLabel({
                    text="HP: "..battle.playerHP..
                        "/"..playerStats.maxHP
                })

                styledLabel({
                    text="Type: "..getType(battle.playerName)..
                        " | Speed: "..playerStats.speed
                })

                styledLabel({
                    text="Attack: "..playerStats.attack..
                        " | Defense: "..playerStats.defense
                })

                styledLabel({
                    text="Special Attack: "..playerStats.specialAttack
                })

                styledLabel({
                    text="Special Defense: "..playerStats.specialDefense
                })

                styledLabel({text=battle.log})

                if battle.over then
                    if battle.captured then
                        styledLabel({text="CAPTURE SUCCESSFUL!"})
                    elseif battle.playerHP <= 0 then
                        styledLabel({text="YOUR PARTY FAINTED!"})
                    else
                        styledLabel({text="VICTORY!"})
                    end

                    s:button({
                        text="Return to Menu",
                        onClick=function()
                            battle=nil
                            page="home"
                            s:rebuild()
                        end
                    })

                elseif battle.needsSwitch then
                    styledLabel({
                        text="CHOOSE A REPLACEMENT JAVAMON"
                    })

                    for _,name in ipairs(storage.party) do
                        local mon = name

                        if mon ~= battle.playerName and getHP(mon) > 0 then
                            s:button({
                                text="Send out "..mon,
                                onClick=function()
                                    switchJavaMon(mon,true)
                                    s:rebuild()
                                end
                            })
                        end
                    end

                else
                    styledLabel({text="CHOOSE A MOVE"})

                    for i,move in ipairs(getMoveDetails(battle.playerName)) do
                        local index = i

                        s:button({
                            text=move.name.." - "..(move.category=="status" and "Status" or (move.category=="special" and "Special " or "Physical ")..move.power).." | PP "..getRemainingPP("player",move).."/"..(move.pp or 20).." | Acc "..(move.accuracy or 100).."%",
                            onClick=function()
                                useMove(index)
                                s:rebuild()
                            end
                        })
                    end

                    styledLabel({text="SWITCH JAVAMON"})

                    for _,name in ipairs(storage.party) do
                        local mon = name

                        if mon ~= battle.playerName and getHP(mon) > 0 then
                            s:button({
                                text="Switch to "..mon,
                                onClick=function()
                                    switchJavaMon(mon,false)
                                    s:rebuild()
                                end
                            })
                        end
                    end

                    if battle.wildTarget then
                        styledLabel({
                            text="CAPTURE WILD MOB"
                        })

                        s:button({
                            text=hasJavaBall() and "Throw JavaBall" or "Need a JavaBall",
                            disabled=not hasJavaBall(),
                            onClick=function()
                                captureTarget(battle.wildTarget,true,function()
                                    s:rebuild()
                                end)
                            end
                        })

                        styledLabel({
                            text="Capture chance is guaranteed once the wild mob is at 35% HP or lower."
                        })
                    end
                end
            end

            if page ~= "home" then
                s:button({
                    text="Back",
                    onClick=function()
                        if page == "battle" then
                            chat.print("You cannot leave an active battle!")
                            return
                        end

                        page="home"
                        s:rebuild()
                    end
                })
            end

            s:button({
                text="Close",
                onClick=function()
                    s:close()
                end
            })

            -- Reflow every widget to the current window size. init runs again
            -- whenever the client window is resized or its GUI scale changes.
            local screenWidth = s.width or game.width()
            local screenHeight = s.height or game.height()
            local maxWidth = math.max(150,math.min(300,screenWidth-32))
            local widgets = s:widgets()
            local topY = nil
            local bottomY = 0
            for _,widget in ipairs(widgets) do
                if widget.y ~= nil then
                    topY = topY and math.min(topY,widget.y) or widget.y
                    bottomY = math.max(bottomY,widget.y+(widget.height or 20))
                end
            end
            topY = topY or 8
            local contentHeight = math.max(1,bottomY-topY)
            local verticalScale = math.min(1,(screenHeight-20)/contentHeight)
            verticalScale = math.max(0.62,verticalScale)

            for _,widget in ipairs(widgets) do
                if widget.x ~= nil and widget.width ~= nil then
                    widget.width = math.min(widget.width,maxWidth)
                    widget.x = math.floor((screenWidth-widget.width)/2)
                end
                if widget.y ~= nil then
                    widget.y = math.floor(topY+(widget.y-topY)*verticalScale)
                end
                if widget.height ~= nil and verticalScale < 1 then
                    widget.height = math.max(15,math.floor(widget.height*verticalScale))
                end
            end
        end
    })

    ui.open(screen)
end

-- -------------------------
-- PARTY HUD
-- -------------------------

-- A compact right-side party strip, similar to the party displays in
-- PokéBedrock and Pixelmon. Drawing uses GUI pixels, so it follows GUI scale.
hud.add("javamon_party",function(ctx)
    if not world.exists() or #storage.party == 0 then return end

    local screenWidth = ctx.width
    local screenHeight = ctx.height
    local compact = screenWidth < 640
    local panelWidth = math.max(82,math.min(compact and 96 or 118,screenWidth*0.18))
    local rowHeight = compact and 25 or 29
    local panelHeight = 6 + (#storage.party * rowHeight)
    local x = math.max(3,screenWidth-panelWidth-5)
    local y = math.max(5,math.min(30,screenHeight*0.05))

    ctx:rect(x,y,panelWidth,panelHeight,"#D0090909")
    ctx:outline(x,y,panelWidth,panelHeight,"#FF555555")
    ctx:rect(x+1,y+1,panelWidth-2,1,"#FF888888")
    ctx:text("PARTY",x+5,y+3,"#FFE0E0E0")

    for index,name in ipairs(storage.party) do
        local rowY = y+13+(index-1)*rowHeight
        local hp = getHP(name)
        local maxHP = math.max(1,getMaxHP(name))
        local ratio = math.max(0,math.min(1,hp/maxHP))
        local displayName = name == "IronGolem" and "Iron Golem" or name
        local nameLimit = compact and 9 or 12
        if #displayName > nameLimit then
            displayName = string.sub(displayName,1,nameLimit-2)..".."
        end

        ctx:rect(x+3,rowY,panelWidth-6,rowHeight-2,"#A0202020")
        ctx:text(index..". "..displayName,x+6,rowY+2,"#FFF0F0F0")
        local levelText = "Lv."..getLevel(name)
        ctx:text(levelText,x+panelWidth-ctx:textWidth(levelText)-5,rowY+2,"#FFB0B0B0")

        local barX,barY = x+6,rowY+(compact and 13 or 15)
        local barWidth = panelWidth-12
        ctx:rect(barX,barY,barWidth,3,"#FF484848")
        local barColor = ratio > 0.5 and "#FFBDBDBD" or (ratio > 0.2 and "#FF858585" or "#FF5A5A5A")
        if ratio > 0 then ctx:rect(barX,barY,barWidth*ratio,3,barColor) end
        ctx:text(hp.."/"..maxHP,barX,barY+4,"#FFCCCCCC")
    end
end)

-- -------------------------
-- KEYBIND
-- -------------------------

keys.bind({
    id="javamon_menu",
    label="Open JavaMon Menu",
    default="p",

    onPress=function()
        openMenu()
    end
})

-- -------------------------
-- JAVABALL THROW KEYBIND
-- -------------------------

keys.bind({
    id="javamon_throw_javaball",
    label="Throw JavaBall",
    description="Capture the mob you are looking at while holding a JavaBall.",
    default="o",

    onPress=function()
        if not world.exists() then return end

        if not hasHeldJavaBall() then
            chat.print("Hold a JavaBall in your main hand or offhand first!")
            return
        end

        if battle and not battle.over then
            if battle.wildTarget then
                throwJavaBall(battle.wildTarget,true)
            else
                chat.print("This battle has no capturable wild target.")
            end
            return
        end

        local target = targetFromLookingAt()
        if not target then
            chat.print("Look directly at a mob to throw your JavaBall!")
            return
        end

        throwJavaBall(target,false)
    end
})

-- -------------------------
-- COMMANDS
-- -------------------------

commands.register("javamon",function()
    openMenu()
end,"Open JavaMon menu")

commands.register("javamonbattle",function(args)
    local name = args[1] or "Skeleton"

    startBattle(name)

    if battle then openMenu() end
end,"Start a mob battle")

commands.register("javamonadd",function(args)
    local name = args[1]
    local startingLevel = tonumber(args[2])

    if not name then
        chat.print("Usage: /javamonadd Zombie [level]")
        return
    end

    if startingLevel and (startingLevel<1 or startingLevel>50) then chat.print("Level must be 1-50."); return end
    addJavaMon(name,startingLevel)
end,"Add a mob to your collection")

commands.register("javamonride",function(args)
    local name=table.concat(args," ")
    if name=="" then
        chat.print("Usage: /javamonride <species>")
        return
    end
    summonMount(name)
end,"Summon and ride an owned mob")

commands.register("javamondismount",function()
    if not activeMountName and not mountBusy then
        chat.print("You are not riding a JavaMon mount.")
        return
    end
    dismissMount(false)
end,"Dismiss your summoned mount")

commands.register("javamonheal",function()
    healParty()
end,"Heal your party")

commands.register("javamonencounters",function(args)
    local setting = args[1]

    if setting == "on" then
        storage.encounters = true
    elseif setting == "off" then
        storage.encounters = false
    else
        chat.print("Usage: /javamonencounters on/off")
        return
    end

    save()
    chat.print("Wild encounters: "..tostring(storage.encounters))
end,"Toggle wild encounters")

commands.register("javamonsetlevel",function(args)
    local name=args[1]; local level=tonumber(args[2])
    if not name or not knownSpecies(name) or not level or level<1 or level>50 then chat.print("Usage: /javamonsetlevel <species> <1-50>"); return end
    storage.levels[name]=math.floor(level); storage.xp[name]=0; storage.hp[name]=getMaxHP(name); save()
    chat.print(name.." set to level "..math.floor(level)..".")
end,"Set a JavaMon species level")

commands.register("javamonsetxp",function(args)
    local name=args[1]; local xp=tonumber(args[2])
    if not name or not knownSpecies(name) or not xp or xp<0 then chat.print("Usage: /javamonsetxp <species> <xp>"); return end
    storage.xp[name]=math.floor(xp); save(); chat.print(name.." XP set to "..math.floor(xp)..".")
end,"Set a JavaMon species XP")

commands.register("javamonsethp",function(args)
    local name=args[1]; local hp=tonumber(args[2])
    if not name or not knownSpecies(name) or not hp or hp<0 then chat.print("Usage: /javamonsethp <species> <hp>"); return end
    storage.hp[name]=math.min(getMaxHP(name),math.floor(hp)); save(); chat.print(name.." HP set to "..storage.hp[name]..".")
end,"Set a JavaMon species HP")

commands.register("javamonwildrange",function(args)
    local name=args[1]; local minimum=tonumber(args[2]); local maximum=tonumber(args[3])
    if not name or not knownSpecies(name) or not minimum or not maximum or minimum<1 or maximum>50 or minimum>maximum then chat.print("Usage: /javamonwildrange <species> <min> <max>"); return end
    storage.wildLevelRanges=storage.wildLevelRanges or {}; storage.wildLevelRanges[name]={math.floor(minimum),math.floor(maximum)}; save()
    chat.print(name.." wild level range: "..math.floor(minimum).."-"..math.floor(maximum))
end,"Set a persistent species wild level range")

commands.register("javamonsetbattlelevel",function(args)
    local side=args[1]; local level=tonumber(args[2])
    if not battle or battle.over or (side~="player" and side~="enemy") or not level or level<1 or level>50 then chat.print("Usage: /javamonsetbattlelevel player|enemy <1-50> during battle"); return end
    level=math.floor(level)
    if side=="enemy" then
        battle.enemyLevel=level; local ratio=battle.enemyHP/math.max(1,battle.enemyMaxHP)
        battle.enemyMaxHP=getStats(battle.enemyName,level).maxHP; battle.enemyHP=math.max(1,math.floor(battle.enemyMaxHP*ratio))
    else
        storage.levels[battle.playerName]=level; storage.xp[battle.playerName]=0
        battle.playerHP=getMaxHP(battle.playerName); storage.hp[battle.playerName]=battle.playerHP
    end
    save(); chat.print(side.." battle level set to "..level..".")
end,"Set an active battle level")

commands.register("javamonhelp",function()
    chat.print("JavaMon: /javamon, /javamonadd <species> [level], /javamonbattle [species], /javamonheal, /javamonencounters on|off")
    chat.print("Mounts: /javamonride <owned species>, /javamondismount. W/S move, A/D steer, Shift dismounts.")
    chat.print("Edit: /javamonsetlevel <species> <1-50>, /javamonsetxp <species> <xp>, /javamonsethp <species> <hp>")
    chat.print("Wild range: /javamonwildrange <species> <min> <max>. Battle: /javamonsetbattlelevel player|enemy <1-50>.")
end,"Show JavaMon commands")
-- -------------------------
-- STARTUP
-- -------------------------

chat.print("------------------------------")
chat.print("JavaMon 0.9.2 loaded!")
chat.print("Press P to open JavaMon. Press O while holding a JavaBall to throw it.")
chat.print("Craft JavaBalls to capture mobs.")
chat.print("Explore the expanded JavaDex and evolution lines!")
chat.print("Wild encounters are aim-based.")
chat.print("Ender Dragon, Wither and Warden are marked as Boss Mobs in the JavaDex.")
chat.print("------------------------------")
